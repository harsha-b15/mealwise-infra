# =============================================================================
# MealWise — RDS Module
# PostgreSQL 16 with Multi-AZ, encryption, performance insights, and
# Secrets Manager integration for credential management.
# =============================================================================

# ---------------------------------------------------------------
# DB Subnet Group (private subnets only)
# ---------------------------------------------------------------
resource "aws_db_subnet_group" "main" {
  name       = "${var.app_name}-${var.environment}-db-subnet-group"
  subnet_ids = var.private_subnet_ids

  tags = {
    Name = "${var.app_name}-${var.environment}-db-subnet-group"
  }
}

# ---------------------------------------------------------------
# DB Parameter Group — PostgreSQL 16 tuning
# ---------------------------------------------------------------
resource "aws_db_parameter_group" "main" {
  name   = "${var.app_name}-${var.environment}-pg16"
  family = "postgres16"

  parameter {
    name  = "log_min_duration_statement"
    value = "1000"
  }

  parameter {
    name  = "log_connections"
    value = "1"
  }

  parameter {
    name  = "log_disconnections"
    value = "1"
  }

  parameter {
    name  = "log_lock_waits"
    value = "1"
  }

  parameter {
    name  = "shared_preload_libraries"
    value = "pg_stat_statements"
  }

  tags = {
    Name = "${var.app_name}-${var.environment}-pg16-params"
  }
}

# ---------------------------------------------------------------
# Random password for RDS (generated once, stored in Secrets Manager)
# ---------------------------------------------------------------
resource "random_password" "db" {
  length           = 32
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

# ---------------------------------------------------------------
# RDS Instance — PostgreSQL 16
# ---------------------------------------------------------------
resource "aws_db_instance" "main" {
  identifier = "${var.app_name}-${var.environment}-postgres"

  # Engine
  engine               = "postgres"
  engine_version       = "16.2"
  instance_class       = var.db_instance_class
  db_name              = var.db_name
  username             = "mealwise_admin"
  password             = random_password.db.result

  # Storage
  storage_type          = "gp3"
  allocated_storage     = 20
  max_allocated_storage = 100
  storage_encrypted     = true

  # Network
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [var.rds_sg_id]
  publicly_accessible    = false

  # High availability
  multi_az = var.environment == "prod" ? true : false

  # Parameters
  parameter_group_name = aws_db_parameter_group.main.name

  # Backups & maintenance
  backup_retention_period   = 7
  backup_window             = "01:00-02:00"
  maintenance_window        = "Mon:02:00-Mon:03:00"
  delete_automated_backups  = false
  copy_tags_to_snapshot     = true

  # Snapshots
  skip_final_snapshot       = false
  final_snapshot_identifier = "${var.app_name}-${var.environment}-final-snapshot"
  deletion_protection       = true

  # Monitoring
  monitoring_interval             = 60
  monitoring_role_arn             = aws_iam_role.rds_enhanced_monitoring.arn
  performance_insights_enabled    = true
  performance_insights_retention_period = 7
  enabled_cloudwatch_logs_exports = ["postgresql", "upgrade"]

  # Auto minor version upgrades
  auto_minor_version_upgrade = true

  tags = {
    Name = "${var.app_name}-${var.environment}-postgres"
  }
}

# ---------------------------------------------------------------
# IAM Role for RDS Enhanced Monitoring
# ---------------------------------------------------------------
data "aws_iam_policy_document" "rds_monitoring_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["monitoring.rds.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "rds_enhanced_monitoring" {
  name               = "${var.app_name}-${var.environment}-rds-monitoring-role"
  assume_role_policy = data.aws_iam_policy_document.rds_monitoring_assume.json

  tags = {
    Name = "${var.app_name}-${var.environment}-rds-monitoring-role"
  }
}

resource "aws_iam_role_policy_attachment" "rds_enhanced_monitoring" {
  role       = aws_iam_role.rds_enhanced_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# ---------------------------------------------------------------
# Secrets Manager — DB credentials
# ---------------------------------------------------------------
resource "aws_secretsmanager_secret" "db" {
  name                    = "${var.app_name}/db"
  description             = "MealWise PostgreSQL database credentials"
  recovery_window_in_days = 7

  tags = {
    Name = "${var.app_name}-${var.environment}-db-secret"
  }
}

resource "aws_secretsmanager_secret_version" "db" {
  secret_id = aws_secretsmanager_secret.db.id

  secret_string = jsonencode({
    username = aws_db_instance.main.username
    password = random_password.db.result
    host     = aws_db_instance.main.address
    port     = tostring(aws_db_instance.main.port)
    dbname   = aws_db_instance.main.db_name
    url      = "jdbc:postgresql://${aws_db_instance.main.address}:${aws_db_instance.main.port}/${aws_db_instance.main.db_name}"
  })
}
