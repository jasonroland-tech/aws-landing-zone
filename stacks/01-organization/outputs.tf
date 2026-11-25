output "organization_id" {
  value = aws_organizations_organization.this.id
}

output "management_account_id" {
  value = aws_organizations_organization.this.master_account_id
}

output "log_archive_account_id" {
  value = aws_organizations_account.log_archive.id
}

output "dev_account_id" {
  value = aws_organizations_account.dev.id
}
