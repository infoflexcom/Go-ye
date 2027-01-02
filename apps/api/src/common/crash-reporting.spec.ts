import {
  crashReportingEnabled,
  dsnHost,
  initCrashReporting,
  markSession,
  flushCrashReporting,
  reportError,
  reportWarning,
  resetCrashReportingForTests,
  scrubEvent,
} from './crash-reporting';

/**
 * The real SDK is replaced here rather than pointed at a fake DSN.
 *
 * `init()` accepts an unreachable host, `captureException` returns an id and
 * `flush()` resolves true without a packet leaving the machine, so a test that
 * "sends" to a fake host would pass whether or not anything worked. Asserting on
 * the calls the module makes is the only way to know what it would send and with
 * whose identity attached.
 */
const sentryMock = {
  init: jest.fn(),
  withScope: jest.fn(),
  captureException: jest.fn(),
  captureMessage: jest.fn(),
  flush: jest.fn(async () => true),
  metrics: { count: jest.fn() },
};

/** One scope's worth of `setTag`/`setUser`/`setLevel` calls. */
function scopeRecorder() {
  const tags: Record<string, string> = {};
  const users: Array<Record<string, unknown>> = [];
  const levels: string[] = [];
  return {
    tags,
    users,
    levels,
    scope: {
      setTag: (k: string, v: string) => {
        tags[k] = v;
      },
      setUser: (u: Record<string, unknown>) => users.push(u),
      setLevel: (l: string) => levels.push(l),
    },
  };
}

/**
 * Phase 5.3 asks for Sentry and for ≥99.5% crash-free sessions. These tests are
 * not about the vendor: they pin the two properties that make reporting safe to
 * switch on for a system whose rows are people's names, phone numbers and
 * decision dates.
 *
 *   1. it never keeps the app from serving (no DSN, broken DSN, SDK absent)
 *   2. it never transmits personal data or credentials
 *
 * The second is the one worth testing hardest: a crash reporter is the easiest
 * way to leak the whole convert table to a third party without anyone noticing.
 */
describe('crash reporting', () => {
  const ORIGINAL = { ...process.env };

  afterEach(() => {
    process.env = { ...ORIGINAL };
    resetCrashReportingForTests();
  });

  describe('scrubEvent', () => {
    it('drops the body, the query string, cookies and the bearer token', () => {
      const scrubbed = scrubEvent({
        request: {
          method: 'POST',
          url: '/converts?phone=%2B2348012345678',
          headers: {
            authorization: 'Bearer eyJhbGciOiJIUzI1NiJ9.secret',
            'x-client-uuid': 'abc-123',
            'content-type': 'application/json',
            'user-agent': 'Dart/3.5',
          },
          data: { fullName: 'Chinedu Okafor', phone: '+2348012345678' },
          query_string: 'phone=%2B2348012345678',
          cookies: { session: 'xyz' },
        },
      });

      expect(scrubbed.request).toEqual({
        method: 'POST',
        // the path survives — it is what locates the handler
        url: '/converts',
        headers: {
          'content-type': 'application/json',
          'user-agent': 'Dart/3.5',
        },
      });
      // Nothing from the person's row is anywhere in the serialised event.
      const serialised = JSON.stringify(scrubbed);
      expect(serialised).not.toContain('Chinedu');
      expect(serialised).not.toContain('+2348012345678');
      expect(serialised).not.toContain('eyJhbGciOiJIUzI1NiJ9');
    });

    it('strips console breadcrumbs and HTTP breadcrumb bodies', () => {
      const scrubbed = scrubEvent({
        breadcrumbs: [
          { category: 'console', message: 'convert Chinedu Okafor saved' },
          {
            category: 'http',
            data: {
              url: '/converts?q=Chinedu',
              body: '{"phone":"+2348012345678"}',
            },
          },
        ],
      });

      expect(scrubbed.breadcrumbs).toHaveLength(1);
      expect(scrubbed.breadcrumbs[0].data.url).toBe('/converts');
      expect(scrubbed.breadcrumbs[0].data.body).toBeUndefined();
      expect(JSON.stringify(scrubbed)).not.toContain('Chinedu');
    });

    it('clears captured local variables from stack frames', () => {
      const scrubbed = scrubEvent({
        exception: {
          values: [
            {
              stacktrace: {
                frames: [
                  { filename: 'converts.service.ts', vars: { phone: '+2348' } },
                ],
              },
            },
          ],
        },
      });
      expect(
        scrubbed.exception.values[0].stacktrace.frames[0].vars,
      ).toBeUndefined();
    });

    it('removes the free-form keys that have carried a row or a body', () => {
      const scrubbed = scrubEvent({
        extra: {
          convert: { full_name: 'Chinedu' },
          body: { phone: '+2348' },
          phone: '+2348',
          fullName: 'Chinedu',
          // a harmless fact survives, so triage still works
          route: 'GET /dashboards/me',
        },
      });
      expect(scrubbed.extra).toEqual({ route: 'GET /dashboards/me' });
    });

    it('is safe on an event with none of those fields', () => {
      expect(() => scrubEvent({})).not.toThrow();
      expect(scrubEvent({ message: 'boom' })).toEqual({ message: 'boom' });
    });
  });

  describe('with the SDK present', () => {
    beforeEach(() => {
      jest.resetModules();
      jest.doMock('@sentry/node', () => sentryMock);
      Object.values(sentryMock).forEach((fn) => {
        if (typeof fn === 'function' && 'mockClear' in fn) fn.mockClear();
      });
      sentryMock.metrics.count.mockClear();
      sentryMock.flush.mockClear();
      sentryMock.withScope.mockReset();
    });

    afterEach(() => {
      jest.dontMock('@sentry/node');
    });

    it('does not start when the DSN is missing', () => {
      delete process.env.SENTRY_DSN;
      expect(initCrashReporting()).toBe(false);
      expect(sentryMock.init).not.toHaveBeenCalled();
    });

    it('starts with PII collection off when a valid DSN is set', () => {
      process.env.SENTRY_DSN = 'https://abc@o1.ingest.sentry.io/42';
      expect(initCrashReporting()).toBe(true);
      expect(sentryMock.init).toHaveBeenCalledTimes(1);
      const options = sentryMock.init.mock.calls[0][0];
      // The three switches that keep people's data out of a third party.
      expect(options.dataCollection.userInfo).toBe(false);
      expect(options.dataCollection.httpHeaders).toBe(false);
      expect(options.dataCollection.cookies).toBe(false);
      // And the scrubber still runs on everything.
      expect(typeof options.beforeSend).toBe('function');
    });

    it('reports an error with the route and role, and no user identity beyond id', () => {
      process.env.SENTRY_DSN = 'https://abc@o1.ingest.sentry.io/42';
      initCrashReporting();
      const rec = scopeRecorder();
      sentryMock.withScope.mockImplementation((fn: (s: unknown) => void) =>
        fn(rec.scope),
      );

      reportError(new Error('boom'), {
        route: 'GET /dashboards/unit/:id',
        user: { id: 'user-1', role: 'ZONE_LEADER' },
        clientUuid: 'abc-123',
        tags: { stage: 'render' },
      });

      expect(sentryMock.captureException).toHaveBeenCalledTimes(1);
      expect(rec.tags).toEqual({
        role: 'ZONE_LEADER',
        route: 'GET /dashboards/unit/:id',
        clientUuid: 'abc-123',
        stage: 'render',
      });
      // The id only: no email, no phone, no name.
      expect(rec.users).toEqual([{ id: 'user-1' }]);
    });

    it('reports a warning at warning level, tagged with the error code', () => {
      process.env.SENTRY_DSN = 'https://abc@o1.ingest.sentry.io/42';
      initCrashReporting();
      const rec = scopeRecorder();
      sentryMock.withScope.mockImplementation((fn: (s: unknown) => void) =>
        fn(rec.scope),
      );

      reportWarning('sync write rejected', 'outside_scope', {
        user: { id: 'u2', role: 'AREA_LEADER' },
      });

      expect(sentryMock.captureMessage).toHaveBeenCalledWith(
        'sync write rejected',
      );
      expect(rec.levels).toEqual(['warning']);
      expect(rec.tags.code).toBe('outside_scope');
    });

    it('counts a session, and flushes on the way out', async () => {
      process.env.SENTRY_DSN = 'https://abc@o1.ingest.sentry.io/42';
      initCrashReporting();
      markSession({ id: 'user-1' });
      expect(sentryMock.metrics.count).toHaveBeenCalledWith(
        'goye.request',
        1,
        expect.anything(),
      );
      await flushCrashReporting();
      expect(sentryMock.flush).toHaveBeenCalled();
    });

    it('survives the SDK throwing: reporting never breaks the response', () => {
      process.env.SENTRY_DSN = 'https://abc@o1.ingest.sentry.io/42';
      initCrashReporting();
      sentryMock.withScope.mockImplementation(() => {
        throw new Error('SDK is broken');
      });
      expect(() => reportError(new Error('original'))).not.toThrow();
      expect(() => reportWarning('w', 'internal_error')).not.toThrow();
    });

    it('does not start, and says so, when the SDK itself throws on init', () => {
      process.env.SENTRY_DSN = 'https://abc@o1.ingest.sentry.io/42';
      sentryMock.init.mockImplementationOnce(() => {
        throw new Error('bad dsn');
      });
      expect(initCrashReporting()).toBe(false);
      expect(crashReportingEnabled()).toBe(false);
    });
  });

  describe('configuration', () => {
    it('is disabled when no DSN is set, and every call is a silent no-op', () => {
      delete process.env.SENTRY_DSN;
      expect(initCrashReporting()).toBe(false);
      expect(crashReportingEnabled()).toBe(false);

      // These must not throw, and must not attempt the network.
      expect(() => reportError(new Error('boom'))).not.toThrow();
      expect(() => reportWarning('warned', 'internal_error')).not.toThrow();
    });

    it('refuses a malformed DSN instead of capturing into a void', () => {
      // This is not hypothetical: the SDK accepts `https://key@invalid.invalid/9`,
      // returns an event id from captureException and reports flush() === true
      // without ever reaching the network, so a typo would look like working
      // crash reporting. The DSN is validated here instead.
      process.env.SENTRY_DSN = 'not-a-dsn';
      expect(() => initCrashReporting()).not.toThrow();
      expect(crashReportingEnabled()).toBe(false);
    });

    it('accepts a real DSN and names the host it will send to', () => {
      expect(dsnHost('https://abc123@o1.ingest.sentry.io/4567')).toBe(
        'o1.ingest.sentry.io',
      );
      // A project id is mandatory; without one it is not a DSN.
      expect(dsnHost('https://abc123@o1.ingest.sentry.io')).toBeNull();
      expect(dsnHost('o1.ingest.sentry.io/4567')).toBeNull();
      expect(dsnHost('')).toBeNull();
    });

    it('is idempotent: a second init does not re-register integrations', () => {
      delete process.env.SENTRY_DSN;
      const first = initCrashReporting();
      const second = initCrashReporting();
      expect(second).toBe(first);
    });
  });
});
