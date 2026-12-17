#!/usr/bin/env bash
# Run with management-account credentials AFTER phase 1 (landing zone created).
# Prints the two values phase 2 needs in 01-landing-zone/terraform.tfvars.
set -euo pipefail
REGION="${REGION:-us-west-2}"

echo "# IdentityCenterBaseline enabled-baseline ARN (identity_center_enabled_baseline_arn):"
aws controltower list-enabled-baselines --region "$REGION" \
  --filter "baselineIdentifiers=arn:aws:controltower:${REGION}::baseline/LN25R72TTG6IGPTQ" \
  --query 'enabledBaselines[0].arn' --output text

echo "# Control Catalog ARN of CT.MULTISERVICE.PV.1 (region_deny_control_arn):"
aws controlcatalog list-controls --region "$REGION" --output json \
  | jq -r '.Controls[] | select((.Aliases // []) | index("CT.MULTISERVICE.PV.1")) | .Arn'
