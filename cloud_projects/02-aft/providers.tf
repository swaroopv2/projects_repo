# Run with credentials for the Control Tower MANAGEMENT account.
# The AFT module assumes AWSControlTowerExecution into the AFT management,
# log archive and audit accounts on its own.
provider "aws" {
  region = var.ct_home_region
}
