import { INestApplication } from '@nestjs/common';
import request from 'supertest';
import { createApp } from './../src/main';

/**
 * End-to-end, through the *real* application.
 *
 * `createApp()` rather than a bare `NestFactory.create`: the production boot also
 * installs the global `ValidationPipe`, helmet and the crash-reporting filter, and
 * a test that builds its own app silently skips all of them. That is how a
 * validation rule can be unit-tested, pass, and still never run in production.
 */
describe('AppController (e2e)', () => {
  let app: INestApplication;

  beforeEach(async () => {
    process.env.TRUST_PROXY = '';
    // `createApp` also builds the OpenAPI document; only the app is needed here.
    ({ app } = await createApp());
    await app.init();
  });

  it('/health (GET)', () => {
    return request(app.getHttpServer())
      .get('/health')
      .expect(200)
      .expect((res) => {
        expect(res.body.status).toBe('ok');
        expect(res.body.service).toBe('goye-api');
      });
  });

  /**
   * Phase 6.5 — a public route must answer *without* a session.
   *
   * The releases unit tests call `ReleasesService.check` directly, so they cannot
   * see routing, the global `JwtAuthGuard`, decoration order, or the validation
   * pipe's `whitelist`. This is the only test that proves a phone with no token
   * can reach the endpoint — which is the whole point of the version check: it
   * runs before anyone has signed in, and it has to be the call that still works
   * when a build is too old to use anything else.
   */
  it('/releases/latest (GET) answers a client with no session', () => {
    return request(app.getHttpServer())
      .get('/releases/latest?platform=windows&version=0.4.0&build=4')
      .expect(200)
      .expect((res) => {
        expect(res.body.platform).toBe('windows');
        expect(res.body.latestVersion).toBeTruthy();
        expect(res.body.updateAvailable).toBe(true);
        // The client compares this numerically, so it must be JSON, not a string.
        expect(typeof res.body.latestBuild).toBe('number');
      });
  });

  it('/releases/latest rejects a platform the API does not publish', () => {
    return request(app.getHttpServer())
      .get('/releases/latest?platform=linux&version=0.4.0')
      .expect(400);
  });

  afterEach(async () => {
    await app.close();
  });
});
