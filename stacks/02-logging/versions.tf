terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

locals {
  tags = {
    Project   = "lakeview-landing-zone"
    Owner     = "security-team"
    ManagedBy = "terraform"
  }
}

# Management account: owns the organization trail.
provider "aws" {
  region = var.region
  default_tags { tags = local.tags }
}

# Log Archive account: owns the bucket. Terraform steps into it through the role
# AWS Organizations created when the account was made.
provider "aws" {
  alias  = "log_archive"
  region = var.region

  assume_role {
    role_arn     = "arn:aws:iam::${var.log_archive_account_id}:role/OrganizationAccountAccessRole"
    session_name = "terraform-landing-zone"
  }

  default_tags { tags = local.tags }
}
