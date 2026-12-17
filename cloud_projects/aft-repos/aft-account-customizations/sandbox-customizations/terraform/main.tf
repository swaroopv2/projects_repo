############################################
# Account customizations "sandbox-customizations".
# Runs only in accounts whose request sets account_customizations_name = "sandbox-customizations".
# Add per-account-type resources here (VPC, budgets, IAM roles, ...).
############################################
data "aws_caller_identity" "current" {}

output "account_id" {
  value = data.aws_caller_identity.current.account_id
}
