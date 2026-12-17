variable "home_region" {
  description = "Control Tower home Region. Identity Center, AFT and the landing zone API all live here."
  type        = string
  default     = "us-west-2"
}

variable "governed_regions" {
  description = "Regions Control Tower governs. Must include home_region. Kept to us-west-2 only by design."
  type        = list(string)
  default     = ["us-west-2"]

  validation {
    condition     = contains(var.governed_regions, var.home_region)
    error_message = "governed_regions must include home_region."
  }
}

variable "allowed_regions" {
  description = "Regions workloads may use (Region deny control CT.MULTISERVICE.PV.1). Global services (IAM, Organizations, STS, Route 53, CloudFront, support, billing) are exempted by the control itself."
  type        = list(string)
  default     = ["us-west-2"]
}

variable "landing_zone_version" {
  description = "Control Tower landing zone version."
  type        = string
  default     = "4.0"
}

variable "ct_baseline_version" {
  description = "AWSControlTowerBaseline version compatible with landing_zone_version (5.0 pairs with landing zone 4.0)."
  type        = string
  default     = "5.0"
}

variable "organization_mode" {
  description = <<-EOT
    "new"      = this management account has no AWS Organization yet; Terraform creates it,
                 the OUs and the shared accounts.
    "existing" = an Organization already exists. Terraform reads it (never manages or deletes it).
                 OUs / accounts listed in the existing_* variables are IMPORTED into state
                 instead of created; anything not listed is still created.
  EOT
  type        = string
  default     = "new"

  validation {
    condition     = contains(["new", "existing"], var.organization_mode)
    error_message = "organization_mode must be \"new\" or \"existing\"."
  }
}

variable "existing_security_ou_id" {
  description = "existing mode only: ID (ou-xxxx-xxxxxxxx) of an OU to use as the Security OU. Must sit directly under root. Empty = create it."
  type        = string
  default     = ""
}

variable "existing_ou_ids" {
  description = "existing mode only: map of governed_ous key => existing OU ID to import (e.g. { Prod = \"ou-ab12-34cd56ef\" }). The OU is renamed to the key if names differ. Unlisted OUs are created."
  type        = map(string)
  default     = {}
}

variable "existing_log_archive_account_id" {
  description = "existing mode only: 12-digit ID of an account to use as Log Archive. Empty = create a new one."
  type        = string
  default     = ""
}

variable "existing_audit_account_id" {
  description = "existing mode only: 12-digit ID of an account to use as Audit. Empty = create a new one."
  type        = string
  default     = ""
}

variable "existing_aft_management_account_id" {
  description = "existing mode only: 12-digit ID of an account to use as AFT management. Empty = create a new one."
  type        = string
  default     = ""
}

variable "security_ou_name" {
  description = "OU that holds the Control Tower shared accounts (log archive and audit). In landing zone 4.0 these must share one OU directly under root."
  type        = string
  default     = "Security"
}

variable "governed_ous" {
  description = "Top-level OUs to create and register with Control Tower (AWSControlTowerBaseline). Key = OU name. elective_controls are added on top of the common set."
  type = map(object({
    elective_controls = optional(list(string), [])
    region_deny       = optional(bool, true)
  }))
  default = {
    Infrastructure = {} # AFT management account, shared networking/tooling
    Prod           = {}
    NonProd        = {}
    Sandbox        = {}
  }
}

variable "log_archive_account_email" {
  description = "Unique, never-before-used email for the Log Archive account."
  type        = string
  default     = ""
}

variable "audit_account_email" {
  description = "Unique, never-before-used email for the Audit (security tooling) account."
  type        = string
  default     = ""
}

variable "aft_management_account_email" {
  description = "Unique, never-before-used email for the AFT management account."
  type        = string
  default     = ""
}

variable "account_name_prefix" {
  description = "Prefix for shared account names."
  type        = string
  default     = "lz"
}

variable "log_retention_days" {
  description = "Retention for the Control Tower logging bucket (CloudTrail) and Config bucket."
  type        = number
  default     = 365
}

variable "access_logging_retention_days" {
  description = "Retention for the S3 access-log buckets Control Tower creates."
  type        = number
  default     = 365
}

variable "enable_identity_center" {
  description = "Let Control Tower manage IAM Identity Center (accessManagement). Set false if you use an external IdP without Identity Center."
  type        = bool
  default     = true
}

variable "identity_center_enabled_baseline_arn" {
  description = <<-EOT
    ARN of the IdentityCenterBaseline *enabled baseline* that Control Tower creates during landing zone setup.
    Unknown until the landing zone exists, so leave empty on the first apply and fill it in
    from scripts/lookup-ids.sh before registering OUs (see README, phase 2).
  EOT
  type        = string
  default     = ""
}

variable "create_kms_key" {
  description = "Create a customer managed KMS key for Control Tower CloudTrail and Config logs."
  type        = bool
  default     = true
}

variable "enable_auto_enrollment" {
  description = "Turn on Control Tower auto-enrollment (remediation type INHERITANCE_DRIFT) so accounts moved into a registered OU get enrolled automatically."
  type        = bool
  default     = true
}

variable "default_tags" {
  description = "Tags applied to every taggable resource."
  type        = map(string)
  default = {
    managed-by = "terraform"
    stack      = "aws-control-tower-landing-zone"
  }
}
