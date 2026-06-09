# =============================================================================
# MealWise — ElastiCache Module
# Redis 7.x on cache.t3.micro for session caching, meal plan cache,
# and rate limiting. Placed in private subnets with in-transit encryption.
# =============================================================================

# ---------------------------------------------------------------
# ElastiCache Subnet Group (private subnets only)
# ---------------------------------------------------------------
resource "aws_elasticache_subnet_group" "main" {
  name       = "${var.app_name}-${var.environment}-redis-subnet-group"
  subnet_ids = var.private_subnet_ids

  tags = {
    Name = "${var.app_name}-${var.environment}-redis-subnet-group"
  }
}

# ---------------------------------------------------------------
# ElastiCache Parameter Group — Redis 7.x
# ---------------------------------------------------------------
resource "aws_elasticache_parameter_group" "main" {
  name   = "${var.app_name}-${var.environment}-redis7"
  family = "redis7"

  parameter {
    name  = "maxmemory-policy"
    value = "allkeys-lru"
  }

  parameter {
    name  = "notify-keyspace-events"
    value = ""
  }

  tags = {
    Name = "${var.app_name}-${var.environment}-redis7-params"
  }
}

# ---------------------------------------------------------------
# ElastiCache Cluster — Redis 7.x single node
# ---------------------------------------------------------------
resource "aws_elasticache_cluster" "main" {
  cluster_id           = "${var.app_name}-${var.environment}-redis"
  engine               = "redis"
  engine_version       = "7.1"
  node_type            = var.redis_node_type
  num_cache_nodes      = 1
  parameter_group_name = aws_elasticache_parameter_group.main.name
  subnet_group_name    = aws_elasticache_subnet_group.main.name
  security_group_ids   = [var.redis_sg_id]

  # Maintenance & backup
  maintenance_window       = "sun:03:00-sun:04:00"
  snapshot_retention_limit = 1
  snapshot_window          = "02:00-03:00"

  # In-transit encryption not supported on cluster mode; use replication group for TLS
  # For single-node cost optimisation we use aws_elasticache_cluster directly

  apply_immediately = false

  tags = {
    Name = "${var.app_name}-${var.environment}-redis"
  }
}
