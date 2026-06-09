output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer"
  value       = module.ecs.alb_dns_name
}

output "cloudfront_domain" {
  description = "Domain name of the CloudFront distribution"
  value       = module.cdn.cloudfront_domain
}

output "rds_endpoint" {
  description = "Connection endpoint for the RDS PostgreSQL instance"
  value       = module.rds.rds_endpoint
  sensitive   = true
}

output "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  value       = module.ecs.ecs_cluster_name
}

output "ecr_backend_url" {
  description = "ECR repository URL for the backend image"
  value       = module.ecs.ecr_backend_url
}

output "ecr_frontend_url" {
  description = "ECR repository URL for the frontend image"
  value       = module.ecs.ecr_frontend_url
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = module.vpc.vpc_id
}

output "s3_frontend_bucket" {
  description = "Name of the S3 bucket hosting the frontend static assets"
  value       = module.cdn.s3_frontend_bucket
}
