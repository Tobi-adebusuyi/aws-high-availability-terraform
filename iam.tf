resource "aws_iam_role" "app" {
  name = "project-1-app-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name        = "project-1-app-role"
    Environment = "Lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_iam_instance_profile" "app" {
  name = "project-1-app-profile"
  role = aws_iam_role.app.name
}