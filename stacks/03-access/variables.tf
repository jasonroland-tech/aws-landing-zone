variable "region" {
  type    = string
  default = "us-east-2"
}

variable "dev_account_id" {
  description = "From the 01-organization output dev_account_id."
  type        = string
}

variable "okta_groups" {
  description = "Okta groups pushed to IAM Identity Center by SCIM. Create and push them before applying."
  type = object({
    dev_admins   = string
    dev_readonly = string
  })
  default = {
    dev_admins   = "AWS-Dev-Admins"
    dev_readonly = "AWS-Dev-ReadOnly"
  }
}
