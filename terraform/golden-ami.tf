# ==========================================
# BazarBD Golden AMI
# Builder instance runs scripts/bake-golden-ami.sh (no secrets baked).
# The AMI (and its snapshot) are Terraform-managed so they are
# destroyed with the rest of the project.
# ==========================================

resource "aws_instance" "golden_builder" {
  ami                    = data.aws_ami.ubuntu_2404.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.app_private_a.id
  vpc_security_group_ids = [aws_security_group.backend.id]

  iam_instance_profile        = "BazarBD-EC2-Role"
  associate_public_ip_address = false

  user_data                   = file("${path.module}/../scripts/bake-golden-ami.sh")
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
    Name    = "${var.project_name}-Golden-AMI-Builder"
    Project = var.project_name
    Tier    = "Build"
  }

  lifecycle {
    ignore_changes = [ami]
  }
}

resource "aws_ami_from_instance" "golden" {
  name               = "${var.project_name}-Golden-AMI-v1"
  description        = "BazarBD golden image: Node.js 24, AWS CLI v2, CodeDeploy agent, app v1 (no secrets)"
  source_instance_id = aws_instance.golden_builder.id

  tags = {
    Name    = "${var.project_name}-Golden-AMI-v1"
    Project = var.project_name
  }
}
