output "organization_id" {
  value = local.org_id
}

output "landing_zone_arn" {
  value = aws_controltower_landing_zone.this.arn
}

output "landing_zone_drift_status" {
  value = aws_controltower_landing_zone.this.drift_status
}

output "management_account_id" {
  value = data.aws_caller_identity.current.account_id
}

output "log_archive_account_id" {
  value = aws_organizations_account.log_archive.id
}

output "audit_account_id" {
  value = aws_organizations_account.audit.id
}

output "aft_management_account_id" {
  value = aws_organizations_account.aft_management.id
}

output "ou_ids" {
  value = merge(
    { (var.security_ou_name) = aws_organizations_organizational_unit.security.id },
    { for k, v in aws_organizations_organizational_unit.governed : k => v.id }
  )
}

output "enabled_controls" {
  value = sort(keys(aws_controltower_control.ou))
}
