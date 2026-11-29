# Accounts that existed before Terraform: the AWS sign up created them.
# They're imported (see LAB-GUIDE Part 1) so Terraform can place them in the right OU.
# prevent_destroy and ignore_changes make sure Terraform can only MOVE them, never close or rename them.

# Runs IAM Identity Center as its delegated administrator, so it sits with the other security accounts.
resource "aws_organizations_account" "identity_admin" {
  name      = "Lakeview Identity Delegated Admin"
  email     = var.existing_accounts.identity_admin_email
  parent_id = aws_organizations_organizational_unit.security.id

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [name, email, role_name, iam_user_access_to_billing, close_on_deletion]
  }
}

# Jason-labs held the Okta to AWS lab. It becomes a sandbox under the workload guardrails.
resource "aws_organizations_account" "sandbox" {
  name      = "Jason-labs"
  email     = var.existing_accounts.sandbox_email
  parent_id = aws_organizations_organizational_unit.workloads.id

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [name, email, role_name, iam_user_access_to_billing, close_on_deletion]
  }
}
