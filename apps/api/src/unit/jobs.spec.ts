import { summaryLine } from '../jobs/jobs.service';
import { JOB_SCHEDULES, jobsEnabled } from '../jobs/job-schedule';

describe('job summary line', () => {
  it('is one line of counts, with no personal data', () => {
    const line = summaryLine(
      'push_dispatch',
      { considered: 3, sent: 2, failed: 0 },
      14,
    );
    expect(line).toBe(
      'job=push_dispatch outcome=ok considered=3 sent=2 failed=0 duration_ms=14',
    );
    expect(line).not.toMatch(/\n/);
    expect(line).not.toMatch(/\+?\d{7,}/); // no phone-length digit runs
  });
});

describe('jobs enabled', () => {
  it('runs in production by default', () => {
    expect(jobsEnabled({ NODE_ENV: 'production' })).toBe(true);
  });

  it('is off in development and test unless switched on', () => {
    expect(jobsEnabled({ NODE_ENV: 'test' })).toBe(false);
    expect(jobsEnabled({ NODE_ENV: 'development' })).toBe(false);
    expect(jobsEnabled({ NODE_ENV: 'test', JOBS_ENABLED: 'true' })).toBe(true);
  });

  it('can be switched off in production', () => {
    expect(jobsEnabled({ NODE_ENV: 'production', JOBS_ENABLED: 'false' })).toBe(
      false,
    );
  });
});

describe('job schedule', () => {
  it('has every automatic job and no audit purge', () => {
    const names = JOB_SCHEDULES.map((s) => s.name).sort();
    expect(names).toEqual([
      'device_token_purge',
      'followup_escalation',
      'push_dispatch',
      'unit_stats_refresh',
    ]);
  });
});
