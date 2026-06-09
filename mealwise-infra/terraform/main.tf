terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.50" }
  }
  backend "s3" {
    bucket         = "mealwise-terraform-state"
    key            = "prod/terraform.tfstate"
    region         = "ap-south-1"
    encrypt        = true
    dynamodb_table = "mealwise-terraform-locks"
  }
}

provider "aws" {
  region = var.aws_region
  default_tags {
    tags = local.common_tags
  }
}

# CloudFront ACM certificates MUST be in us-east-1
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
  default_tags {
    tags = local.common_tags
  }
}

locals {
  common_tags = {
    Project     = "MealWise"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# ---------------------------------------------------------------
# VPC Module
# ---------------------------------------------------------------
module "vpc" {
  source      = "./modules/vpc"
  app_name    = var.app_name
  environment = var.environment
  vpc_cidr    = var.vpc_cidr
}

# ---------------------------------------------------------------
# ECS Module  (ECR, Cluster, ALB, Services, Auto-Scaling)
# ---------------------------------------------------------------
module "ecs" {
  source = "./modules/ecs"

  app_name            = var.app_name
  environment         = var.environment
  aws_region          = var.aws_region
  vpc_id              = module.vpc.vpc_id
  public_subnet_ids   = module.vpc.public_subnet_ids
  private_subnet_ids  = module.vpc.private_subnet_ids
  alb_sg_id           = module.vpc.alb_sg_id
  ecs_sg_id           = module.vpc.ecs_sg_id

  ecs_backend_cpu     = var.ecs_backend_cpu
  ecs_backend_memory  = var.ecs_backend_memory
  ecs_frontend_cpu    = var.ecs_frontend_cpu
  ecs_frontend_memory = var.ecs_frontend_memory

  backend_image_tag   = var.backend_image_tag
  frontend_image_tag  = var.frontend_image_tag

  db_secret_arn       = module.rds.db_secret_arn
  redis_endpoint      = module.elasticache.redis_endpoint

  acm_certificate_arn = module.cdn.alb_acm_certificate_arn

  min_capacity        = var.min_capacity
  max_capacity        = var.max_capacity
}

# ---------------------------------------------------------------
# RDS Module
# ---------------------------------------------------------------
module "rds" {
  source = "./modules/rds"

  app_name           = var.app_name
  environment        = var.environment
  db_name            = var.db_name
  db_instance_class  = var.db_instance_class
  private_subnet_ids = module.vpc.private_subnet_ids
  rds_sg_id          = module.vpc.rds_sg_id
}

# ---------------------------------------------------------------
# ElastiCache Module
# ---------------------------------------------------------------
module "elasticache" {
  source = "./modules/elasticache"

  app_name           = var.app_name
  environment        = var.environment
  private_subnet_ids = module.vpc.private_subnet_ids
  redis_sg_id        = module.vpc.redis_sg_id
}

# ---------------------------------------------------------------
# CDN Module  (S3, CloudFront, ACM, Route53)
# ---------------------------------------------------------------
module "cdn" {
  source = "./modules/cdn"

  app_name    = var.app_name
  environment = var.environment
  domain_name = var.domain_name
  alb_dns_name = module.ecs.alb_dns_name

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }
}

# ---------------------------------------------------------------
# Monitoring Module
# ---------------------------------------------------------------
module "monitoring" {
  source = "./modules/monitoring"

  app_name             = var.app_name
  environment          = var.environment
  aws_region           = var.aws_region
  ecs_cluster_name     = module.ecs.ecs_cluster_name
  alb_arn_suffix       = module.ecs.alb_arn_suffix
  rds_instance_id      = module.rds.rds_instance_id
  alert_email          = var.alert_email
}
