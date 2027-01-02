# Deployment runbook

For the person deploying Go-Ye. Every command here is one that
`.github/workflows/deploy.yml` already runs — this is the same procedure by hand,
for the day the workflow is unavailable, or for understanding what it does.

**Read [`CREDENTIALS_NEEDED.md`](CREDENTIALS_NEEDED.md) first.** Nothing below works
without those secrets, and this document assumes they are set.

---

## 0. What is deployed, and where

| Thing | Staging | Production |
|---|---|---|
| API URL | `https://api.staging.goye.ng` | `https://api.goye.ng` |
| ECS cluster | `goye-staging-cluster` | `goye-prod-cluster` |
| ECS service | `goye-staging-api` | `goye-prod-api` |
| Task definition family | `goye-api` | `goye-api` |
| Database | same RDS instance, separate `goye` database per environment | |
| Redis | separate cluster per environment, `noeviction` | |
| Secrets | SSM `/goye-staging/*` | SSM `/goye-prod/*` |
| Release catalogue | terraform `release_*` variables | same |
| Downloads | `https://downloads.goye.ng` | |

Terraform owns the cluster, service, database, cache, buckets, certificates and
alarms. The deploy workflow owns only the **task definition revision** and the ECS
service pointer. That split is deliberate: a rollback is "deploy the previous
commit", not a `terraform apply` that might also change a database.

---

## 1. Normal deploy (staging, then production)

```
# staging: automatic on any push to main touching apps/api or infra
git push origin main

# production: manual, from the Actions tab, or:
gh workflow run deploy.yml -f environment=prod -f image_tag=<commit-sha>
```

What happens, in this order, and why the order is not negotiable:

1. **Image built and tagged with the commit SHA** — never `latest`. A mutable tag
   means the artefact tested is not necessarily the artefact running.
2. **The image is pushed, and the workflow records the digest.** The task
   definition references the digest, so what runs cannot be re-tagged underneath it.
3. **The target database is checked** (`schema_migrations` is reachable), so a
   connection problem fails before anything is migrated.
4. **Migrations run against `DATABASE_ADMIN_URL`, before any new task starts.** A
   rolling deploy that starts new code against an old schema is the classic way to
   take a service down; this is the step that prevents it.
5. **A new task definition revision is registered** and the service is pointed at it.
6. **`aws ecs wait services-stable`** — the workflow does not report success until
   ECS says the rollout settled.
7. **Smoke test:** `GET /health` must answer `200` **and** contain `"schema":true`.
   A 200 with `"schema":false` means the migrations did not land and the API is
   answering against a half-built database. The deploy fails.

`deployment_minimum_healthy_percent = 100`, so no task is stopped before a
replacement is healthy. On a two-task production service this means a rollout needs
brief extra capacity; that is the intended trade.

---

## 2. Before you deploy to production

Run through this list every time. It takes five minutes.

- [ ] **Staging is green** on the same commit, including the smoke test.
- [ ] **The API suite passes locally or in CI:** `npm run test:cov -- --ci` in
      `apps/api` — 339/339, thresholds met.
- [ ] **The migration is reversible in principle, and you know how.** Read the new
      file in `apps/api/src/db/migrations/`. If it drops or renames a column, the
      old tasks still running during the rollout will break: deploy in two steps
      (add the column, deploy, then remove the old one in a later release).
- [ ] **A recent backup exists.** RDS keeps 30 days of PITR; confirm the latest
      automated snapshot is from today. `infra/scripts/test-restore.sh` proves the
      restore *works* — it is not a substitute for this check on the day.
- [ ] **You know the previous commit SHA.** That is the rollback.
- [ ] **It is not during a service.** Sunday 09:00–13:00 is when parish leaders use
      the app. Deploy on a Tuesday.

---

## 3. Rollback

Fast, and the first thing to reach for if the smoke test fails or users report
errors that started with this deploy.

```
gh workflow run deploy.yml -f environment=prod -f image_tag=<previous-sha>
```

That builds the earlier commit again and rolls the service back. It is safe
**unless the migration already ran** — code rolls back, schema does not.

If the failing deploy included a migration:

1. **Do not** re-run an older image against a newer schema without reading the
   migration. Most are additive and harmless; anything that dropped or renamed a
   column is not.
2. Roll back the migration by hand if it is safe to (`apps/api/src/db/migrations/`
   does not carry `down` files — each migration is reviewed as a one-way step).
3. If it is not safe, the fastest correct response is usually a **forward fix**:
   a small commit that adapts the new code to the new schema, deployed normally.

Emergency stop, when a deploy is actively making things worse:

```
aws ecs update-service --cluster goye-prod-cluster --service goye-prod-api \
  --desired-count 0
```

That takes the API offline. Every client then shows "Cannot reach the server" and
queues writes locally (offline support is designed for exactly this), so no field
data is lost — but nobody can sign in either. Use it only when the API is serving
wrong answers rather than no answers.

---

## 4. Restoring the database

**Only** when the database is corrupt or has lost data, never to "clean up".

The drilled procedure (`infra/scripts/test-restore.sh`) is the reference: dump,
restore into a **separate** database, re-grant the application role, then assert
that the restored copy is actually intact — policies present, no broken ltree path,
no unit at the wrong depth. Restoring into the same database as the source proves
nothing, because the counts trivially match.

Against RDS, restore is a **point-in-time restore into a new instance**, then a
swap:

1. Note the target time (UTC). "Just before the bad deploy" is `deploy_started_at`
   minus a minute.
2. Console → RDS → the instance → *Maintenance & backups* → *Restore to point in
   time*. RDS creates a **new** instance; the original is untouched.
3. Point `DATABASE_ADMIN_URL` and `DATABASE_URL` at the new instance (SSM
   `/goye-prod/db/*`), redeploy so the tasks pick up the new parameters.
4. **Re-grant the application role.** A restored instance carries no `goye_app`
   privileges beyond what the snapshot held; `test-restore.sh` does this and the
   manual path must too, or every request fails closed with an empty result set
   (which looks like "the data is gone" and is not).
5. Delete the broken instance **only** after the new one has served traffic for a
   day.

---

## 5. Publishing a client release

The API publishes what the current release is, at
`GET /releases/latest?platform=windows&version=0.5.0&build=5`. Bump it **when the
artefact exists**, not before — otherwise every client is told to update to
something nobody can download.

The catalogue is **terraform variables**, deliberately, not SSM values typed into a
console: a release is something you want in `git log`, reviewed, with the hash in
the diff.

```
cd infra/terraform
# 1. Upload the artefact, then compute the hash from the file you uploaded:
sha256sum GoYe-Setup-0.6.0.exe

# 2. Set the values in env/prod.tfvars (or a tfvars file of your own):
#      release_windows_version = "0.6.0"
#      release_windows_build   = 6
#      release_windows_url     = "https://downloads.goye.ng/GoYe-Setup-0.6.0.exe"
#      release_windows_size    = 48234496
#      release_windows_sha256  = "<the hash from step 1>"

# 3. Apply. This updates the task definition's environment and rolls the service.
terraform apply -var-file=env/prod.tfvars
```

If you leave the `RELEASE_*` variables **unset entirely**, the API falls back to its
built-in catalogue in `apps/api/src/releases/releases.service.ts` — useful for a
first deploy, useless for publishing a real release.

After applying, verify the value the clients will actually see:

```
curl -s 'https://api.goye.ng/releases/latest?platform=windows&version=0.5.0&build=5'
```

**`RELEASE_WINDOWS_SHA256` is not optional.** Without it the API publishes `null`
and the desktop updater **refuses** to run the download — by design (D-49). A hash
that does not match the file makes every Windows client refuse the update, which is
the correct behaviour and looks like "the updater is broken". Compute it from the
file you actually uploaded.

`RELEASE_<PLATFORM>_MINIMUM` is the **gate**: a client below it is told the update
is required and cannot dismiss it. Raise it only when the old build genuinely cannot
work against the new API.

---

## 6. First-time setup, once

```
cd infra/terraform
terraform init -backend-config=env/staging.backend.hcl
terraform apply -var-file=env/staging.tfvars      # ~15 min: RDS is slow

# production, after staging is proven
terraform init -backend-config=env/prod.backend.hcl \
               -reconfigure
terraform apply -var-file=env/prod.tfvars
```

Then, **once per environment**:

```
# secrets the API needs at runtime (see apps/api/.env.example for the full list)
# The JWT secret is a terraform variable (`jwt_secret`); generate one and put it in
# an untracked tfvars file, never in env/prod.tfvars if that file is committed.
openssl rand -base64 48
```

And create the first Admin — never by seeding a password into source:

```
cd apps/api
DATABASE_ADMIN_URL=... SEED_ADMIN_PASSWORD='<generated>' npm run bootstrap:admin
```

The account is created with `mustChangePassword`, so the generated password works
for exactly one sign-in and the person must choose their own (D-48). Print the
password **once**, hand it over in person, and do not keep a copy.

---

## 7. When something is wrong

| Symptom | Look at | Usually |
|---|---|---|
| `/health` answers `"schema":false` | the migration step in the deploy log | migrations did not run or failed; do not serve traffic |
| `/health` answers `"database":"down"` | SSM `DATABASE_URL`, RDS security group | the app role, or the instance, not the code |
| Every list screen empty, no error | the `goye_app` role's `GRANT`s | a restore without re-granting (see §4) |
| Clients told to update to a version nobody can download | `release_*` variables | published before the artefact was uploaded |
| Windows clients refuse every update | `release_windows_sha256` vs the file | a hash computed from a different build |
| 429 everywhere, `cap_reached` | `RATE_LIMIT_*`, `TRUST_PROXY` | `TRUST_PROXY` unset behind the ALB: every client shares one IP |
| Login fails for everyone but Admin | SMS provider key in SSM | OTP is mocked, or the provider rejected the sender ID |

Logs:

```
aws logs tail /ecs/goye-prod-api --follow --since 15m
```

---

## 8. What has never been run

Stated plainly, because a runbook that implies more confidence than exists is worse
than none:

- `terraform apply` has **not** been run against a real AWS account. There is no
  AWS account available to the person who wrote it; the configuration has been
  checked structurally (`tools/check_terraform.py`), formatted and validated in CI,
  and reviewed, but the first real apply will find something.
- The deploy workflow has **not** executed. It parses as YAML, every step was
  written against the AWS CLI's documented behaviour, and the task-definition
  rewrite was tested as a standalone Node script — but it has not deployed.
- `bootstrap:admin` **has** been run against a real PostgreSQL; it is the 6.2 test
  suite.
- The restore drill **has** been run against a real PostgreSQL, minus `pg_dump`
  (the sandbox has no client tools, so the script exits 77 there). The three
  assertions it makes were run separately as SQL and passed.

The first person to run this should expect to fix something in §6 and then update
this section with what it was.
