# The organization itself. It already exists (the AWS sign up's "advanced features" created it),
# so it's imported into Terraform instead of created. See LAB-GUIDE Part 1.
resource "aws_organizations_organization" "this" {
  feature_set = "ALL"

  # Terraform owns this whole list: any service left out gets its trusted access turned OFF.
  # So it lists everything already enabled (found with list-aws-service-access-for-organization)
  # plus CloudTrail, which the logging stack needs.
  aws_service_access_principals = concat(var.existing_service_access_principals, ["cloudtrail.amazonaws.com"])

  # Same rule for policy types: keep any that were already on.
  enabled_policy_types = distinct(concat(var.existing_policy_types, ["SERVICE_CONTROL_POLICY", "TAG_POLICY"]))
}

locals {
  root_id = aws_organizations_organization.this.roots[0].id
}

# OUs group accounts by purpose so policies can be applied per group, not per account.
resource "aws_organizations_organizational_unit" "security" {
  name      = "Security"
  parent_id = local.root_id
}

resource "aws_organizations_organizational_unit" "workloads" {
  name      = "Workloads"
  parent_id = local.root_id
}

# Log Archive: holds the organization's CloudTrail logs. Nobody works in this account day to day.
resource "aws_organizations_account" "log_archive" {
  name              = "lakeview-log-archive"
  email             = var.account_emails.log_archive
  parent_id         = aws_organizations_organizational_unit.security.id
  role_name         = "OrganizationAccountAccessRole"
  close_on_deletion = true

  lifecycle {
    ignore_changes = [role_name]
  }
}

# Dev: where the application projects in this portfolio get deployed.
resource "aws_organizations_account" "dev" {
  name              = "lakeview-dev"
  email             = var.account_emails.dev
  parent_id         = aws_organizations_organizational_unit.workloads.id
  role_name         = "OrganizationAccountAccessRole"
  close_on_deletion = true

  lifecycle {
    ignore_changes = [role_name]
  }
}
