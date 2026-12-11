
# ==========================================
# BazarBD Backend Auto Scaling Group
# Min     : 2
# Desired : 2
# Max     : 6
# Health  : ELB
# ==========================================

resource "aws_autoscaling_group" "backend" {
  name             = "${var.project_name}-Backend-ASG"
  min_size         = 2
  desired_capacity = 2
  max_size         = 6

  vpc_zone_identifier = [
    aws_subnet.app_private_a.id,
    aws_subnet.app_private_b.id
  ]

  target_group_arns = [
    aws_lb_target_group.backend.arn
  ]

  # CloudWatch group metrics (Task 5 evidence)
  metrics_granularity = "1Minute"
  enabled_metrics = [
    "GroupDesiredCapacity",
    "GroupInServiceInstances",
    "GroupTotalInstances",
  ]

  health_check_type         = "ELB"
  health_check_grace_period = 900

  launch_template {
    id      = aws_launch_template.backend.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-Backend-EC2"
    propagate_at_launch = true
  }

  tag {
    key                 = "Project"
    value               = var.project_name
    propagate_at_launch = true
  }

  # Target tracking owns the running capacity; do not reset it on apply
  lifecycle {
    ignore_changes = [desired_capacity]
  }
}
