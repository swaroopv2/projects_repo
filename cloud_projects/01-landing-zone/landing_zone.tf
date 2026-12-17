############################################
# Control Tower landing zone (version 4.0 manifest format)
# https://docs.aws.amazon.com/controltower/latest/userguide/lz-api-launch.html
# 4.0 removed organizationStructure: OUs are created above and registered
# with aws_controltower_baseline instead.
############################################
locals {
  kms_key_arn = var.create_kms_key ? aws_kms_key.ct[0].arn : null

  retention = {
    loggingBucket       = { retentionDays = var.log_retention_days }
    accessLoggingBucket = { retentionDays = var.access_logging_retention_days }
  }

  landing_zone_manifest = {
    governedRegions = var.governed_regions

    centralizedLogging = {
      enabled        = true
      accountId      = aws_organizations_account.log_archive.id
      configurations = merge(local.retention, local.kms_key_arn == null ? {} : { kmsKeyArn = local.kms_key_arn })
    }

    # Config hub. Required for detective controls and for AWSControlTowerBaseline.
    config = {
      enabled        = true
      accountId      = aws_organizations_account.audit.id
      configurations = merge(local.retention, local.kms_key_arn == null ? {} : { kmsKeyArn = local.kms_key_arn })
    }

    securityRoles = {
      enabled   = true
      accountId = aws_organizations_account.audit.id
    }

    accessManagement = {
      enabled = var.enable_identity_center
    }

    # AWS Backup integration needs two more dedicated accounts; off for v1.
    backup = {
      enabled = false
    }
  }
}

resource "aws_controltower_landing_zone" "this" {
  manifest_json = jsonencode(local.landing_zone_manifest)
  version       = var.landing_zone_version

  # Auto-enrollment: accounts moved into a registered OU are enrolled.
  remediation_types = var.enable_auto_enrollment ? ["INHERITANCE_DRIFT"] : null

  timeouts {
    create = "120m"
    update = "120m"
    delete = "120m"
  }

  depends_on = [
    aws_iam_role_policy_attachment.ct_admin,
    aws_iam_role_policy.ct_admin,
    aws_iam_role_policy_attachment.ct_cloudtrail,
    aws_iam_role_policy.ct_stackset,
    aws_iam_role_policy_attachment.ct_config_aggregator,
  ]

  lifecycle {
    prevent_destroy = true
  }
}
