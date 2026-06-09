output "rds_endpoint" {
  description = "RDS instance connection endpoint"
  value       = aws_db_instance.main.address
  sensitive   = true
}

output "rds_port" {
  value = aws_db_instance.main.port
}

output "rds_instance_id" {
  description = "RDS instance identifier (used by monitoring module)"
  value       = aws_db_instance.main.identifier
}

output "db_secret_arn" {
  description = "ARN of the Secrets Manager secret containing DB credentials"
  value       = aws_secretsmanager_secret.db.arn
}

output "db_secret_name" {
  value = aws_secretsmanager_secret.db.name
}
