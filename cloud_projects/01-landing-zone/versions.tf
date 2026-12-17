terraform {
  required_version = ">= 1.9.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # Start with local state for the very first apply (no S3 bucket exists yet),
  # then migrate: create a state bucket in the management account and run
  # `terraform init -migrate-state` after uncommenting this block.
  # backend "s3" {
  #   bucket       = "<prefix>-mgmt-tfstate-<account-id>"
  #   key          = "landing-zone/terraform.tfstate"
  #   region       = "us-west-2"
  #   encrypt      = true
  #   use_lockfile = true
  # }
}
