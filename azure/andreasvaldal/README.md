# andreasvaldal.com v3: Azure infrastructure

Terraform for [AndiCoding/andreasvaldal](https://github.com/AndiCoding/andreasvaldal). Planned in Linear, project "Website v3".

**This repo is public.** Nothing secret goes in here: no keys, no state, no `.tfvars`.
The subscription comes from `ARM_SUBSCRIPTION_ID` or your `az login`, never from code.

## Stacks

| Stack | State | What | Destroy? |
| --- | --- | --- | --- |
| `bootstrap/` | local (git-ignored) | Storage account for all other state (Entra ID auth only, versioned) | never |
| `persistent/` | `persistent.tfstate` | Cosmos DB (free tier, Sweden Central: Norway East had no capacity), Key Vault, App Configuration (free tier) | never (`prevent_destroy`) |
| `envs/staging/` | `app-staging.tfstate` | Static Web App (+ review apps), Container Apps API, identity, roles, `blog` flag | safe |
| `envs/prod/` | `app-prod.tfstate` | Same as staging, from `modules/app/` | safe |

App stacks find the persistent resources **by name**, so there's no shared state between stacks.

## Security model

- **No keys anywhere.** Cosmos DB and App Configuration have local auth disabled; the API's user-assigned
  managed identity gets data-plane roles (Cosmos Data Contributor, App Configuration Data Reader, Key Vault Secrets User).
- The state storage account has shared keys disabled, so the backend uses Entra ID (`use_azuread_auth`).
- Feature flags (`blog`, label = environment) are created off and then flipped by hand; Terraform ignores their value.

## Run it (first time)

```bash
az login --tenant <tenant-id>
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)

cd bootstrap  && terraform init && terraform apply   # once
cd ../persistent && terraform init && terraform apply
cd ../envs/staging && terraform init && terraform apply
cd ../prod && terraform init && terraform apply
```

CI (`.github/workflows/terraform.yml`) runs `fmt` and `validate` on PRs. Manual rollout and rollback for
`azure/andreasvaldal/` is available via **Actions → Azure Deploy & Rollback**
(`.github/workflows/azure-deploy.yml`) with `stack`, `action` (defaults to `plan`; `destroy` is blocked on
`persistent`), and optional `git_ref` (specify a previous commit SHA or tag on `main` to roll back; unmerged refs are rejected).

- **GitHub Environments:** `plan` runs ungated. `apply`/`destroy` on `envs/staging` targets the
  `azure-staging` environment, while `apply`/`destroy` on `envs/prod` and `apply` on `persistent` target
  the `azure-prod` environment (configure a required reviewer on `azure-prod` in repository settings).
- **OIDC & RBAC (separate from `AndiCoding/andreasvaldal`):** `AndiCoding/infra` needs its own Entra ID
  federated credentials (`repo:AndiCoding/infra:ref:refs/heads/main`,
  `repo:AndiCoding/infra:environment:azure-staging`, `repo:AndiCoding/infra:environment:azure-prod`) and
  its own repository variables (`AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`), plus
  optional secret `BUDGET_CONTACT_EMAIL` (`TF_VAR_budget_contact_email`). Because the stacks create Azure
  RBAC and Cosmos SQL role assignments, the identity needs **Owner** (or **Contributor** + **Role Based
  Access Control Administrator**) on the target scope, plus **Storage Blob Data Contributor** on
  `standreasvaldaltfstate`.
- **Rollback note:** rolling back via `git_ref` replays the older Terraform code against current state,
  which will also destroy resources added since that commit. Always run `action: plan` with the same
  `git_ref` first to inspect the diff before applying.

## Cost & Monitoring

About 0 kr/month at portfolio traffic: free tiers for Cosmos DB, App Configuration and Static Web Apps,
Container Apps scales to zero, and Key Vault/Storage cost fractions of a krone. `persistent/` also
provisions a `PerGB2018` Log Analytics workspace capped at `0.1 GB/day` (staying within the 5 GB/month
free grant), an Azure Portal overview dashboard (`dash-andreasvaldal`), an action group, and an optional
subscription budget (`budget-andreasvaldal`, 100 kr/month filtered to `project=andreasvaldal`, alerts at
50% actual, 100% actual, and 100% forecasted) when `TF_VAR_budget_contact_email` is set (comma-separated
for multiple addresses; never commit real addresses).

Each environment links workspace-based Application Insights (`daily_data_cap_in_gb = 0.1`) and passes
`APPLICATIONINSIGHTS_CONNECTION_STRING` to the API container. Standard availability web tests stay off
by default (`enable_availability_tests = false`) because they cost ~$0.0005 per execution. No Azure
Container Registry is provisioned yet.
