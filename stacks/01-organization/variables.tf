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
