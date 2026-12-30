resource "aws_sns_topic" "alerts" {
  name = "project-1-alerts"

  tags = {
    Name        = "project-1-alerts"
    Environment = "Lab"
    ManagedBy   = "Terraform"
  }
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email

}