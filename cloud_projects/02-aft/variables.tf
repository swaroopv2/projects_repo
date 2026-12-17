variable "ct_home_region" {
  type    = string
  default = "us-west-2"
}

variable "tf_backend_secondary_region" {
  description = "Replica Region for AFT's state bucket. Empty keeps everything in us-west-2 (no cross-Region DR for AFT state)."
  type        = string
  default     = ""
}

variable "ct_management_account_id" {
  type = string
}

variable "log_archive_account_id" {
  type = string
}

variable "audit_account_id" {
  type = string
}

variable "aft_management_account_id" {
  type = string
}

variable "github_org" {
  description = "GitHub org/user that owns the four private AFT repositories. Placeholder until the repo link is confirmed."
  type        = string
}

variable "account_vending_method" {
  description = "Fixed to service_catalog: accounts are vended through Control Tower Account Factory in AWS Service Catalog."
  type        = string
  default     = "service_catalog"

  validation {
    condition     = var.account_vending_method == "service_catalog"
    error_message = "This project vends accounts through Service Catalog only."
  }
}

variable "aft_terraform_version" {
  description = "Terraform version AFT's CodeBuild jobs install for customizations."
  type        = string
  default     = "1.17.3"
}

variable "aft_enable_vpc" {
  description = "Run AFT inside its own VPC (NAT gateways + endpoints cost roughly $100+/month). false runs CodeBuild/Lambda without a VPC."
  type        = bool
  default     = true
}
