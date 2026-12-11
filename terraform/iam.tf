
# ==========================================
# BazarBD EC2 IAM Policy
# Purpose: Read DB password from SSM
# ==========================================

data "aws_caller_identity" "current" {}

resource "aws_iam_role_policy" "bazarbd_ssm_parameter" {
  name = "BazarBD-Read-Database-Password"
  role = "BazarBD-EC2-Role"

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Action = [
          "ssm:GetParameter"
        ]

        Resource = "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:parameter/bazarbd/prod/db_password"
      }
    ]
  })
}
