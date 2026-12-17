# Run with credentials for the AWS Organizations MANAGEMENT account.
provider "aws" {
  region = var.home_region

  default_tags {
    tags = var.default_tags
  }
}
