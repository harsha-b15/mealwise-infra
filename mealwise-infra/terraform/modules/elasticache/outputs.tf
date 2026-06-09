output "redis_endpoint" {
  description = "Redis cluster cache endpoint hostname"
  value       = aws_elasticache_cluster.main.cache_nodes[0].address
}

output "redis_port" {
  description = "Redis port"
  value       = aws_elasticache_cluster.main.cache_nodes[0].port
}

output "redis_cluster_id" {
  value = aws_elasticache_cluster.main.cluster_id
}
