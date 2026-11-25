terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Management account, home region (where IAM Identity Center was enabled in the Okta to AWS lab).
provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "lakeview-landing-zone"
      Owner     = "iam-team"
      ManagedBy = "terraform"
    }
  }
}
