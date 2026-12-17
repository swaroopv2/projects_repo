#!/usr/bin/env bash
# Offline test of this project against the Moto AWS emulator.
# No real AWS account is touched: every call goes to http://localhost:5000.
#
# Needs: terraform >= 1.9, python3, internet access to the Terraform registry,
# PyPI and github.com (for the AFT module).
#
# What it proves:
#   1. Full plan of 01-landing-zone (all 85 resources) in "new" org mode.
#   2. Apply + zero-drift re-plan of everything Moto emulates: Organization,
#      OUs, shared accounts, Control Tower IAM roles, KMS key.
#   3. "existing" org mode: imports a pre-built org/OUs/accounts, renames an
#      OU, moves accounts into the Security OU, zero drift afterwards.
#   4. Full plan of 02-aft (the AFT module, ~365 resources).
# What it cannot prove: anything Control Tower does (landing zone, baselines,
# controls). Moto and LocalStack do not emulate Control Tower, so those
# resources are planned but never applied here.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
WORK="$(mktemp -d)"
PORT=5000
EP="http://localhost:${PORT}"
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test AWS_REGION=us-west-2
TF="${TF:-terraform}"

cleanup() { [[ -n "${MOTO_PID:-}" ]] && kill "$MOTO_PID" 2>/dev/null || true; }
trap cleanup EXIT

echo "### Installing Moto into $WORK/venv"
python3 -m venv "$WORK/venv"
"$WORK/venv/bin/pip" -q install 'moto[server]>=5.1'
PY="$WORK/venv/bin/python"

echo "### Starting Moto on $EP"
MOTO_IAM_LOAD_MANAGED_POLICIES=true "$WORK/venv/bin/moto_server" -p "$PORT" >"$WORK/moto.log" 2>&1 &
MOTO_PID=$!
for _ in $(seq 1 30); do curl -sf "$EP/moto-api/" >/dev/null && break; sleep 1; done

# Resources Moto can emulate (everything except aws_controltower_*).
TARGETS=(
  -target=aws_organizations_organization.this
  -target=aws_organizations_organizational_unit.security
  -target=aws_organizations_organizational_unit.governed
  -target=aws_organizations_account.log_archive
  -target=aws_organizations_account.audit
  -target=aws_iam_role_policy.ct_admin
  -target=aws_iam_role_policy_attachment.ct_admin
  -target=aws_iam_role_policy_attachment.ct_cloudtrail
  -target=aws_iam_role_policy.ct_stackset
  -target=aws_iam_role_policy_attachment.ct_config_aggregator
  -target=aws_kms_alias.ct
)
FAKE_IDC_ARN='arn:aws:controltower:us-west-2:123456789012:enabledbaseline/XEXAMPLE'

lz_copy() { # $1 = dir name
  rm -rf "$WORK/$1"; cp -r "$ROOT/01-landing-zone" "$WORK/$1"
  rm -rf "$WORK/$1/.terraform" "$WORK/$1"/terraform.tfstate* "$WORK/$1/terraform.tfvars"
  cp "$HERE/moto_provider.tf.tmpl" "$WORK/$1/provider_override.tf"
  (cd "$WORK/$1" && "$TF" init -input=false -no-color >/dev/null)
}

echo; echo "### 1-2. new organization mode"
lz_copy lz-new
cat >"$WORK/new.tfvars" <<VARS
organization_mode                    = "new"
log_archive_account_email            = "log-archive@example.com"
audit_account_email                  = "audit@example.com"
aft_management_account_email         = "aft-mgmt@example.com"
identity_center_enabled_baseline_arn = "$FAKE_IDC_ARN"
VARS
cd "$WORK/lz-new"
"$TF" plan -no-color -input=false -var-file="$WORK/new.tfvars" | grep -E '^Plan:'
"$TF" apply -auto-approve -no-color -input=false -var-file="$WORK/new.tfvars" "${TARGETS[@]}" | grep -E '^Apply complete'
"$TF" plan -no-color -input=false -detailed-exitcode -var-file="$WORK/new.tfvars" "${TARGETS[@]}" >/dev/null \
  && echo "PASS: no drift after apply"

echo; echo "### 3. existing organization mode"
curl -sf -X POST "$EP/moto-api/reset" >/dev/null
IDS_JSON="$("$PY" -I - "$EP" <<'PYEOF'
import boto3, json, sys
o = boto3.client("organizations", endpoint_url=sys.argv[1], region_name="us-west-2")
o.create_organization(FeatureSet="ALL")
root = o.list_roots()["Roots"][0]["Id"]
sec = o.create_organizational_unit(ParentId=root, Name="Security")["OrganizationalUnit"]["Id"]
prod = o.create_organizational_unit(ParentId=root, Name="Production")["OrganizationalUnit"]["Id"]
def acct(name, email):
    req = o.create_account(AccountName=name, Email=email)["CreateAccountStatus"]["Id"]
    return o.describe_create_account_status(CreateAccountRequestId=req)["CreateAccountStatus"]["AccountId"]
print(json.dumps({"sec": sec, "prod": prod,
                  "la": acct("Log archive", "old-log@example.com"),
                  "au": acct("Audit", "old-audit@example.com")}))
PYEOF
)"
"$PY" -I - "$IDS_JSON" "$WORK/existing.tfvars" "$FAKE_IDC_ARN" <<'PYEOF'
import json, sys
i = json.loads(sys.argv[1])
open(sys.argv[2], "w").write(f'''organization_mode                    = "existing"
existing_security_ou_id              = "{i['sec']}"
existing_ou_ids                      = {{ Prod = "{i['prod']}" }}
existing_log_archive_account_id      = "{i['la']}"
existing_audit_account_id            = "{i['au']}"
aft_management_account_email         = "aft-mgmt@example.com"
identity_center_enabled_baseline_arn = "{sys.argv[3]}"
''')
PYEOF
lz_copy lz-existing
cd "$WORK/lz-existing"
"$TF" plan -no-color -input=false -var-file="$WORK/existing.tfvars" | grep -E '^Plan:'
"$TF" apply -auto-approve -no-color -input=false -var-file="$WORK/existing.tfvars" "${TARGETS[@]}" | grep -E '^Apply complete'
"$TF" plan -no-color -input=false -detailed-exitcode -var-file="$WORK/existing.tfvars" "${TARGETS[@]}" >/dev/null \
  && echo "PASS: no drift after import"
"$PY" -I - "$EP" <<'PYEOF'
import boto3, sys
o = boto3.client("organizations", endpoint_url=sys.argv[1], region_name="us-west-2")
root = o.list_roots()["Roots"][0]["Id"]
names = {u["Id"]: u["Name"] for u in o.list_organizational_units_for_parent(ParentId=root)["OrganizationalUnits"]}
for a in o.list_accounts()["Accounts"]:
    p = o.list_parents(ChildId=a["Id"])["Parents"][0]["Id"]
    print(f"  {a['Name']:<14} -> {names.get(p, p)}")
PYEOF

echo; echo "### 4. AFT module plan"
rm -rf "$WORK/aft"; cp -r "$ROOT/02-aft" "$WORK/aft"; rm -rf "$WORK/aft/.terraform"
cd "$WORK/aft"
cat > t.tfvars <<VARS
ct_management_account_id  = "123456789012"
log_archive_account_id    = "222222222222"
audit_account_id          = "333333333333"
aft_management_account_id = "444444444444"
github_org                = "example-org"
VARS
"$TF" init -backend=false -input=false -no-color >/dev/null
# The AFT module defines its own providers, so route them with the global
# endpoint override instead of an override file.
AWS_ENDPOINT_URL="$EP" "$TF" plan -no-color -input=false -var-file=t.tfvars | grep -E '^Plan:'

echo; echo "All emulator checks finished. Logs and copies are in $WORK"
