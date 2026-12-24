-- 012_task_kind_weekly.sql
-- The reminder ladder ends with a weekly check-in ("weekly after", Master Spec
-- Module C). Add the enum value the ladder already schedules.
ALTER TYPE task_kind ADD VALUE IF NOT EXISTS 'check_in';
