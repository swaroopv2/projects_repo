############################################
# AWS Organization: created (organization_mode = "new") or read ("existing")
############################################
locals {
  is_new_org = var.organization_mode == "new"

  # Import targets: only populated in existing mode.
  import_security_ou = !local.is_new_org && var.existing_security_ou_id != "" ? toset([var.existing_security_ou_id]) : toset([])
  import_ous         = local.is_new_org ? {} : { for k, id in var.existing_ou_ids : k => id if contains(keys(var.governed_ous), k) }
  import_log_archive = !local.is_new_org && var.existing_log_archive_account_id != "" ? toset([var.existing_log_archive_account_id]) : toset([])
  import_audit       = !local.is_new_org && var.existing_audit_account_id != "" ? toset([var.existing_audit_account_id]) : toset([])
  import_aft_mgmt    = !local.is_new_org && var.existing_aft_management_account_id != "" ? toset([var.existing_aft_management_account_id]) : toset([])

  # The provider validates `email` even for imported accounts, where it is
  # ignored (ignore_changes). Use a syntactically valid stand-in for those.
  # Found by the Moto emulator test (tests/emulator).
  imported_account_email = "imported-account@example.com"
  log_archive_email      = var.log_archive_account_email != "" ? var.log_archive_account_email : local.imported_account_email
  audit_email            = var.audit_account_email != "" ? var.audit_account_email : local.imported_account_email
  aft_management_email   = var.aft_management_account_email != "" ? var.aft_management_account_email : local.imported_account_email
}

resource "aws_organizations_organization" "this" {
  count = local.is_new_org ? 1 : 0

  feature_set          = "ALL"
  enabled_policy_types = ["SERVICE_CONTROL_POLICY"]

  # Control Tower enables its own trusted access (controltower, config,
  # cloudtrail, sso, ...). Seed the basics and let Control Tower add the rest.
  aws_service_access_principals = [
    "controltower.amazonaws.com",
    "sso.amazonaws.com",
  ]

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [aws_service_access_principals, enabled_policy_types]
  }
}

data "aws_organizations_organization" "this" {
  depends_on = [aws_organizations_organization.this]
}

locals {
  root_id = data.aws_organizations_organization.this.roots[0].id
  org_id  = data.aws_organizations_organization.this.id
}

############################################
# Organizational units (flat, directly under root)
############################################
import {
  for_each = local.import_security_ou
  to       = aws_organizations_organizational_unit.security
  id       = each.value
}

resource "aws_organizations_organizational_unit" "security" {
  name      = var.security_ou_name
  parent_id = local.root_id

  lifecycle {
    prevent_destroy = true
  }
}

import {
  for_each = local.import_ous
  to       = aws_organizations_organizational_unit.governed[each.key]
  id       = each.value
}

resource "aws_organizations_organizational_unit" "governed" {
  for_each = var.governed_ous

  name      = each.key
  parent_id = local.root_id

  lifecycle {
    prevent_destroy = true
  }
}

############################################
# Shared accounts required by Control Tower
# New accounts are created; existing ones are imported and MOVED into the
# Security OU (parent_id is managed). Name/email of imported accounts are
# left as they are (ignore_changes) so Terraform never tries to replace them.
############################################
import {
  for_each = local.import_log_archive
  to       = aws_organizations_account.log_archive
  id       = each.value
}

resource "aws_organizations_account" "log_archive" {
  name      = "${var.account_name_prefix}-log-archive"
  email     = local.log_archive_email
  parent_id = aws_organizations_organizational_unit.security.id

  close_on_deletion          = false
  iam_user_access_to_billing = "DENY"

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [name, email, role_name, iam_user_access_to_billing]

    precondition {
      condition     = var.log_archive_account_email != "" || length(local.import_log_archive) > 0
      error_message = "Set log_archive_account_email (new account) or, in existing mode, existing_log_archive_account_id."
    }
  }
}

import {
  for_each = local.import_audit
  to       = aws_organizations_account.audit
  id       = each.value
}

resource "aws_organizations_account" "audit" {
  name      = "${var.account_name_prefix}-audit"
  email     = local.audit_email
  parent_id = aws_organizations_organizational_unit.security.id

  close_on_deletion          = false
  iam_user_access_to_billing = "DENY"

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [name, email, role_name, iam_user_access_to_billing]

    precondition {
      condition     = var.audit_account_email != "" || length(local.import_audit) > 0
      error_message = "Set audit_account_email (new account) or, in existing mode, existing_audit_account_id."
    }
  }
}

############################################
# AFT management account (lands in the registered Infrastructure OU)
############################################
import {
  for_each = local.import_aft_mgmt
  to       = aws_organizations_account.aft_management
  id       = each.value
}

resource "aws_organizations_account" "aft_management" {
  name      = "${var.account_name_prefix}-aft-management"
  email     = local.aft_management_email
  parent_id = aws_organizations_organizational_unit.governed["Infrastructure"].id

  # Control Tower enrollment needs AWSControlTowerExecution in the account.
  # For an imported account this is ignored: create the role yourself first.
  role_name                  = "AWSControlTowerExecution"
  close_on_deletion          = false
  iam_user_access_to_billing = "DENY"

  # Create/move only after the OU is registered so auto-enrollment picks it up.
  depends_on = [aws_controltower_baseline.ou]

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [name, email, role_name, iam_user_access_to_billing]

    precondition {
      condition     = var.aft_management_account_email != "" || length(local.import_aft_mgmt) > 0
      error_message = "Set aft_management_account_email (new account) or, in existing mode, existing_aft_management_account_id."
    }
  }
}

check "existing_mode_inputs" {
  assert {
    condition = local.is_new_org || (
      var.existing_security_ou_id == "" || can(regex("^ou-[0-9a-z]{4,32}-[a-z0-9]{8,32}$", var.existing_security_ou_id))
    )
    error_message = "existing_security_ou_id does not look like an OU ID (ou-xxxx-xxxxxxxx)."
  }

  assert {
    condition     = local.is_new_org || length(setsubtract(keys(var.existing_ou_ids), keys(var.governed_ous))) == 0
    error_message = "existing_ou_ids has keys that are not in governed_ous; they are ignored."
  }

  assert {
    condition = !local.is_new_org || (
      var.existing_security_ou_id == "" && length(var.existing_ou_ids) == 0 &&
      var.existing_log_archive_account_id == "" && var.existing_audit_account_id == "" &&
      var.existing_aft_management_account_id == ""
    )
    error_message = "organization_mode is \"new\" but existing_* IDs are set; they are ignored. Did you mean organization_mode = \"existing\"?"
  }
}
