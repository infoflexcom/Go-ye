/**
 * The schedule for every automatic job, in one place. Nothing here depends on an
 * Admin calling an endpoint by hand.
 *
 * Deliberately NOT here: the 24-month audit purge (`purge_audit_older_than`).
 * docs/COMPLIANCE.md §7.1 and §10 make it a monthly run a person confirms, so it
 * stays manual and is listed in docs/OWNER_ACTIONS.md.
 */

/** Cron times are read in the parish's timezone, so "02:15" means Lagos time. */
export const JOB_TZ = 'Africa/Lagos';

export const JOB_QUEUE = 'goye-jobs';

export type JobName =
  | 'push_dispatch'
  | 'device_token_purge'
  | 'unit_stats_refresh'
  | 'followup_escalation';

export interface JobSchedule {
  name: JobName;
  /** Standard 5-field cron, evaluated in JOB_TZ. */
  pattern: string;
  /** Final failures in a row before a Sentry alert. Daily jobs alert sooner in absolute terms. */
  alertAfterFailures: number;
  description: string;
}

export const JOB_SCHEDULES: JobSchedule[] = [
  {
    name: 'push_dispatch',
    pattern: '* * * * *',
    alertAfterFailures: 3,
    description:
      'Sends pending pushes (in-app fallback already stored). Every minute.',
  },
  {
    name: 'followup_escalation',
    pattern: '5 * * * *',
    alertAfterFailures: 3,
    description:
      'Moves overdue follow-up tasks one step up the ladder, at most once per 24 h per task. Hourly.',
  },
  {
    name: 'device_token_purge',
    pattern: '15 2 * * *',
    alertAfterFailures: 2,
    description:
      'Deletes push tokens not seen for 60 days (retention_policy). Daily 02:15.',
  },
  {
    name: 'unit_stats_refresh',
    pattern: '30 2 * * *',
    alertAfterFailures: 2,
    description: 'Recomputes unit_stats for every unit. Daily 02:30.',
  },
];

/** Each job is retried this many times in total, with exponential backoff. */
export const JOB_ATTEMPTS = 3;
export const JOB_BACKOFF_MS = 5_000;

/** Jobs run from the API process only when this is true (default: production). */
export function jobsEnabled(env: NodeJS.ProcessEnv = process.env): boolean {
  if (env.JOBS_ENABLED === 'true') return true;
  if (env.JOBS_ENABLED === 'false') return false;
  return env.NODE_ENV === 'production';
}
