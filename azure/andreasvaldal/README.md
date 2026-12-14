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

CI (`.github/workflows/terraform.yml`) runs `fmt` and `validate` on PRs. `plan` on PRs and `apply`
(staging on merge, prod behind approval) come with the GitHub OIDC identity in AND-6.

## Cost

About 0 kr/month at portfolio traffic: free tiers for Cosmos DB, App Configuration and Static Web Apps,
Container Apps scales to zero, and Key Vault/Storage cost fractions of a krone. Deliberately **no**
Log Analytics workspace and no Azure Container Registry, because those cost money.
