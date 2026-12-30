resource "aws_launch_template" "app" {
  name_prefix   = "project-1-app-"
  image_id      = var.ami_id
  instance_type = "t3.micro"
  user_data     = filebase64("${path.module}/user_data.sh")

  vpc_security_group_ids = [aws_security_group.app.id]

  iam_instance_profile {
    name = aws_iam_instance_profile.app.name
  }
  monitoring {
    enabled = true
  }
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }
}

