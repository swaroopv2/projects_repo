############################################
# Built-in Control Tower controls only (no custom SCPs / Config rules).
# Preventive = SCPs managed by Control Tower. Detective = AWS Config rules
# managed by Control Tower in every governed Region of every account.
# Mandatory controls come with the baseline and are not listed here.
#
# Every account AFT vends into one of these OUs inherits all of them.
############################################
locals {
  legacy_control_arn = "arn:${data.aws_partition.current.partition}:controltower:${var.home_region}::control"

  # Applied to every governed OU.
  common_controls = [
    # --- Preventive (SCP) ---
    "AWS-GR_RESTRICT_ROOT_USER_ACCESS_KEYS", # no root access keys
    "AWS-GR_RESTRICT_ROOT_USER",             # deny actions as root user
    # --- Detective (AWS Config) ---
    "AWS-GR_ROOT_ACCOUNT_MFA_ENABLED",
    "AWS-GR_IAM_USER_MFA_ENABLED",
    "AWS-GR_MFA_ENABLED_FOR_IAM_CONSOLE_ACCESS",
    "AWS-GR_ENCRYPTED_VOLUMES",
    "AWS-GR_EBS_OPTIMIZED_INSTANCE",
    "AWS-GR_EC2_VOLUME_INUSE_CHECK",
    "AWS-GR_RESTRICTED_SSH",
    "AWS-GR_RESTRICTED_COMMON_PORTS",
    "AWS-GR_RDS_INSTANCE_PUBLIC_ACCESS_CHECK",
    "AWS-GR_RDS_SNAPSHOTS_PUBLIC_PROHIBITED",
    "AWS-GR_RDS_STORAGE_ENCRYPTED",
    "AWS-GR_S3_BUCKET_PUBLIC_READ_PROHIBITED",
    "AWS-GR_S3_BUCKET_PUBLIC_WRITE_PROHIBITED",
  ]

  ou_controls = merge([
    for ou, cfg in var.governed_ous : {
      for c in distinct(concat(local.common_controls, cfg.elective_controls)) :
      "${ou}/${c}" => { ou = ou, control = c }
    }
  ]...)
}

resource "aws_controltower_control" "ou" {
  for_each = local.ou_controls

  control_identifier = "${local.legacy_control_arn}/${each.value.control}"
  target_identifier  = aws_organizations_organizational_unit.governed[each.value.ou].arn

  depends_on = [aws_controltower_baseline.ou]
}

############################################
# Region deny per OU (CT.MULTISERVICE.PV.1, configurable).
# Its control ARN is an opaque Control Catalog id, so look it up once with
# scripts/lookup-ids.sh and set var.region_deny_control_arn.
############################################
variable "region_deny_control_arn" {
  description = "Control Catalog ARN of CT.MULTISERVICE.PV.1. Empty = Region deny not enabled yet."
  type        = string
  default     = ""
}

variable "region_deny_exempted_principal_arns" {
  description = "Principals allowed to operate outside allowed_regions (break-glass, AFT)."
  type        = list(string)
  default = [
    "arn:aws:iam::*:role/AWSAFTExecution",
    "arn:aws:iam::*:role/AWSAFTService",
  ]
}

resource "aws_controltower_control" "region_deny" {
  for_each = var.region_deny_control_arn == "" ? {} : {
    for ou, cfg in var.governed_ous : ou => cfg if cfg.region_deny
  }

  control_identifier = var.region_deny_control_arn
  target_identifier  = aws_organizations_organizational_unit.governed[each.key].arn

  parameters {
    key   = "AllowedRegions"
    value = jsonencode(var.allowed_regions)
  }

  parameters {
    key   = "ExemptedPrincipalArns"
    value = jsonencode(var.region_deny_exempted_principal_arns)
  }

  depends_on = [aws_controltower_baseline.ou]
}
