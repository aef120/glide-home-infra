# glide-home-infra

Infrastructure for the Glide Home website, written in Terraform and deployed by GitHub Actions.

Each environment (`uat`, `prod`) gets its own resource group, its own state file and the same set of resources, built from one module. Pull requests show a plan. Merging to `main` applies it to `uat`, then to `prod` after approval. GitHub signs in to Azure with OIDC, so no password or key is stored anywhere.

## Layout

| Folder | What it is | Who runs it |
| --- | --- | --- |
| `bootstrap/` | State storage, one resource group per environment, the pipeline identity and its roles | You, once, by hand |
| `modules/environment/` | Everything one environment contains | Called by `infra/` |
| `infra/` | The root configuration, plus one `.tfvars` file per environment | The pipeline |
| `.github/workflows/` | `terraform-plan.yml` (pull requests) and `terraform-apply.yml` (merges to `main`) | GitHub |

If you know Bicep, the pieces line up like this:

| Bicep | Here |
| --- | --- |
| `main.bicep` | `infra/main.tf` |
| A `.bicepparam` file per environment | `infra/environments/<name>.tfvars` |
| A shared module | `modules/environment/` |
| What-if | `terraform plan` |
| A deployment | `terraform apply` |
| Azure keeps the record of what exists | A state file per environment, in a storage account |

## What it costs

Nothing, on an Azure free account.

| Item | Price |
| --- | --- |
| Terraform CLI | Free |
| GitHub public repository, Actions, environments | Free |
| Resource groups, managed identity, federated credentials, role assignments | Free |
| Static Web Apps, Free plan (limit: 10 per subscription) | Free |
| Optional API: App Service F1 plan | Free |
| Storage account holding a few kilobytes of state | A fraction of a cent a month |

The storage account is the only item with a price. On a new Azure free account it comes out of the sign-up credit, and Azure does not charge a free account unless you choose to upgrade it to pay-as-you-go. On a pay-as-you-go subscription it is well under one cent a month. To return to exactly zero, follow "Tear it all down".

The repository must be **public**: on a free GitHub plan, environments and required reviewers only exist in public repositories. Nothing secret is in the code, but the workflow logs are public too, and a plan shows your subscription ID inside resource IDs. A subscription ID is an identifier, not a credential.

## Before you start

You need:

1. A personal GitHub account.
2. A personal Azure subscription. A new [Azure free account](https://azure.microsoft.com/free) is enough.
3. A shell with Terraform and the Azure CLI. The simplest is [Azure Cloud Shell](https://shell.azure.com): it is free, already signed in as you, and has Terraform installed. A GitHub Codespace also works, because the included dev container installs everything. Either way, nothing is installed on your own computer.

**Keep sign-ins separate.** If the computer you use is also signed in to another Azure tenant, do not reuse that login. Either work in Cloud Shell or a Codespace, or give this project its own Azure CLI profile before you sign in:

```bash
export AZURE_CONFIG_DIR="$HOME/.azure-personal"      # bash
```

```powershell
$env:AZURE_CONFIG_DIR = "$HOME\.azure-personal"      # PowerShell
```

The bootstrap stack also names the subscription and tenant explicitly, so it cannot touch any other subscription.

## Set it up

### 1. Create the repository and push this code

Create a **public** repository named `glide-home-infra` on GitHub, then push this folder to its `main` branch. The apply workflow starts on that first push and skips its jobs, because the repository variables do not exist yet. That is expected.

### 2. Look up two GitHub IDs

```bash
gh api repos/YOUR_USERNAME/glide-home-infra --jq '{owner_id: .owner.id, repo_id: .id}'
```

Or open `https://api.github.com/repos/YOUR_USERNAME/glide-home-infra` in a browser: `id` near the top is the repository ID, and `id` inside `owner` is the owner ID.

### 3. Sign in to Azure and check who you are

```bash
az login --use-device-code
az account show --query "{user:user.name, subscription:id, tenant:tenantId}" -o table
```

Read the output. It must show your personal account before you continue.

### 4. Run the bootstrap stack

```bash
cd bootstrap
cp terraform.tfvars.example terraform.tfvars    # then fill in the six values
terraform init
terraform plan
terraform apply -parallelism=1
```

`plan` should report 17 resources to add and nothing to change or destroy. Read the list before you type `yes`.

`-parallelism=1` makes Terraform create one resource at a time. It is needed here because Azure does not accept several federated credentials being written to the same identity at once.

The first run takes a few minutes, because it also switches on three Azure services for the subscription. When it finishes, it prints `github_variables`.

**Save the bootstrap state.** Terraform wrote its record of these resources to a local file. Cloud Shell and Codespaces delete local files when the session ends, so copy it into the storage account that was just created:

```bash
az storage blob upload --auth-mode login \
  --account-name "$(terraform output -json github_variables | jq -r .TFSTATE_STORAGE_ACCOUNT)" \
  --container-name tfstate --name bootstrap.tfstate --file terraform.tfstate --overwrite
```

To change the bootstrap stack later, download that file back into `bootstrap/` first (`az storage blob download` with the same options), then upload it again afterwards.

### 5. Give GitHub the four values

```bash
gh variable set AZURE_CLIENT_ID --body "<value>"
gh variable set AZURE_TENANT_ID --body "<value>"
gh variable set AZURE_SUBSCRIPTION_ID --body "<value>"
gh variable set TFSTATE_STORAGE_ACCOUNT --body "<value>"
```

Or in the browser: **Settings > Secrets and variables > Actions > Variables > New repository variable**. They are variables, not secrets, because none of them is a password.

### 6. Create the two GitHub environments

In **Settings > Environments**:

1. Create `uat`. Under **Deployment branches and tags**, restrict deployments to the `main` branch.
2. Create `prod` the same way, and also tick **Required reviewers** and add yourself.

### 7. Deploy

Open the **Actions** tab, choose **Terraform apply**, and click **Run workflow** on `main`.

- **Apply uat** runs straight away and creates the static web app.
- **Apply prod** waits. Click **Review deployments**, approve it, and it does the same for prod.

Each job links to the site it created. A new static web app shows a placeholder page until content is deployed to it.

## Make a change

This is the everyday loop.

1. Create a branch and edit something, for example the `purpose` tag in `infra/environments/uat.tfvars`.
2. Open a pull request. **Terraform plan** runs for both environments and writes each plan into the run summary. A tag change shows as `~ update in-place` for uat, and "No changes" for prod.
3. Merge. **Terraform apply** applies it to uat, then waits for your approval on prod.

## Run a plan from your own machine

Useful for trying things before you push. You were given access to the state in step 4.

```bash
cd infra
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"
terraform init -reconfigure \
  -backend-config="storage_account_name=<TFSTATE_STORAGE_ACCOUNT>" \
  -backend-config="key=uat.tfstate"
terraform plan -var-file=environments/uat.tfvars
```

Use `-reconfigure` whenever you switch between `uat.tfstate` and `prod.tfstate`.

## Exercises

1. **Add a `dev` environment.** Add `"dev"` to `environments` in `bootstrap/terraform.tfvars` and re-run the bootstrap apply. Add `infra/environments/dev.tfvars`, add `dev` to the matrix in the plan workflow, add a `dev` job to the apply workflow, and create the `dev` GitHub environment.
2. **Switch on the optional API in uat.** Add `enable_api = true` to `uat.tfvars` and read the plan: it should add an identity, an App Service plan and a web app, and touch nothing else. Azure limits how many free App Service plans a subscription can have, so try it in one environment at a time.
3. **Cause drift, then fix it.** Change a tag on the uat static web app in the Azure portal. Run a plan and find the line that shows the difference. Decide whether the code or the portal is right.
4. **Refactor the apply workflow.** The `uat` and `prod` jobs repeat the same steps. Move them into a reusable workflow that takes the environment name as an input.
5. **Pin the providers.** After your first `terraform init` in `infra/`, a file named `.terraform.lock.hcl` appears. It records the exact provider version that was downloaded. Commit it, and every later run uses that same version until you choose to upgrade with `terraform init -upgrade`.
6. **Read the state.** Run `terraform state list` and `terraform state show module.environment.azurerm_static_web_app.site` from `infra/`. Find the value that is marked sensitive.

## Troubleshooting

| What you see | What it means |
| --- | --- |
| Plan and apply jobs are skipped | The four repository variables are missing or misnamed. |
| `No matching federated identity record found for presented assertion subject '...'` | The token's subject is not one Azure trusts. Compare the subject in the error with `terraform output trusted_github_subjects` in `bootstrap/`. |
| `AuthorizationPermissionMismatch` or 403 during `terraform init` | A new role assignment can take a few minutes to take effect. Wait and run it again. |
| `Error acquiring the state lock` | Another run is using that state file. Wait for it. If a run crashed and left the lock behind, `terraform force-unlock <ID>` removes it. |
| The web app name is taken (optional API only) | Web app names are unique across Azure. Change `project` in both stacks. |

## Tear it all down

Remove each environment's resources, then the bootstrap stack:

```bash
cd infra
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"

terraform init -reconfigure -backend-config="storage_account_name=<TFSTATE_STORAGE_ACCOUNT>" -backend-config="key=uat.tfstate"
terraform destroy -var-file=environments/uat.tfvars

terraform init -reconfigure -backend-config="storage_account_name=<TFSTATE_STORAGE_ACCOUNT>" -backend-config="key=prod.tfstate"
terraform destroy -var-file=environments/prod.tfvars

cd ../bootstrap    # needs terraform.tfstate here; see step 4
terraform destroy -parallelism=1
```

Or delete the resource groups whose names start with `rg-glidehome-` in the Azure portal. Either way, nothing is left running.

## Notes on state

- State is Terraform's record of what it created. Each environment has its own file (`uat.tfstate`, `prod.tfstate`) in one storage container, so a mistake in one cannot reach the other.
- The storage account locks a state file while a run is using it, and keeps earlier versions of each file.
- State can contain secrets. The static web app's deployment token is stored in it, for example. Access is limited to you and the pipeline identity, and state files are never committed.
- The bootstrap stack creates the storage account, so it cannot start out storing its state there. It uses a local file, `bootstrap/terraform.tfstate`, which git ignores. Step 4 keeps a copy of it in the storage account. Without that file, Terraform no longer knows about the bootstrap resources, and you would remove them by deleting their resource groups in the portal.
