resource "aws_lb" "app" {
  count              = var.enable_runtime ? 1 : 0
  name               = "project-1-alb"
  internal           = false
  load_balancer_type = "application"

  security_groups = [aws_security_group.alb.id]

  subnets = [
    aws_subnet.public_a.id,
    aws_subnet.public_b.id
  ]

  tags = {
    Name        = "project-1-alb"
    Environment = "Lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_lb_target_group" "app" {
  count       = var.enable_runtime ? 1 : 0
  name        = "project-1-app-tg"
  port        = 8080
  protocol    = "HTTP"
  target_type = "instance"
  vpc_id      = aws_vpc.main.id

  health_check {
    path                = "/health"
    protocol            = "HTTP"
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
    matcher             = "200"
  }

  tags = {
    Name = "project-1-app-tg"
  }
}


resource "aws_lb_listener" "http" {
  count             = var.enable_runtime ? 1 : 0
  load_balancer_arn = aws_lb.app[0].arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app[0].arn
  }
}


resource "aws_autoscaling_group" "app" {
  count = var.enable_runtime ? 1 : 0
  name  = "project-1-app-asg"

  min_size         = 2
  desired_capacity = 2
  max_size         = 3

  lifecycle {
    ignore_changes = [desired_capacity]
  }



  vpc_zone_identifier = [
    aws_subnet.private_a.id,
    aws_subnet.private_b.id
  ]

  target_group_arns = [aws_lb_target_group.app[0].arn]

  launch_template {
    id      = aws_launch_template.app.id
    version = aws_launch_template.app.latest_version
  }

  health_check_type         = "ELB"
  health_check_grace_period = 180

  depends_on = [aws_lb_listener.http]

  tag {
    key                 = "Name"
    value               = "project-1-app-server"
    propagate_at_launch = true


  }
}


resource "aws_cloudwatch_metric_alarm" "low_healthy_hosts" {
  count             = var.enable_runtime ? 1 : 0
  alarm_name        = "project-1-low-healthy-hosts"
  alarm_description = "Alert when fewer than two application servers are healthy"

  namespace           = "AWS/ApplicationELB"
  metric_name         = "HealthyHostCount"
  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 2
  comparison_operator = "LessThanThreshold"

  treat_missing_data = "missing"

  dimensions = {
    LoadBalancer = aws_lb.app[0].arn_suffix
    TargetGroup  = aws_lb_target_group.app[0].arn_suffix
  }

  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]

  tags = {
    Environment = "Lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_autoscaling_policy" "cpu" {
  count                  = var.enable_runtime ? 1 : 0
  name                   = "project-1-cpu-scaling"
  autoscaling_group_name = aws_autoscaling_group.app[0].name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }

    target_value = 60
  }
}

output "alb_dns_name" {
  value = var.enable_runtime ? aws_lb.app[0].dns_name : null
}