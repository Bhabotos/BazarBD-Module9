
# ==========================================
# BazarBD Backend Launch Template
# OS       : Ubuntu 24.04 LTS
# Runtime  : Node.js 24
# Port     : 3000
# ==========================================

resource "aws_launch_template" "backend" {
  name_prefix   = "${var.project_name}-Backend-"
  image_id      = aws_ami_from_instance.golden.id
  instance_type = "t3.micro"

  # Backend Security Group
  vpc_security_group_ids = [
    aws_security_group.backend.id
  ]

  # EC2 IAM Instance Profile
  iam_instance_profile {
    name = "BazarBD-EC2-Role"
  }

  # Backend User Data
  # Pass Database Private IP and SSM configuration
  user_data = base64encode(join("\n", [
    "#!/bin/bash",
    "export DB_HOST='${aws_instance.database.private_ip}'",
    "export AWS_REGION='${var.aws_region}'",
    "export SSM_PARAMETER='/bazarbd/prod/db_password'",
    file("${path.module}/../scripts/backend-boot.sh")
  ]))

  # Root EBS Volume
  block_device_mappings {
    device_name = "/dev/sda1"

    ebs {
      volume_size           = 20
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  # Require IMDSv2
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  # EC2 Instance Tags
  tag_specifications {
    resource_type = "instance"

    tags = {
      Name    = "${var.project_name}-Backend-EC2"
      Project = var.project_name
      Tier    = "Application"
    }
  }

  # EBS Volume Tags
  tag_specifications {
    resource_type = "volume"

    tags = {
      Name    = "${var.project_name}-Backend-Volume"
      Project = var.project_name
    }
  }

  lifecycle {
    create_before_destroy = true
  }

  # Wait for IAM permission policy
  depends_on = [
    aws_iam_role_policy.bazarbd_ssm_parameter
  ]
}
