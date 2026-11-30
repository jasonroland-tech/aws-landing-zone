variable "region" {
  description = "Home region for Lakeview Health."
  type        = string
  default     = "us-east-2"
}

variable "allowed_regions" {
  description = "Regions member accounts may use. Everything else is denied by the region guard SCP. us-east-1 stays allowed because IAM Identity Center's home Region is there."
  type        = list(string)
  default     = ["us-east-1", "us-east-2", "us-west-2"]
}

variable "account_emails" {
  description = "A unique email for each new account. Gmail plus addressing works (you+lz-logs@gmail.com). Set in terraform.tfvars, which Git ignores."
  type = object({
    log_archive = string
    dev         = string
  })
}

variable "budget_email" {
  description = "Where budget alerts go."
  type        = string
}

variable "monthly_budget_usd" {
  description = "Monthly cost budget for the whole organization."
  type        = number
  default     = 15
}

variable "existing_service_access_principals" {
  description = "AWS services the organization already trusts. Discovered before the first apply so Terraform keeps them on."
  type        = list(string)
  default = [
    "account-access.amazonaws.com",
    "account.amazonaws.com",
    "compute-optimizer.amazonaws.com",
    "cost-optimization-hub.bcm.amazonaws.com",
    "iam.amazonaws.com",
    "notifications.amazonaws.com",
    "sso.amazonaws.com",
  ]
}

variable "existing_policy_types" {
  description = "Policy types already enabled on the organization root (found with list-roots). Kept on by Terraform."
  type        = list(string)
  default     = ["RESOURCE_CONTROL_POLICY"]
}

variable "existing_accounts" {
  description = "Accounts the AWS sign up created. Imported and moved into OUs, never created or closed by Terraform. Set in terraform.tfvars."
  type = object({
    identity_admin_email = string
    sandbox_email        = string
  })
}
