# Deployment tryout

Testing ground for a single GitHub Actions workflow that deploys every
tenant/env strictly in order, pausing for a manual approval at four points.

## The model

One `workflow_dispatch` run (`Deploy`) covers the whole rollout. You fill in
two inputs once:

- `release_hash` — required
- `jira_release_id` — required for prod (`p1`/`p2`), ignored for `d1`/`s1`/`s2`

No tenant/env picker — the single run walks all 13 targets in a fixed order.

Two mechanisms do the work:

- **Order** comes from job `needs:`. Every target is one job, each waiting on
  the previous one, so they run strictly one at a time.
- **Approvals** come from **GitHub Environment required reviewers**. A job that
  targets an environment with reviewers pauses the run until someone approves.
  A GitHub Environment is just an invented gate name you create in repo
  settings — GitHub never talks to Azure and doesn't need to know what the
  Azure environments are.

```
 1. t1 d1
 2. t1 s2
 3. t3 s2
 4. t2 s2
 5. t1 s1
   === approve (gate 1) ===
 6. t1 p2
 7. t1 p1
   === approve (gate 2) ===
 8. t2 s1
   === approve (gate 3) ===
 9. t2 p2
10. t2 p1
   === approve (gate 4) ===
11. t3 s1
12. t3 p2
13. t3 p1
```

## Files

- `.github/workflows/deploy.yml` — orchestrator; one job per target, chained.
- `.github/workflows/_deploy-target.yml` — reusable workflow doing one deploy;
  holds the `environment:` (the gate) and the prod Jira-id check.
- `scripts/deploy.sh` — stand-in deploy; replace with the real Azure deploy.

## One-time GitHub setup

Create one Environment per target (Settings → Environments). These names are
arbitrary gate labels — they don't have to exist anywhere in Azure:

```
t1-d1  t1-s2  t3-s2  t2-s2  t1-s1
t1-p2  t1-p1
t2-s1  t2-p2  t2-p1
t3-s1  t3-p2  t3-p1
```

Add **required reviewers** to the four that start each gated block, so the run
pauses before them:

```
t1-p2   (gate 1)
t2-s1   (gate 2)
t2-p2   (gate 3)
t3-s1   (gate 4)
```

Leave the other nine without reviewers so they flow straight through. Per-env
Azure secrets, service-principal creds, URLs, and branch rules also live on
these environments.

> Required reviewers on Environments need GitHub Team/Enterprise for private
> repos — which this repo is on, so it's available.

## Notes

- Prod pairs go `p2 -> p1`; flip the `needs:` on `*-p1` to reorder.
- `jira_release_id` is enforced only for `p*` targets (see `_deploy-target.yml`).
- `scripts/deploy.sh` just echoes; swap in the real `az`/helm/terraform call.
