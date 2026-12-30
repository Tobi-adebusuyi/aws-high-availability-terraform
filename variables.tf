variable "alert_email" {
  description = "Email address for infrastructure alerts"
  type        = string
  sensitive   = true
}

variable "ami_id" {
  description = "Approved Amazon Linux 2023 AMI for us-east-1"
  type        = string
  default     = "ami-00f520ee0512d18fc"

}

variable "enable_runtime" {
  description = "Controls whether runtime infrastructure is deployed"
  type        = bool
  default     = false
}