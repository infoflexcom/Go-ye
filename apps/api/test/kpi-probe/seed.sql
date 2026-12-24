-- Fixture for the KPI probe: a small, exact hierarchy where every KPI has a
-- known right answer. The numbers are chosen so a wrong aggregate is visible —
-- the period deliberately excludes rows that sit in the same tables.
--
-- Ids are written out because a UUID validator is a good thing to trip over
-- rather than paste around: `...a1` is Nigeria, `...a2` Lagos Region, and so on.
SET search_path TO kpi_probe;

-- Nigeria (…c1) > Lagos Region (…c2) > Province (…c3) > Parish (…c4)
-- Ghana   (…c5) > Accra Region (…c6) > Province (…c7) > Parish (…c8)
INSERT INTO org_units (id, parent_id, level, name, path) VALUES
  ('a0000000-0000-4000-8000-000000000001', NULL, 'country',  'Nigeria',            'ng'),
  ('a0000000-0000-4000-8000-000000000002', 'a0000000-0000-4000-8000-000000000001', 'region',   'Lagos Region',       'ng.lagos'),
  ('a0000000-0000-4000-8000-000000000003', 'a0000000-0000-4000-8000-000000000002', 'province', 'Nigeria Province 1', 'ng.lagos.p1'),
  ('a0000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000003', 'parish',   'Parish 1 Area 1',    'ng.lagos.p1.pa1'),
  ('a0000000-0000-4000-8000-000000000005', NULL, 'country',  'Ghana',              'gh'),
  ('a0000000-0000-4000-8000-000000000006', 'a0000000-0000-4000-8000-000000000005', 'region',   'Accra Region',       'gh.accra'),
  ('a0000000-0000-4000-8000-000000000007', 'a0000000-0000-4000-8000-000000000006', 'province', 'Ghana Province 1',   'gh.accra.p1'),
  ('a0000000-0000-4000-8000-000000000008', 'a0000000-0000-4000-8000-000000000007', 'parish',   'Parish 1 Area 1 GH', 'gh.accra.p1.pa1');

-- Cache rows. In production the triggers keep these rolling up from the leaves;
-- here they are set so the country sums are 10 + 6 converts and 12 + 6 members.
INSERT INTO unit_stats (unit_id, total_converts, total_members) VALUES
  ('a0000000-0000-4000-8000-000000000001', 10, 12),
  ('a0000000-0000-4000-8000-000000000002', 10, 12),
  ('a0000000-0000-4000-8000-000000000003', 10, 12),
  ('a0000000-0000-4000-8000-000000000004', 10, 12),
  ('a0000000-0000-4000-8000-000000000005',  6,  6),
  ('a0000000-0000-4000-8000-000000000006',  6,  6),
  ('a0000000-0000-4000-8000-000000000007',  6,  6),
  ('a0000000-0000-4000-8000-000000000008',  6,  6);

INSERT INTO users (id, role) VALUES
  ('b0000000-0000-4000-8000-000000000001', 'SOUL_WINNER');

-- 10 converts decided in Q1 in Nigeria, 1 outside Q1, 3 in Ghana.
-- So `decisions` for Q1 is 13, and for the year is 14.
INSERT INTO converts (id, decision_date, owner_org_unit_id, assigned_parish_id) VALUES
  ('c0000000-0000-4000-8000-000000000001', '2026-02-10', 'a0000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000004'),
  ('c0000000-0000-4000-8000-000000000002', '2026-02-11', 'a0000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000004'),
  ('c0000000-0000-4000-8000-000000000003', '2026-02-12', 'a0000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000004'),
  ('c0000000-0000-4000-8000-000000000004', '2026-02-13', 'a0000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000004'),
  ('c0000000-0000-4000-8000-000000000005', '2026-02-14', 'a0000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000004'),
  ('c0000000-0000-4000-8000-000000000006', '2026-02-15', 'a0000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000004'),
  ('c0000000-0000-4000-8000-000000000007', '2026-02-16', 'a0000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000004'),
  ('c0000000-0000-4000-8000-000000000008', '2026-02-17', 'a0000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000004'),
  ('c0000000-0000-4000-8000-000000000009', '2026-02-18', 'a0000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000004'),
  ('c0000000-0000-4000-8000-00000000000a', '2026-02-19', 'a0000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000004'),
  -- outside Q1: must not count in the quarter, must count in the year
  ('c0000000-0000-4000-8000-00000000000b', '2026-05-01', 'a0000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000004'),
  -- Ghana, in Q1
  ('c0000000-0000-4000-8000-00000000000c', '2026-02-20', 'a0000000-0000-4000-8000-000000000008', 'a0000000-0000-4000-8000-000000000008'),
  ('c0000000-0000-4000-8000-00000000000d', '2026-02-21', 'a0000000-0000-4000-8000-000000000008', 'a0000000-0000-4000-8000-000000000008'),
  ('c0000000-0000-4000-8000-00000000000e', '2026-02-22', 'a0000000-0000-4000-8000-000000000008', 'a0000000-0000-4000-8000-000000000008');

-- Contacted "within 24 hours": five of the thirteen = 38%.
--
-- The window is the decision day plus the day after, because only a date is
-- recorded and the moment of decision is unknown (see the comment in the SQL).
--   converts 1 and 2: a log an hour or two after the decision      (2)
--   convert 4:        a Day-1 call completed the next day          (1)
--   convert 5:        a Day-1 call completed the same evening      (1)
--   convert 7:        a Day-1 call completed a day late, but still
--                     inside the day-after window                  (1)
--   convert 3:        a log 25 hours after deciding, on the second
--                     day after — outside the window, and a useful
--                     check that it is not simply "any log at all"
-- A tighter rule — the decision day only — measures 15% (2/13) on this same
-- fixture, calling three people contacted a day late "uncontacted". That is why
-- the wider window is the one documented, and why the difference is measured
-- rather than asserted.
INSERT INTO followup_logs (id, convert_id, created_at) VALUES
  ('d0000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000001', '2026-02-10 10:00+00'),
  ('d0000000-0000-4000-8000-000000000002', 'c0000000-0000-4000-8000-000000000002', '2026-02-11 10:00+00'),
  ('d0000000-0000-4000-8000-000000000003', 'c0000000-0000-4000-8000-000000000003', '2026-02-13 13:00+00');

INSERT INTO followup_tasks (id, convert_id, kind, due_at, status, completed_at) VALUES
  -- completed on the day of the decision +1: inside 24h of deciding
  ('e0000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000004', 'call', '2026-02-14 09:00+00', 'done',    '2026-02-14 12:00+00'),
  ('e0000000-0000-4000-8000-000000000002', 'c0000000-0000-4000-8000-000000000005', 'call', '2026-02-15 09:00+00', 'done',    '2026-02-15 18:00+00'),
  -- due in the period, pending: counts against completion
  ('e0000000-0000-4000-8000-000000000003', 'c0000000-0000-4000-8000-000000000006', 'call', '2026-02-16 09:00+00', 'pending', NULL),
  ('e0000000-0000-4000-8000-000000000004', 'c0000000-0000-4000-8000-000000000007', 'pray', '2026-02-17 09:00+00', 'done',    '2026-03-02 09:00+00');

-- Baptised within six months: converts 1 and 2 (2 of 13 = 15%).
-- Convert 3 reached it nine months later: outside the window.
-- Convert 11 is outside the period entirely: neither numerator nor denominator.
INSERT INTO stage_history (id, convert_id, to_stage, created_at) VALUES
  ('f0000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000001', 'Baptised',           '2026-04-10 10:00+00'),
  ('f0000000-0000-4000-8000-000000000002', 'c0000000-0000-4000-8000-000000000002', 'Baptised',           '2026-06-10 10:00+00'),
  ('f0000000-0000-4000-8000-000000000003', 'c0000000-0000-4000-8000-000000000003', 'Baptised',           '2026-11-12 10:00+00'),
  ('f0000000-0000-4000-8000-000000000004', 'c0000000-0000-4000-8000-00000000000b', 'Baptised',           '2026-06-01 10:00+00'),
  -- Planted within six months: convert 4 only (1 of 13 = 8%)
  ('f0000000-0000-4000-8000-000000000005', 'c0000000-0000-4000-8000-000000000004', 'Planted in Parish',  '2026-07-01 10:00+00');

-- Tracts: 3 in the period (2 + 1 + 0 opens = 3), 1 outside it with 9 opens
-- that must not leak into the quarter.
INSERT INTO tract_shares (id, shared_by_user_id, org_unit_id, opens, created_at) VALUES
  ('90000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000004', 2, '2026-02-05 10:00+00'),
  ('90000000-0000-4000-8000-000000000002', 'b0000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000004', 1, '2026-02-06 10:00+00'),
  ('90000000-0000-4000-8000-000000000003', 'b0000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000008', 0, '2026-03-01 10:00+00'),
  ('90000000-0000-4000-8000-000000000004', 'b0000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000004', 9, '2026-06-01 10:00+00');
