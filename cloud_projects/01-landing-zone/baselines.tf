############################################
# Register OUs with Control Tower (AWSControlTowerBaseline)
# Applies the mandatory controls + Config/CloudWatch/roles baseline to every
# account in the OU, including every account AFT vends into it later.
# The Security OU is managed by the landing zone itself and is not baselined.
############################################
locals {
  ct_baseline_arn = "arn:${data.aws_partition.current.partition}:controltower:${var.home_region}::baseline/17BSJV3IGJ2QSGA2"
}

resource "aws_controltower_baseline" "ou" {
  for_each = aws_organizations_organizational_unit.governed

  baseline_identifier = local.ct_baseline_arn
  baseline_version    = var.ct_baseline_version
  target_identifier   = each.value.arn

  dynamic "parameters" {
    for_each = var.identity_center_enabled_baseline_arn == "" ? [] : [1]
    content {
      key   = "IdentityCenterEnabledBaselineArn"
      value = var.identity_center_enabled_baseline_arn
    }
  }

  timeouts {
    create = "60m"
    update = "60m"
    delete = "60m"
  }

  depends_on = [aws_controltower_landing_zone.this]

  lifecycle {
    precondition {
      condition     = !var.enable_identity_center || var.identity_center_enabled_baseline_arn != ""
      error_message = "Identity Center is enabled: set identity_center_enabled_baseline_arn (run scripts/lookup-ids.sh after phase 1) before registering OUs."
    }
  }
}
