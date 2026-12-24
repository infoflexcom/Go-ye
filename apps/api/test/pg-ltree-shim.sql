-- A stand-in for PostgreSQL's `ltree` contrib extension.
--
-- The bundled PostgreSQL in this build sandbox ships only plpgsql and vector, and
-- there is no root to install contrib. The migrations need `ltree` (a column type
-- and four functions), so without this the schema cannot be created and the API
-- cannot be booted against a database at all.
--
-- This implements exactly what the migrations and queries use: the type `ltree`
-- (a domain over text with the standard `ng.lagos.p1` label rules), containment
-- `<@` and `@>`, `nlevel`, and `subpath`. Semantics are "equal, or a dot-boundary
-- descendant", which is what ltree means for a path hierarchy.
--
-- **What this does not prove:** real ltree has GiST index support and a much
-- larger function surface. CI runs the real thing (`postgres:16` with
-- `CREATE EXTENSION ltree`), so nothing here is evidence about production
-- behaviour. It exists so this sandbox can run the API end to end.
--
-- Idempotent: safe to run twice in one database.

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'ltree') THEN
    CREATE DOMAIN ltree AS text
      CHECK (VALUE ~ '^[A-Za-z0-9_]+([.][A-Za-z0-9_]+)*$');
  END IF;
END $$;

CREATE OR REPLACE FUNCTION ltree_nlevel(ltree) RETURNS integer
  LANGUAGE sql IMMUTABLE STRICT AS $$
    SELECT array_length(string_to_array($1::text, '.'), 1)
  $$;

CREATE OR REPLACE FUNCTION ltree_subpath(ltree, integer) RETURNS ltree
  LANGUAGE sql IMMUTABLE STRICT AS $$
    SELECT array_to_string((string_to_array($1::text, '.'))[1:$2], '.')::ltree
  $$;

CREATE OR REPLACE FUNCTION ltree_subpath(ltree, integer, integer) RETURNS ltree
  LANGUAGE sql IMMUTABLE STRICT AS $$
    SELECT array_to_string((string_to_array($1::text, '.'))[$2:$3], '.')::ltree
  $$;

-- `child <@ parent` — equal to, or beneath, parent.
CREATE OR REPLACE FUNCTION ltree_descends(child ltree, parent ltree)
  RETURNS boolean LANGUAGE sql IMMUTABLE STRICT AS $$
    SELECT child::text = parent::text
        OR child::text LIKE (parent::text || '.%')
  $$;

CREATE OR REPLACE FUNCTION ltree_contains(parent ltree, child ltree)
  RETURNS boolean LANGUAGE sql IMMUTABLE STRICT AS $$
    SELECT ltree_descends(child, parent)
  $$;

-- The names the migrations and queries actually spell.
CREATE OR REPLACE FUNCTION nlevel(ltree) RETURNS integer
  LANGUAGE sql IMMUTABLE STRICT AS $$ SELECT ltree_nlevel($1) $$;

CREATE OR REPLACE FUNCTION nlevel(text) RETURNS integer
  LANGUAGE sql IMMUTABLE STRICT AS $$ SELECT ltree_nlevel($1::ltree) $$;

CREATE OR REPLACE FUNCTION subpath(ltree, integer) RETURNS ltree
  LANGUAGE sql IMMUTABLE STRICT AS $$ SELECT ltree_subpath($1, $2) $$;

CREATE OR REPLACE FUNCTION subpath(ltree, integer, integer) RETURNS ltree
  LANGUAGE sql IMMUTABLE STRICT AS $$ SELECT ltree_subpath($1, $2, $3) $$;

CREATE OR REPLACE FUNCTION subpath(text, integer, integer) RETURNS ltree
  LANGUAGE sql IMMUTABLE STRICT AS $$ SELECT ltree_subpath($1::ltree, $2, $3) $$;

-- Operators are not `CREATE OR REPLACE`-able; create them once.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_operator o JOIN pg_type t ON t.oid = o.oprleft
     WHERE o.oprname = '<@' AND t.typname = 'ltree'
  ) THEN
    CREATE OPERATOR <@ (
      LEFTARG = ltree, RIGHTARG = ltree, PROCEDURE = ltree_descends
    );
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_operator o JOIN pg_type t ON t.oid = o.oprleft
     WHERE o.oprname = '@>' AND t.typname = 'ltree'
  ) THEN
    CREATE OPERATOR @> (
      LEFTARG = ltree, RIGHTARG = ltree, PROCEDURE = ltree_contains
    );
  END IF;
END $$;
