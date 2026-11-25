variable "region" {
  type    = string
  default = "us-east-2"
}

variable "log_archive_account_id" {
  description = "From the 01-organization output log_archive_account_id."
  type        = string
}

variable "trail_name" {
  type    = string
  default = "lakeview-org-trail"
}
