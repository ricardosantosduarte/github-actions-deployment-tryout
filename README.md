# Deployment tryout

Testing ground for a single GitHub Actions workflow that deploys every
tenant/env strictly in order, pausing for a manual approval at four points.

## The model

One `workflow_dispatch` run (`Deploy`) covers the whole rollout. You fill in
these inputs once:

- `app` — dropdown: `app` / `bff` / `main`
- `release_hash` — required
- `jira_release_id` — required for prod (`p1`/`p2`), ignored for `d1`/`s1`/`s2`

No tenant/env picker — the single run walks all 13 targets in a fixed order.

Two mechanisms do the work:

- **Order** comes from job `needs:`. Section 1 runs in parallel; everything
  after is sequential.
- **Approvals** come from **GitHub Environment required reviewers**. A job that
  targets an environment with reviewers pauses the run until someone approves.
  A GitHub Environment is just an invented gate name you create in repo
  settings — GitHub never talks to Azure and doesn't need to know what the
  Azure environments are.

```
Section 1 (parallel, on dispatch):   t1 d1   t1 s2   t3 s2   t2 s2   t1 s1
                                              │ (all green)
        ┌─────────────────────────────────────┼─────────────────────────────┐
   🔒 t1 p2 -> 🔒 t1 p1          🔒 t2 s1 -> 🔒 t2 p2 -> 🔒 t2 p1   🔒 t3 s1 -> 🔒 t3 p2 -> 🔒 t3 p1
```

After Section 1 is green, the three branches fan out in parallel and advance
concurrently. Every step past Section 1 is gated (🔒) — the run pauses for
approval before each one. To drop a gate, remove the required reviewers from
that step's environment.

## Files

- `.github/workflows/deploy.yml` — orchestrator; one job per target, each with
  a readable `name:` for the Actions UI.
- `.github/workflows/_deploy-target.yml` — reusable workflow (`workflow_call`)
  doing one deploy; holds the `environment:` (the gate) and the prod Jira-id
  check. Called by `deploy.yml` with `uses:` at the job level.
- `scripts/deploy.sh` — stand-in deploy; replace with the real Azure deploy.

## One-time GitHub setup

Create one Environment per target (Settings → Environments), named exactly as
below. These names are shown in the "Review deployments" approval dialog, so
they're human-readable. They don't have to exist anywhere in Azure:

```
Tenant 1 - D1    Tenant 1 - S2    Tenant 3 - S2    Tenant 2 - S2    Tenant 1 - S1
Tenant 1 - P2    Tenant 1 - P1
Tenant 2 - S1    Tenant 2 - P2    Tenant 2 - P1
Tenant 3 - S1    Tenant 3 - P2    Tenant 3 - P1
```

Add **required reviewers** to these 8 — every step past Section 1 — so the run
pauses before each:

```
Tenant 1 - P2    Tenant 1 - P1
Tenant 2 - S1    Tenant 2 - P2    Tenant 2 - P1
Tenant 3 - S1    Tenant 3 - P2    Tenant 3 - P1
```

Leave the five Section 1 environments (`Tenant 1 - D1/S2/S1`, `Tenant 2 - S2`,
`Tenant 3 - S2`) without reviewers so they flow straight through. Per-env
Azure secrets, service-principal creds, URLs, and branch rules also live on
these environments.

> Required reviewers on Environments need GitHub Team/Enterprise for private
> repos — which this repo is on, so it's available.

## Notes

- Prod pairs go `p2 -> p1`; flip the `needs:` on `*-p1` to reorder.
- `jira_release_id` is enforced only for `p*` targets (see `_deploy-target.yml`).
- `scripts/deploy.sh` just echoes; swap in the real `az`/helm/terraform call.
