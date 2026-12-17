############################################
# AWS Control Tower Account Factory for Terraform (AFT)
# https://github.com/aws-ia/terraform-aws-control_tower_account_factory
############################################
module "aft" {
  source = "github.com/aws-ia/terraform-aws-control_tower_account_factory?ref=1.24.0"

  # Core accounts / Region
  ct_management_account_id    = var.ct_management_account_id
  log_archive_account_id      = var.log_archive_account_id
  audit_account_id            = var.audit_account_id
  aft_management_account_id   = var.aft_management_account_id
  ct_home_region              = var.ct_home_region
  tf_backend_secondary_region = var.tf_backend_secondary_region

  # Vending
  account_vending_method = var.account_vending_method

  # VCS: GitHub (AFT creates a CodeConnections connection you must approve
  # once in the AFT management account console).
  vcs_provider                                    = "github"
  account_request_repo_name                       = "${var.github_org}/aft-account-request"
  global_customizations_repo_name                 = "${var.github_org}/aft-global-customizations"
  account_customizations_repo_name                = "${var.github_org}/aft-account-customizations"
  account_provisioning_customizations_repo_name   = "${var.github_org}/aft-account-provisioning-customizations"
  account_request_repo_branch                     = "main"
  global_customizations_repo_branch               = "main"
  account_customizations_repo_branch              = "main"
  account_provisioning_customizations_repo_branch = "main"

  # Terraform used inside AFT pipelines
  terraform_distribution = "oss"
  terraform_version      = var.aft_terraform_version

  # Feature flags
  aft_feature_delete_default_vpcs_enabled = true
  aft_feature_cloudtrail_data_events      = false # Control Tower org trail already covers management events
  aft_feature_enterprise_support          = false

  aft_enable_vpc = var.aft_enable_vpc
}
