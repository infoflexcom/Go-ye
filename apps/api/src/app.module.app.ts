/**
 * App factory shared by `main.ts` and the test suites.
 *
 * The tests must run against exactly the same pipe/guard/filter configuration as
 * production, otherwise a green test proves nothing about the API that ships.
 */
export { createApp } from './main';
