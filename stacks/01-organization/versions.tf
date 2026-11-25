terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Runs in the MANAGEMENT account (the account you signed up with).
# Credentials come from your AWS CLI profile, never from this repo.
provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "lakeview-landing-zone"
      Owner       = "platform-team"
      ManagedBy   = "terraform"
      Environment = "management"
    }
  }
}
