############################################
# AFT global customizations: runs in EVERY account AFT vends, in us-west-2.
#
# Governance (SCPs + AWS Config rules) is deliberately NOT here: it comes from
# Control Tower built-in controls enabled on each OU (01-landing-zone/
# controls.tf), so every account in the OU gets it, vended by AFT or not.
#
# Keep this file for account-level settings that are not controls. They are
# off until you decide to turn them on (set local.enable_account_hardening).
############################################
locals {
  enable_account_hardening = false
}

data "aws_caller_identity" "current" {}

resource "aws_s3_account_public_access_block" "this" {
  count = local.enable_account_hardening ? 1 : 0

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_ebs_encryption_by_default" "this" {
  count   = local.enable_account_hardening ? 1 : 0
  enabled = true
}

resource "aws_ec2_instance_metadata_defaults" "this" {
  count = local.enable_account_hardening ? 1 : 0

  http_tokens                 = "required"
  http_put_response_hop_limit = 2
}

output "account_id" {
  value = data.aws_caller_identity.current.account_id
}
