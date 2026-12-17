############################################
# Service roles Control Tower needs before CreateLandingZone (API path)
# https://docs.aws.amazon.com/controltower/latest/userguide/lz-api-prereques.html
############################################
data "aws_iam_policy_document" "trust" {
  for_each = {
    admin      = "controltower.amazonaws.com"
    cloudtrail = "cloudtrail.amazonaws.com"
    stackset   = "cloudformation.amazonaws.com"
    config     = "config.amazonaws.com"
  }

  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = [each.value]
    }
  }
}

# AWSControlTowerAdmin
resource "aws_iam_role" "ct_admin" {
  name               = "AWSControlTowerAdmin"
  path               = "/service-role/"
  assume_role_policy = data.aws_iam_policy_document.trust["admin"].json
}

resource "aws_iam_role_policy" "ct_admin" {
  name = "AWSControlTowerAdminPolicy"
  role = aws_iam_role.ct_admin.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "ec2:DescribeAvailabilityZones"
      Resource = "*"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ct_admin" {
  role       = aws_iam_role.ct_admin.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSControlTowerServiceRolePolicy"
}

# AWSControlTowerCloudTrailRole (landing zone 4.0 wants the managed policy,
# not the old inline policy)
resource "aws_iam_role" "ct_cloudtrail" {
  name               = "AWSControlTowerCloudTrailRole"
  path               = "/service-role/"
  assume_role_policy = data.aws_iam_policy_document.trust["cloudtrail"].json
}

resource "aws_iam_role_policy_attachment" "ct_cloudtrail" {
  role       = aws_iam_role.ct_cloudtrail.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSControlTowerCloudTrailRolePolicy"
}

# AWSControlTowerStackSetRole
resource "aws_iam_role" "ct_stackset" {
  name               = "AWSControlTowerStackSetRole"
  path               = "/service-role/"
  assume_role_policy = data.aws_iam_policy_document.trust["stackset"].json
}

resource "aws_iam_role_policy" "ct_stackset" {
  name = "AWSControlTowerStackSetRolePolicy"
  role = aws_iam_role.ct_stackset.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["sts:AssumeRole"]
      Resource = ["arn:aws:iam::*:role/AWSControlTowerExecution"]
    }]
  })
}

# AWSControlTowerConfigAggregatorRoleForOrganizations
resource "aws_iam_role" "ct_config_aggregator" {
  name               = "AWSControlTowerConfigAggregatorRoleForOrganizations"
  path               = "/service-role/"
  assume_role_policy = data.aws_iam_policy_document.trust["config"].json
}

resource "aws_iam_role_policy_attachment" "ct_config_aggregator" {
  role       = aws_iam_role.ct_config_aggregator.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSConfigRoleForOrganizations"
}
