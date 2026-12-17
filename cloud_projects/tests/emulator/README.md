# Emulator tests

`./run.sh` tests this project against [Moto](https://github.com/getmoto/moto), a
free local AWS emulator. Nothing touches a real AWS account.

```
cd tests/emulator && ./run.sh
```

| Checked here | Not checkable on any emulator |
|---|---|
| Full plan of `01-landing-zone` (all 85 resources) | Control Tower landing zone creation |
| Apply + zero-drift re-plan: Organization, OUs, shared accounts, Control Tower IAM roles, KMS key | OU registration (`aws_controltower_baseline`) |
| `existing` org mode: import, OU rename, account moves | Built-in controls (`aws_controltower_control`), incl. Region deny |
| Full plan of `02-aft` (about 365 resources) | AFT pipelines actually vending an account |

Why Moto and not LocalStack: LocalStack now requires an account/auth token for
its single image, and neither emulator implements Control Tower. Control Tower
resources are therefore only *planned* here. Test them in a real, disposable
AWS Organization.
