terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Management account, in IAM Identity Center's home Region (us-east-1). The management account can
# manage permission sets and assignments even though a delegated admin runs Identity Center day to day.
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
