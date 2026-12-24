-- A local harness for the Phase 8.1 KPI queries.
--
-- Why this file exists: the sandbox that produced this phase has PostgreSQL 16.2
-- but no `ltree` extension (the bundled build ships only plpgsql and vector), and
-- no root to install contrib. The KPI SQL is the part of 8.1 most likely to be
-- wrong — three statements with a dozen aggregates over eight tables — and a
-- report that throws on a real database is worthless.
--
-- So this builds the *tables and columns the KPI queries touch* with `ltree`
-- replaced by `text` plus one operator: `<@`, implemented as "equal, or a
-- descendant at a dot boundary". That is exactly what the KPI queries use ltree
-- for. Everything else — column names, joins, aggregates, the period filters —
-- runs as written against the real PostgreSQL.
--
-- **What this does not prove** and CI does: that PostgreSQL's own `ltree` has the
-- same semantics, and that RLS narrows the report for a non-Admin caller. The
-- hierarchy suite runs against real `ltree` (compose brings a full Postgres).
--
-- Run: psql <this file> then the three statements from kpis.service.ts with the
-- period parameters. See tools/verify_kpis_sql.sh.

DROP SCHEMA IF EXISTS kpi_probe CASCADE;
CREATE SCHEMA kpi_probe;
SET search_path TO kpi_probe;

-- ---------------------------------------------------------------- ltree shim
CREATE FUNCTION ltree_descends(child text, parent text) RETURNS boolean
  LANGUAGE sql IMMUTABLE AS $$
    SELECT child = parent
        OR child LIKE parent || '.%'
  $$;

CREATE OPERATOR <@ (
  LEFTARG = text, RIGHTARG = text, PROCEDURE = ltree_descends
);

-- --------------------------------------------------------------------- tables
CREATE TABLE org_units (
  id        uuid PRIMARY KEY,
  parent_id uuid,
  level     text NOT NULL,
  name      text NOT NULL,
  path      text NOT NULL,
  is_active boolean NOT NULL DEFAULT true
);

CREATE TABLE users (
  id        uuid PRIMARY KEY,
  role      text NOT NULL,
  org_unit_id uuid,
  is_active boolean NOT NULL DEFAULT true
);

CREATE TABLE unit_stats (
  unit_id         uuid PRIMARY KEY,
  direct_converts integer NOT NULL DEFAULT 0,
  total_converts  integer NOT NULL DEFAULT 0,
  direct_members  integer NOT NULL DEFAULT 0,
  total_members   integer NOT NULL DEFAULT 0,
  contacted_24h   integer NOT NULL DEFAULT 0,
  neglected_count integer NOT NULL DEFAULT 0,
  baptised_count  integer NOT NULL DEFAULT 0,
  by_stage        jsonb NOT NULL DEFAULT '{}'::jsonb,
  new_this_week   integer NOT NULL DEFAULT 0,
  new_this_month  integer NOT NULL DEFAULT 0
);

CREATE TABLE converts (
  id                uuid PRIMARY KEY,
  decision_date     date NOT NULL,
  owner_org_unit_id uuid NOT NULL,
  assigned_parish_id uuid,
  stage             text NOT NULL DEFAULT 'New Convert',
  status            text NOT NULL DEFAULT 'active'
);

CREATE TABLE followup_tasks (
  id               uuid PRIMARY KEY,
  convert_id       uuid NOT NULL,
  assigned_user_id uuid,
  kind             text NOT NULL,
  due_at           timestamptz NOT NULL,
  status           text NOT NULL DEFAULT 'pending',
  completed_at     timestamptz
);

CREATE TABLE followup_logs (
  id         uuid PRIMARY KEY,
  convert_id uuid NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE stage_history (
  id         uuid PRIMARY KEY,
  convert_id uuid NOT NULL,
  to_stage   text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE tract_shares (
  id                uuid PRIMARY KEY,
  shared_by_user_id uuid,
  org_unit_id       uuid NOT NULL,
  opens             integer NOT NULL DEFAULT 0,
  created_at        timestamptz NOT NULL DEFAULT now()
);
