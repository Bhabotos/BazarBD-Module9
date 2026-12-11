
# ==========================================
# BazarBD Database EC2
# OS       : Ubuntu 24.04 LTS
# Database : MySQL 8.4 LTS
# Subnet   : Private Database Subnet AZ-A
# ==========================================

data "aws_ami" "ubuntu_2404" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "database" {
  ami                    = data.aws_ami.ubuntu_2404.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.db_private_a.id
  vpc_security_group_ids = [aws_security_group.database.id]

  # IAM Instance Profile
  iam_instance_profile = "BazarBD-EC2-Role"

  associate_public_ip_address = false

  # Database initialization script
  user_data = file("${path.module}/../scripts/database-setup.sh")

  user_data_replace_on_change = true

  root_block_device {
    volume_size           = 20
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  tags = {
    Name    = "${var.project_name}-Database-EC2"
    Project = var.project_name
    Tier    = "Database"
  }

  depends_on = [
    aws_iam_role_policy.bazarbd_ssm_parameter
  ]

  # The "most recent" Ubuntu AMI moves over time; never replace the DB host (and its data) for that
  lifecycle {
    ignore_changes = [ami]
  }
}
