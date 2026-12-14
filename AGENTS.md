# AGENTS.md (infra)

For Claude and Antigravity. Planned in Linear, project "Website v3"; read the issue first.

## Always true

- **First, check what needs your review:** in Linear (team `AND`), issues with status **In Review** and the label of the *other* agent (`agent:claude` or `agent:antigravity`); in the app it is the view "Needs review". Review those PRs before starting new work.
  - Antigravity enforces this via [`.agents/hooks.json`](.agents/hooks.json) (`SessionStart` reminder, `PostToolUse` `call_mcp_tool` check recorder, and `PreToolUse` `run_command` gate before `git worktree add` / `checkout -b` / `switch -c` / `gh pr create`; see `andreasvaldal` `docs/agents/workflow.md`).
- **This repo is public.** No secrets, keys, IDs, `.tfvars` or Terraform state in git. Secrets come from
  Kubernetes Secrets / Key Vault / environment variables; commit only `*.example.yaml` / `*.tfvars.example`.
- **One git worktree per issue** (`../infra-and-<n>`), never `main` directly. Branch → PR → review by the other agent → Andreas merges.
- **Never `terraform apply` without Andreas's OK**, and show him the plan first.
- Conventional Commits with the Linear issue ID (`feat: AND-5 ...`).

## Agent review gate (warning only)

- The PR body starts with `Agent: claude` or `Agent: antigravity`: who **built** it.
- The **other** agent reviews and ends with a line on its own: `Approved-by: <agent>` or `Changes-requested-by: <agent>`,
  via `gh pr review <n> --comment --body "..."`. It only counts if posted after the latest commit.
- A red `agent-review` is a warning, not a block: Andreas can still merge, but should not without a reason.

## Where things are

| Path | What |
| --- | --- |
| `azure/andreasvaldal/` | Terraform for andreasvaldal.com v3. Read its README first |
| `argocd/`, `databases/`, `minecraft/`, `portfolio-site/` | Older Kubernetes manifests |
| `.github/workflows/` | gitleaks, Terraform fmt/validate, agent-review |
