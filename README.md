# glide-home-infra

Terraform for the [Glide Home](https://glidehome.app) website on Azure. Two environments, `uat` and `prod`, are built from the same module and deployed by GitHub Actions.

Each environment is one Azure Static Web App on the Free plan, in its own resource group. The `glide-home` repo deploys the site to them: `uat` shows the latest pull request that touches the site, and `prod` is a standby copy of `main`. The live site is on Netlify.

## Layout

| Path | What it holds |
|---|---|
| `bootstrap/` | The storage account for state, the resource groups, and the identities GitHub deploys with: one for this repo, one for `glide-home`. Applied by hand. |
| `modules/environment/` | What one environment contains: the Static Web App and an optional API host (`enable_api`, off by default). |
| `infra/` | Calls the module, with one `.tfvars` file per environment. Applied by the pipeline. |

## How it deploys

- A pull request runs `terraform plan` for both environments and shows the result in the run summary.
- Merging to `main` applies `uat`, then `prod` once it is approved.
- GitHub signs in to Azure with OIDC, so no credentials are stored.

## State

Each environment has its own state file in the `tfstate` container of the storage account. The bootstrap stack uses local state, with a copy kept there as `bootstrap.tfstate`: download it before changing that stack, and upload it again afterwards.
