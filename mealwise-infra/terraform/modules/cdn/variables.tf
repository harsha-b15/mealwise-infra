variable "app_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "domain_name" {
  type    = string
  default = "mealwise.in"
}

variable "alb_dns_name" {
  description = "DNS name of the Application Load Balancer"
  type        = string
}
