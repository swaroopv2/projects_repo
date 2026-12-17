# AWS landing zone: Control Tower + Account Factory for Terraform

> **Disclaimer: example code for learning only.**
> This repository shows how AWS Control Tower, built-in controls and Account
> Factory for Terraform (AFT) fit together. It is **not production-ready and is
> not supported**. It is provided "AS IS", without warranties of any kind (see
> `LICENSE`, Apache License 2.0).
>
> * Review every file and adapt it to your own requirements before use.
> * Test it in a dedicated, non-production AWS Organization first. It changes
>   organization-wide settings that are hard to undo (Control Tower landing
>   zone, OU registration, SCP-based controls, new AWS accounts that cannot be
>   deleted instantly).
> * It creates **billable AWS resources** (for example AWS Config recording in
>   every account, KMS keys, S3 log storage, and AFT's CodePipeline, CodeBuild,
>   Lambda, DynamoDB and optional VPC with NAT gateways). You are responsible for
>   all costs.
> * Not affiliated with or endorsed by Amazon Web Services.

First version, not applied to real AWS. Validated with `terraform validate`
(Terraform 1.17.3, AWS provider 6.75.0, AFT 1.24.0) and tested offline against
the Moto AWS emulator (`tests/emulator/run.sh`). Control Tower itself cannot be
emulated, so landing zone, baseline and control resources are planned there but
only a real AWS Organization can prove they apply.

## What this builds

```
Root (management account)
├── Security        log-archive, audit         (Control Tower shared accounts)
├── Infrastructure  aft-management             (registered, controls applied)
├── Prod            vended by AFT              (registered, controls applied)
├── NonProd         vended by AFT              (registered, controls applied)
└── Sandbox         vended by AFT              (registered, controls applied)
```

* **Landing zone 4.0** in **us-west-2** (home Region and the only governed Region).
* **Governance = Control Tower built-in controls only.** No hand-written SCPs or
  Config rules. Preventive controls are SCPs that Control Tower owns; detective
  controls are AWS Config rules that Control Tower deploys to every account.
  Both are enabled per OU, so every account AFT vends into an OU inherits them.
* **Account vending = AFT**, driven by commits to a GitHub repo.

| Folder | Runs where | Purpose |
|---|---|---|
| `01-landing-zone/` | Your laptop/CI, management-account creds | Organization, OUs, shared accounts, Control Tower, OU baselines, controls |
| `02-aft/` | Same | Deploys AFT into the AFT management account |
| `aft-repos/*` | Pushed to 4 GitHub repos; AFT pipelines run them | Account requests and customizations |
| `scripts/lookup-ids.sh` | Management-account creds | Prints two ARNs phase 2 needs |

## Controls enabled on every governed OU (`01-landing-zone/controls.tf`)

Mandatory controls (e.g. protect Control Tower's CloudTrail, Config, log
buckets and IAM roles) come with the baseline automatically.

| Type | Control |
|---|---|
| Preventive | Disallow root access keys; disallow actions as root user; Region deny (CT.MULTISERVICE.PV.1, us-west-2 only) |
| Detective | Root MFA; IAM user MFA; console MFA; encrypted EBS; EBS-optimized; unattached EBS; restricted SSH; restricted common ports; RDS public access; RDS public snapshots; RDS encryption; S3 public read; S3 public write |

Add more per OU with `governed_ous.<OU>.elective_controls` in tfvars.

## Deploy order

1. **Phase 1, landing zone.** In `01-landing-zone`, copy `terraform.tfvars.example`
   to `terraform.tfvars`, then:
   `terraform init && terraform apply -target=aws_controltower_landing_zone.this`
   (creates the org, OUs, log-archive and audit accounts, IAM roles, KMS key, and
   the landing zone. Expect 60 to 90 minutes.)
2. Run `scripts/lookup-ids.sh` and put both ARNs into `terraform.tfvars`.
3. **Phase 2, OUs and controls.** `terraform apply -parallelism=5`
   (registers OUs, creates the AFT management account in Infrastructure,
   enables controls. Low parallelism avoids Control Tower ConflictExceptions.)
4. Create 4 empty private GitHub repos: `aft-account-request`,
   `aft-global-customizations`, `aft-account-customizations`,
   `aft-account-provisioning-customizations`. Push the matching `aft-repos/*`
   folder to each `main` branch.
5. **AFT.** In `02-aft`, fill tfvars from `terraform output` of step 3, then
   `export AWS_REGION=us-west-2 && terraform init && terraform apply`.
   (AFT 1.24.0 builds a provider for `tf_backend_secondary_region`; when that is
   empty it falls back to `AWS_REGION` and fails with "invalid AWS Region" if
   no Region is set in your environment or profile.) Afterwards, in the AFT management account
   console, approve the pending GitHub connection (Developer Tools > Connections).
6. **Vend accounts.** Edit `aft-account-request/terraform/account-requests.tf`
   and push. Each module block becomes an account in its OU.

## New vs existing organization (`organization_mode`)

| | `new` (default) | `existing` |
|---|---|---|
| Organization | Created | Read with a data source, never managed or deleted |
| Security OU / governed OUs | Created | Imported if you give `existing_security_ou_id` / `existing_ou_ids`, otherwise created |
| Log archive, audit, AFT accounts | Created from the email variables | Imported if you give `existing_*_account_id`, otherwise created; imported accounts are moved into the right OU |

Imports use Terraform `import` blocks, so `terraform plan` shows exactly what will be
imported before anything changes. Every OU and account has `prevent_destroy`.

Before using `existing` mode, check these (Control Tower setup fails otherwise):
* Control Tower is not already set up in this org. If it is, this code would
  try to create a second landing zone; stop and adapt instead.
* Accounts you reuse as log archive or audit have no AWS Config recorder or
  delivery channel and no CloudTrail trail of their own.
* An existing AFT management account has an `AWSControlTowerExecution` role
  that the management account can assume.
* Every account already sitting in an OU you register gets enrolled, and all the
  controls below start applying to it, including Region deny (us-west-2 only).
  Check for workloads in other Regions first.

## Assumptions to confirm

* Flat OUs: Security, Infrastructure, Prod, NonProd, Sandbox.
* Identity Center managed by Control Tower (`enable_identity_center = true`).
* AWS Backup integration off (needs two more dedicated accounts).
* AFT vends accounts through Service Catalog (Control Tower Account Factory).
  `02-aft` rejects any other method.
* `github_org` is a placeholder until the private repo link is confirmed.
* AFT state bucket is not replicated (`tf_backend_secondary_region = ""`), to
  keep everything in us-west-2.
* Account emails in tfvars and account requests are placeholders.

## Known gaps from "built-in controls only"

* Nothing stops a member account from leaving the organization, closing itself,
  or turning off GuardDuty/Security Hub/Access Analyzer. Control Tower has no
  built-in control for those; they need custom SCPs later.
* Account-level settings (S3 Block Public Access, EBS default encryption,
  IMDSv2 default) are written in `aft-global-customizations` but switched off.

## us-west-2 caveat

Moving the home Region does not remove the dependency on us-east-1. IAM,
Organizations, the billing console, Route 53 and CloudFront have control planes
in us-east-1, and the Region deny control exempts them for that reason.

## License

Apache License 2.0. See `LICENSE` and `NOTICE`. Files copied from the AWS AFT
project keep their original Apache 2.0 license (`aft-repos/LICENSE-AFT`).
