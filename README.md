# clickstream-azure-infra

[![validate](https://github.com/haaaaaaash/clickstream-azure-infra/actions/workflows/validate.yml/badge.svg)](https://github.com/haaaaaaash/clickstream-azure-infra/actions/workflows/validate.yml)

![Clickstream Azure Infrastructure](docs/images/00_banner.png)

A secure, governed Azure foundation for the
[clickstream-databricks-lakehouse](https://github.com/haaaaaaash/clickstream-databricks-lakehouse),
written in **Bicep** and deployable with one command.

**Why I built it:** I wanted to apply core Azure administration (identity, governance, storage, networking,
monitoring) to a real data engineering scenario, written as code instead of clicked together in the portal.

> Before any data arrives, set up a secure, governed Azure foundation for the clickstream lakehouse.

## What it builds

- **Data lake:** ADLS Gen2 with `bronze`, `silver`, `gold` containers and a lifecycle rule (Hot → Cool → Archive)
- **Keyless access:** Databricks Access Connector (managed identity) with *Storage Blob Data Contributor*
- **Rules:** Azure Policy requires `env` and `project=clickstream` tags; a delete lock protects the resource group
- **Network:** VNet with 2 subnets + NSG; storage firewall denies by default
- **Monitoring:** blob access logs in Log Analytics and a 5 EUR budget (email at 50% actual, 80% forecast)

## Architecture

![Architecture overview](docs/images/00_architecture_overview.png)

Source: [`docs/diagrams/architecture_azure.drawio`](docs/diagrams/architecture_azure.drawio) (draw.io).

**Why this repo exists:** the [clickstream-databricks-lakehouse](https://github.com/haaaaaaash/clickstream-databricks-lakehouse)
processes the data (bronze → silver → gold). This repo builds the secure Azure foundation
underneath it, before any data arrives: storage, keyless access, governance, network and monitoring.

## The idea in one picture

Imagine you're invited to a party:

| # | Party | Azure part | In this repo |
|---|---|---|---|
| 1 | The party planner who organizes everything | Infrastructure as code | `main.bicep` + modules |
| 2 | Guest list + house rules (dress code, don't move the piano) | Identity & governance | Access Connector, RBAC, tag policy, lock |
| 3 | Separate rooms; coat check now, basement later | Storage | ADLS Gen2, bronze/silver/gold, lifecycle |
| 4 | Dance floor | Compute | Databricks (other repo) |
| 5 | Which doors are open, who uses the staff entrance | Networking | VNet/NSG, storage firewall |
| 6 | Doorman's log, room temperature, food budget | Monitoring | Diagnostic logs, storage metrics, budget alert |

## Setup

Tested on WSL Ubuntu with an Azure subscription, in VS Code with the
[Bicep extension](https://marketplace.visualstudio.com/items?itemName=ms-azuretools.vscode-bicep)
(syntax highlighting, IntelliSense and live linting while editing). All steps are scripts, run from the repo root:

```bash
bash setup_repo.sh                             # folders, .gitignore, .env from .env.example
bash scripts/01_setup_env.sh                   # Azure CLI, Bicep, shellcheck
bash scripts/02_setup_azure_connection.sh      # login, subscription, resource providers
bash scripts/03_validate.sh                    # build, lint, shellcheck (what-if after first deploy)
bash scripts/04_deploy.sh                      # ~5 min
bash scripts/05_check_deployment.sh            # verify tags, lock, firewall, RBAC, budget
bash scripts/99_destroy.sh                     # always run after testing
```

Settings (subscription, region, budget email) live in `.env`, which is never committed.
A test run costs well under 1 EUR.

**CI:** every push and pull request runs `.github/workflows/validate.yml`: Bicep build, parameter
build, lint and shellcheck. It checks the code only, with no Azure login or secrets, so it stays
green even when no infrastructure is running.

## Repo structure

| # | File | What it does |
|---|---|---|
| 1 | `main.bicep` | Wires the modules together and outputs the `abfss://` URLs |
| 2 | `modules/identity.bicep` | Access Connector with a system-assigned managed identity |
| 3 | `modules/network.bicep` | VNet, 2 subnets, NSG (HTTPS inside the VNet only) |
| 4 | `modules/storage.bicep` | ADLS Gen2, containers, firewall, lifecycle rule |
| 5 | `modules/rbac.bicep` | Role assignment for the Access Connector |
| 6 | `modules/monitoring.bicep` | Log Analytics, blob diagnostic logs, budget |
| 7 | `modules/governance.bicep` | Tag policies and the delete lock |
| 8 | `params/dev.bicepparam` | Parameters; email and IP come from env variables, never Git |
| 9 | `setup_repo.sh` | Creates the folder skeleton and `.gitignore` rules |
| 10 | `scripts/01_setup_env.sh` | Installs Azure CLI, Bicep and shellcheck |
| 11 | `scripts/02_setup_azure_connection.sh` | Logs in, selects the subscription, registers providers (with progress) |
| 12 | `scripts/03_validate.sh` | Build, lint, shellcheck and what-if |
| 13 | `scripts/04_deploy.sh` | Creates the resource group and deploys everything |
| 14 | `scripts/05_check_deployment.sh` | Read-only check of every part of the deployment |
| 15 | `scripts/99_destroy.sh` | Removes the lock and deletes everything |
| 16 | `docs/diagrams/architecture_azure.drawio` | Architecture diagram source (draw.io) |

## Screenshots

### Setup and validation

| Azure connection | Validate |
|---|---|
| ![](docs/images/01_01_setup_azure_connection.png) | ![](docs/images/01_02_validate.png) |

### Deployment

| Deploy outputs | Deployment check | What-if: only Azure defaults differ |
|---|---|---|
| ![](docs/images/02_01_deploy_outputs.png) | ![](docs/images/02_02_check_deployment.png) | ![](docs/images/02_03_whatif.png) |

### Azure portal

| Resource group | Policy compliance | Storage firewall |
|---|---|---|
| ![](docs/images/03_01_resource_group.png) | ![](docs/images/03_02_policy_compliance.png) | ![](docs/images/03_03_storage_firewall.png) |

| RBAC | Budget | Delete lock |
|---|---|---|
| ![](docs/images/03_04_rbac.png) | ![](docs/images/03_05_budget.png) | ![](docs/images/03_06_lock.png) |

### Clean-up

| Destroy: nothing left |
|---|
| ![](docs/images/04_01_destroy.png) |

## How Databricks uses it

In a Unity Catalog workspace, create a storage credential from the Access Connector
(Catalog → External data → Credentials → *Azure Managed Identity*, paste `accessConnectorId`
from the deploy output), then:

```sql
CREATE EXTERNAL LOCATION IF NOT EXISTS clickstream_bronze
  URL 'abfss://bronze@<storage-account>.dfs.core.windows.net/'
  WITH (STORAGE CREDENTIAL clickstream_cred);

CREATE CATALOG IF NOT EXISTS clickstream
  MANAGED LOCATION 'abfss://gold@<storage-account>.dfs.core.windows.net/';
```

No account keys or SAS tokens anywhere: the workspace authenticates as the managed identity,
and the storage firewall only lets that specific connector in.

## Design decisions

| # | Decision | Choice | Why | Alternative (and why not) |
|---|---|---|---|---|
| 1 | IaC tool | Bicep | Native to Azure, no state file to manage, compiles straight to ARM templates | Terraform: planned for the next repo, together with the Databricks workspace |
| 2 | Deployment scope | One resource group | Everything (incl. policies and budget) disappears with one delete, so tests cost cents | Subscription scope: harder to clean up, risky on a personal subscription |
| 3 | Storage authentication | Managed identity + RBAC, shared keys **off** | No keys or SAS tokens that can leak; access is visible in IAM | Account keys: convenient, but one leaked key gives full access |
| 4 | Databricks access | Access Connector + resource instance rule | Only this specific connector passes the firewall, not "all Databricks" | Trusted services only: too broad. Service principal + secret: a secret to rotate |
| 5 | RBAC role | Storage Blob Data Contributor | Read/write data only, no control over the account (least privilege) | Contributor / Owner: can change firewall or delete the account |
| 6 | Redundancy | LRS | Cheapest, and supports the Archive tier | ZRS: survives a zone outage, but costs more and has no Archive tier |
| 7 | Lake layout | One account, 3 containers (bronze/silver/gold) | Simple, one firewall and one RBAC assignment; matches Unity Catalog external locations | One account per layer: stronger isolation, more cost and setup |
| 8 | Data lifecycle | Bronze: Hot → Cool (30d) → Archive (90d) | Raw data is rarely re-read after processing, so it gets cheaper over time | No rule: everything stays Hot and costs more |
| 9 | Network | Firewall deny-by-default + service endpoint | Blocks the public internet at no extra cost | Private endpoint: private IP, but extra cost and private DNS setup |
| 10 | Spare subnet | `snet-compute` reserved | Ready for Databricks VNet injection later | Add later: would need re-planning the address space |
| 11 | Governance | Built-in tag policies (deny) + CanNotDelete lock | Untagged resources can't be created; nothing is deleted by accident | Audit-only policy: reports problems but doesn't prevent them |
| 12 | Monitoring | Blob read/write/delete logs + 5 EUR budget | Shows who touched which data, and warns before costs grow | Full metrics on everything: more cost, little value for a dev setup |
| 13 | Secrets & config | `.env` (git-ignored) + `readEnvironmentVariable()` | No subscription ID or email in Git | Hard-coded params: leaks personal data to a public repo |
| 14 | Automation | One script per step, run with `bash` | Repeatable, reviewable, same steps every time | Manual portal clicks: not reproducible, nothing to show in Git |
| 15 | CI | Build + lint + shellcheck only | Stays green without any running infrastructure or Azure secrets | What-if in CI: needs OIDC login and a live resource group |
| 16 | Region | `germanywestcentral`, set in `.env` | Close to home, and the region is a setting, not code | Hard-coded region: one capacity problem means editing every file |

## What I learned

- **No keys means more steps:** without account keys, you must sign in with your Azure account to see
  the files in storage. A bit less convenient, but no key can leak.
- **The lock must go first:** the lock stops anyone from deleting by mistake, so the destroy script
  removes it before deleting everything.
- **Policies need time:** they start working after a few minutes, and the compliance check can take
  up to 30 minutes. That's why the screenshots come last.
- **Some things must exist first:** the storage firewall can only let the Access Connector in after
  it exists. Bicep works out this order by itself.
- **A region can be full:** West Europe didn't accept new resources. Because the region is one line
  in `.env`, the fix was easy, but I had to delete the old resource group, since it can't move.
- **What-if shows false changes:** after deploying, what-if lists settings Azure added by itself as
  "changes." The skill is telling real changes from these.

## Next steps

- **Fully private network:** give the storage a private address (private endpoint) and put Databricks
  inside my own network, using the spare `snet-compute` subnet.
- **Terraform version:** build the same setup with Terraform, this time including the Databricks
  workspace and cluster.
- **Safer CI checks:** let GitHub run what-if on every pull request, signing in to Azure without any
  stored password (GitHub OIDC).
