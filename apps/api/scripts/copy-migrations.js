/**
 * Copies the SQL migrations next to the compiled app.
 *
 * `nest build` only emits TypeScript; the migrations are `.sql` and are read at
 * runtime from `dist/db/migrations`. This used to be `mkdir -p ... && cp ...` in
 * the npm script, which is POSIX-only: on the Windows runner mkdir -p is not a
 * command, so `npm run build` exited 1 before the app could be built or the
 * release gate could run.
 */
const { copyFileSync, mkdirSync, readdirSync } = require('node:fs');
const { join } = require('node:path');

const from = join(__dirname, '..', 'src', 'db', 'migrations');
const to = join(__dirname, '..', 'dist', 'db', 'migrations');

mkdirSync(to, { recursive: true });
const files = readdirSync(from).filter((name) => name.endsWith('.sql'));
for (const name of files) {
  copyFileSync(join(from, name), join(to, name));
}
// eslint-disable-next-line no-console
console.log(`copied ${files.length} migration(s) to dist/db/migrations`);
