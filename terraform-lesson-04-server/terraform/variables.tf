variable "region" {
  description = "AWS region for the cloud workstation."
  type        = string
  default     = "eu-north-1"
}

variable "student_name" {
  description = "Your name or initials, used in resource names and tags (lowercase letters, digits and hyphens)."
  type        = string
  default     = "student"

  validation {
    condition     = can(regex("^[a-z0-9-]{2,20}$", var.student_name))
    error_message = "Use 2-20 lowercase letters, digits or hyphens."
  }
}

variable "allowed_cidr" {
  description = "Your public IP in CIDR form (for example 203.0.113.10/32). Only this address can reach SSH and port 8080 on the workstation."
  type        = string

  validation {
    condition     = can(cidrhost(var.allowed_cidr, 0))
    error_message = "allowed_cidr must be a valid CIDR such as 203.0.113.10/32."
  }
}

variable "instance_type" {
  description = "EC2 instance type for the cloud workstation."
  type        = string
  default     = "m7i-flex.large"
}

variable "disk_size_gb" {
  description = "Root disk size for the cloud workstation."
  type        = number
  default     = 30
}

variable "vpc_cidr" {
  description = "CIDR block for the workstation VPC."
  type        = string
  default     = "10.251.0.0/16"
}
