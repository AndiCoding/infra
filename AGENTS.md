# AGENTS.md (infra)

For Claude and Antigravity. Planned in Linear, project "Website v3"; read the issue first.

## Always true

- **First, check open reviews:** run `powershell -ExecutionPolicy Bypass -File ..\scripts\open-reviews.ps1` and read `..\OPEN-REVIEWS.md` (both live in the `Agentic` folder, outside git). If a PR there says **Must review: you**, review it before starting new work.
- **This repo is public.** No secrets, keys, IDs, `.tfvars` or Terraform state in git. Secrets come from
  Kubernetes Secrets / Key Vault / environment variables; commit only `*.example.yaml` / `*.tfvars.example`.
- **One git worktree per issue** (`../infra-and-<n>`), never `main` directly. Branch → PR → review by the other agent → Andreas merges.
- **Never `terraform apply` without Andreas's OK**, and show him the plan first.
- Conventional Commits with the Linear issue ID (`feat: AND-5 ...`).

## Agent review gate (blocking here)

- The PR body starts with `Agent: claude` or `Agent: antigravity`: who **built** it.
- The **other** agent reviews and ends with a line on its own: `Approved-by: <agent>` or `Changes-requested-by: <agent>`,
  via `gh pr review <n> --comment --body "..."`. It only counts if posted after the latest commit.
- `main` requires the `agent-review` status to be green before a merge.

## Where things are

| Path | What |
| --- | --- |
| `azure/andreasvaldal/` | Terraform for andreasvaldal.com v3. Read its README first |
| `argocd/`, `databases/`, `minecraft/`, `portfolio-site/` | Older Kubernetes manifests |
| `.github/workflows/` | gitleaks, Terraform fmt/validate, agent-review |
