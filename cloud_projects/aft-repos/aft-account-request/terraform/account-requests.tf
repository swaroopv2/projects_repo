############################################
# Account requests. One module block = one AWS account.
# Push to main -> AFT pipeline vends the account into the named OU, where it
# inherits the OU's Control Tower baseline + built-in controls automatically.
#
# Emails must be unique and never used for an AWS account before.
# ManagedOrganizationalUnit must be an OU registered by 01-landing-zone
# (Infrastructure, Prod, NonProd, Sandbox).
############################################

module "sandbox_01" {
  source = "./modules/aft-account-request"

  control_tower_parameters = {
    AccountEmail              = "aws-sandbox-01@example.com"
    AccountName               = "sandbox-01"
    ManagedOrganizationalUnit = "Sandbox"
    SSOUserEmail              = "cloud-admins@example.com"
    SSOUserFirstName          = "Cloud"
    SSOUserLastName           = "Admins"
  }

  account_tags = {
    "environment" = "sandbox"
    "owner"       = "platform-team"
    "cost-center" = "TBD"
  }

  change_management_parameters = {
    change_requested_by = "platform-team"
    change_reason       = "Initial sandbox account"
  }

  custom_fields = {
    environment = "sandbox"
  }

  account_customizations_name = "sandbox-customizations"
}

module "workload_nonprod_01" {
  source = "./modules/aft-account-request"

  control_tower_parameters = {
    AccountEmail              = "aws-workload-nonprod-01@example.com"
    AccountName               = "workload-nonprod-01"
    ManagedOrganizationalUnit = "NonProd"
    SSOUserEmail              = "cloud-admins@example.com"
    SSOUserFirstName          = "Cloud"
    SSOUserLastName           = "Admins"
  }

  account_tags = {
    "environment" = "nonprod"
    "owner"       = "platform-team"
    "cost-center" = "TBD"
  }

  change_management_parameters = {
    change_requested_by = "platform-team"
    change_reason       = "First non-prod workload account"
  }

  custom_fields = {
    environment = "nonprod"
  }

  account_customizations_name = "workload-baseline"
}

module "workload_prod_01" {
  source = "./modules/aft-account-request"

  control_tower_parameters = {
    AccountEmail              = "aws-workload-prod-01@example.com"
    AccountName               = "workload-prod-01"
    ManagedOrganizationalUnit = "Prod"
    SSOUserEmail              = "cloud-admins@example.com"
    SSOUserFirstName          = "Cloud"
    SSOUserLastName           = "Admins"
  }

  account_tags = {
    "environment" = "prod"
    "owner"       = "platform-team"
    "cost-center" = "TBD"
  }

  change_management_parameters = {
    change_requested_by = "platform-team"
    change_reason       = "First prod workload account"
  }

  custom_fields = {
    environment = "prod"
  }

  account_customizations_name = "workload-baseline"
}
