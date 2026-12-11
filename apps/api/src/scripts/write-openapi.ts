/**
 * Writes apps/api/openapi.json from the live Nest application.
 *
 * Run it as `npm run openapi` AFTER `npm run build`: the Swagger explorer needs
 * decorator metadata for DTOs, and the ts-jest/tsx in-memory transpile path does
 * not emit it for imported classes (it does emit it for `nest build`). Booting
 * the compiled app is the same thing production runs, so the spec cannot drift
 * from the shipped API.
 */
import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
// Imported by path so the compiled script and the compiled app are the same
// module instance; `node dist/scripts/write-openapi.js` resolves it directly.
import { createApp } from '../main';

(async () => {
  const { app, document } = await createApp();
  // dist/scripts -> dist -> apps/api, which is where the committed spec lives
  // and where the drift check looks. One `..` too many wrote apps/openapi.json
  // instead, leaving the committed spec untouched — a drift check that could
  // never fail.
  const out = join(__dirname, '..', '..', 'openapi.json');
  writeFileSync(out, JSON.stringify(document, null, 2), 'utf8');
  // eslint-disable-next-line no-console
  console.log(
    `openapi.json written: ${Object.keys(document.paths).length} paths, ` +
      `${Object.keys(document.components?.schemas ?? {}).length} schemas`,
  );
  await app.close();
})().catch((err) => {
  console.error('failed:', err.message);
  process.exit(1);
});
