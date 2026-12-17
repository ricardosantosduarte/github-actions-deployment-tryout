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
   === approve (gate) ===            === approve (gate) ===         === approve (gate) ===
   t1 p2 -> t1 p1                    t2 s1 -> t2 p2 -> t2 p1        t3 s1 -> t3 p2 -> t3 p1
```

After Section 1 is green, the three branches fan out in parallel — each has one
gate at its start and runs sequentially inside. Approve the three gates
independently, in any order. Within a branch nothing pauses; if you want each
prod step to pause, add required reviewers to that prod's environment too.

## Files

- `.github/workflows/deploy.yml` — orchestrator. Section 1 + t1 prod inline;
  t2/t3 delegated to `deploy-tenant.yml`.
- `.github/workflows/deploy-tenant.yml` — one tenant's `s1 -> p2 -> p1`
  promotion. Has **both** `workflow_dispatch` (run standalone from the Actions
  page, pick a tenant) and `workflow_call` (the orchestrator calls it).
- `.github/workflows/_deploy-target.yml` — reusable workflow doing one deploy;
  holds the `environment:` (the gate) and the prod Jira-id check.
- `scripts/deploy.sh` — stand-in deploy; replace with the real Azure deploy.

## Calling a workflow from a workflow

`deploy.yml` calls `deploy-tenant.yml` with `uses:` at the **job** level (not
step level — that's how you call a workflow vs. an action). The called
workflow must declare `on: workflow_call`. Nesting here is three deep, under
the limit of four:

```
deploy.yml  ->  deploy-tenant.yml  ->  _deploy-target.yml
```

The dual-trigger trick: `deploy-tenant.yml` lists both `workflow_dispatch` and
`workflow_call`, so the same file is runnable by a human from the UI and
callable by the orchestrator — no duplication. Secrets pass down with
`secrets: inherit`. The approval gates still fire because the called jobs reach
their `environment:` exactly as inline jobs would.

## One-time GitHub setup

Create one Environment per target (Settings → Environments). These names are
arbitrary gate labels — they don't have to exist anywhere in Azure:

```
t1-d1  t1-s2  t3-s2  t2-s2  t1-s1
t1-p2  t1-p1
t2-s1  t2-p2  t2-p1
t3-s1  t3-p2  t3-p1
```

Add **required reviewers** to the three that start each gated section, so the
run pauses before them:

```
t1-p2   (gate 1 — into t1 prod)
t2-s1   (gate 2 — into section 2)
t3-s1   (gate 3 — into section 3)
```

Leave the other ten without reviewers so they flow straight through. Per-env
Azure secrets, service-principal creds, URLs, and branch rules also live on
these environments.

> Required reviewers on Environments need GitHub Team/Enterprise for private
> repos — which this repo is on, so it's available.

## Notes

- Prod pairs go `p2 -> p1`; flip the `needs:` on `*-p1` to reorder.
- `jira_release_id` is enforced only for `p*` targets (see `_deploy-target.yml`).
- `scripts/deploy.sh` just echoes; swap in the real `az`/helm/terraform call.
