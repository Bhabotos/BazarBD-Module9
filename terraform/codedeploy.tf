# ==========================================
# BazarBD CodeDeploy (in-place, rolling, ALB-aware)
# Deployment group is attached to the EXISTING backend ASG and target group.
# Attaching an ASG makes CodeDeploy add a launch lifecycle hook so new
# instances automatically receive the latest successful revision (Task 8).
# ==========================================

resource "aws_iam_role" "codedeploy" {
  name = "${var.project_name}-CodeDeploy-Service-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "codedeploy.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = { Project = var.project_name }
}

resource "aws_iam_role_policy_attachment" "codedeploy" {
  role       = aws_iam_role.codedeploy.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSCodeDeployRole"
}

# Backend instances (existing, manually created role) must be able to read the
# pipeline artifact bucket so the CodeDeploy agent can download revisions.
resource "aws_iam_role_policy" "ec2_read_pipeline_artifacts" {
  name = "BazarBD-Read-Pipeline-Artifacts"
  role = "BazarBD-EC2-Role"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:GetObjectVersion"]
        Resource = "${aws_s3_bucket.pipeline_artifacts.arn}/*"
      },
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = aws_s3_bucket.pipeline_artifacts.arn
      }
    ]
  })
}

resource "aws_codedeploy_app" "backend" {
  name             = "${var.project_name}-Backend"
  compute_platform = "Server"

  tags = { Project = var.project_name }
}

resource "aws_codedeploy_deployment_group" "backend" {
  app_name               = aws_codedeploy_app.backend.name
  deployment_group_name  = "${var.project_name}-Backend-DG"
  service_role_arn       = aws_iam_role.codedeploy.arn
  deployment_config_name = "CodeDeployDefault.OneAtATime"

  autoscaling_groups = [aws_autoscaling_group.backend.name]

  deployment_style {
    deployment_type   = "IN_PLACE"
    deployment_option = "WITH_TRAFFIC_CONTROL"
  }

  load_balancer_info {
    target_group_info {
      name = aws_lb_target_group.backend.name
    }
  }

  auto_rollback_configuration {
    enabled = true
    events  = ["DEPLOYMENT_FAILURE"]
  }

  depends_on = [aws_iam_role_policy_attachment.codedeploy]

  tags = { Project = var.project_name }
}
