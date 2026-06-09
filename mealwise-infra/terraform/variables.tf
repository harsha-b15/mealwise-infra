variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
  default     = "ap-south-1"
}

variable "environment" {
  description = "Deployment environment (prod, staging, dev)"
  type        = string
  default     = "prod"

  validation {
    condition     = contains(["prod", "staging", "dev"], var.environment)
    error_message = "environment must be one of: prod, staging, dev"
  }
}

variable "app_name" {
  description = "Application name used as a prefix for all resources"
  type        = string
  default     = "mealwise"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.micro"
}

variable "ecs_backend_cpu" {
  description = "CPU units for the backend ECS task (1024 = 1 vCPU)"
  type        = number
  default     = 1024
}

variable "ecs_backend_memory" {
  description = "Memory in MiB for the backend ECS task"
  type        = number
  default     = 2048
}

variable "ecs_frontend_cpu" {
  description = "CPU units for the frontend ECS task"
  type        = number
  default     = 256
}

variable "ecs_frontend_memory" {
  description = "Memory in MiB for the frontend ECS task"
  type        = number
  default     = 512
}

variable "domain_name" {
  description = "Primary domain name for the application"
  type        = string
  default     = "mealwise.in"
}

variable "backend_image_tag" {
  description = "Docker image tag for the backend service"
  type        = string
  default     = "latest"
}

variable "frontend_image_tag" {
  description = "Docker image tag for the frontend service"
  type        = string
  default     = "latest"
}

variable "db_name" {
  description = "PostgreSQL database name"
  type        = string
  default     = "mealwise"
}

variable "min_capacity" {
  description = "Minimum number of ECS tasks for auto-scaling"
  type        = number
  default     = 1
}

variable "max_capacity" {
  description = "Maximum number of ECS tasks for auto-scaling"
  type        = number
  default     = 4
}

variable "alert_email" {
  description = "Email address for CloudWatch alarm notifications via SNS"
  type        = string
  default     = "ops@mealwise.in"
}
