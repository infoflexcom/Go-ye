/**
 * Version comparison is the part of the update endpoint that can silently be
 * wrong: `0.10.0` vs `0.9.0` compares correctly as numbers and backwards as
 * strings, and a client that gets this wrong either never updates or updates
 * every launch. These are the cases that bite, tested as data.
 */
import { ReleasesService } from './releases.service';

describe('update check — version comparison', () => {
  const newer = (a: string, b: string) => ReleasesService.isNewer(a, b);

  it('compares numerically, not as strings', () => {
    // The bug this prevents: "0.10.0" < "0.9.0" as strings, so a build would
    // never be told about a new major.
    expect(newer('0.10.0', '0.9.0')).toBe(true);
    expect(newer('0.9.0', '0.10.0')).toBe(false);
    expect(newer('1.0.0', '0.99.99')).toBe(true);
  });

  it('treats equal versions as not newer', () => {
    expect(newer('0.5.0', '0.5.0')).toBe(false);
  });

  it('pads missing parts with zero', () => {
    expect(newer('0.5', '0.5.0')).toBe(false);
    expect(newer('0.5.1', '0.5')).toBe(true);
    expect(newer('1', '0.9.9')).toBe(true);
  });

  it('copes with a pre-release or build suffix without crashing', () => {
    // `flutter build --build-name=0.5.0-beta` is a real thing an operator types.
    expect(newer('0.5.0-beta', '0.4.9')).toBe(true);
    expect(newer('0.5.0+7', '0.5.0')).toBe(false);
  });

  it('treats garbage as zero rather than throwing', () => {
    // A phone reporting a version the API did not expect must not 500 — the
    // update check is the one call that has to work when nothing else does.
    expect(() => newer('banana', '0.4.0')).not.toThrow();
    expect(newer('banana', '0.4.0')).toBe(false);
  });
});

describe('update check — the response', () => {
  const service = new ReleasesService();
  const saved = { ...process.env };

  afterEach(() => {
    process.env = { ...saved };
  });

  it('reports an update and a URL for an old client', () => {
    process.env.RELEASE_WINDOWS_VERSION = '0.5.0';
    process.env.RELEASE_WINDOWS_MINIMUM = '0.4.5';
    const res = service.check('windows', '0.4.0');
    expect(res.updateAvailable).toBe(true);
    expect(res.updateRequired).toBe(true); // below the minimum
    expect(res.url).toMatch(/^https:/);
    expect(res.checkedVersion).toBe('0.4.0');
  });

  it('does not force an update that is merely available', () => {
    process.env.RELEASE_ANDROID_VERSION = '0.5.0';
    process.env.RELEASE_ANDROID_MINIMUM = '0.4.0';
    const res = service.check('android', '0.4.0');
    expect(res.updateAvailable).toBe(true);
    expect(res.updateRequired).toBe(false);
  });

  it('says nothing to do for a current client', () => {
    process.env.RELEASE_ANDROID_VERSION = '0.5.0';
    process.env.RELEASE_ANDROID_MINIMUM = '0.4.0';
    const res = service.check('android', '0.5.0');
    expect(res.updateAvailable).toBe(false);
    expect(res.updateRequired).toBe(false);
  });

  it('carries the installer hash for Windows so the download can be verified', () => {
    process.env.RELEASE_WINDOWS_SHA256 = 'a'.repeat(64);
    const res = service.check('windows', '0.4.0');
    expect(res.sha256).toHaveLength(64);
  });

  it('returns a different catalogue per platform', () => {
    const win = service.check('windows', '0.4.0');
    const ios = service.check('ios', '0.4.0');
    expect(win.url).not.toBe(ios.url);
    expect(ios.updateRequired).toBeDefined();
  });

  it('reports no published hash as null, not as an empty string', () => {
    // An empty string is the kind of "missing" a client forgets to check, and
    // then runs an unverified installer. Null is a value a client must handle.
    delete process.env.RELEASE_WINDOWS_SHA256;
    delete process.env.RELEASE_WINDOWS_SIZE;
    const res = service.check('windows', '0.4.0');
    expect(res.sha256).toBeNull();
    // Not 0: the app compares the download against this, and 0 would reject
    // every real file.
    expect(res.sizeBytes).toBeNull();
  });

  it('a published hash and size come through unchanged', () => {
    process.env.RELEASE_WINDOWS_SHA256 = 'b'.repeat(64);
    process.env.RELEASE_WINDOWS_SIZE = '48234496';
    const res = service.check('windows', '0.4.0');
    expect(res.sha256).toBe('b'.repeat(64));
    expect(res.sizeBytes).toBe(48234496);
  });

  it('an unparseable size is null, not NaN', () => {
    // NaN would serialise as null over JSON anyway, but asserting it here stops
    // a later `Number(env.X ?? 0)` from creeping back in.
    process.env.RELEASE_WINDOWS_SIZE = 'not-a-number';
    expect(service.check('windows', '0.4.0').sizeBytes).toBeNull();
    process.env.RELEASE_WINDOWS_SIZE = '0';
    expect(service.check('windows', '0.4.0').sizeBytes).toBeNull();
  });

  it('echoes the build number the caller reported, as a number', () => {
    expect(service.check('android', '0.4.0', '4').checkedBuild).toBe(4);
    expect(service.check('android', '0.4.0').checkedBuild).toBeNull();
    // Garbage is null rather than the string, so a client never has to parse it.
    expect(service.check('android', '0.4.0', 'four').checkedBuild).toBeNull();
  });
});
