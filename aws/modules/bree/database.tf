resource "aws_db_subnet_group" "postgres" {
  count      = var.database.create ? 1 : 0
  name       = var.name
  subnet_ids = var.database.subnet_ids
  tags       = var.tags
}

resource "aws_security_group" "postgres" {
  count       = var.database.create ? 1 : 0
  name_prefix = "${var.name}-postgres-"
  description = "Postgres for ${var.name}"
  vpc_id      = var.database.vpc_id
  tags        = var.tags

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_ingress_rule" "postgres" {
  count                        = var.database.create ? 1 : 0
  security_group_id            = aws_security_group.postgres[0].id
  referenced_security_group_id = var.database.client_security_group
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

resource "aws_db_parameter_group" "postgres" {
  count  = var.database.create ? 1 : 0
  name   = var.name
  family = "postgres${split(".", var.database.engine_version)[0]}"
  tags   = var.tags

  parameter {
    name  = "rds.force_ssl"
    value = "1"
  }
}

resource "aws_db_instance" "postgres" {
  count                       = var.database.create ? 1 : 0
  identifier                  = var.name
  engine                      = "postgres"
  engine_version              = var.database.engine_version
  instance_class              = var.database.instance_class
  allocated_storage           = var.database.allocated_storage
  storage_type                = "gp3"
  storage_encrypted           = true
  db_name                     = "postgres"
  username                    = "bree_admin"
  manage_master_user_password = true
  db_subnet_group_name        = aws_db_subnet_group.postgres[0].name
  vpc_security_group_ids      = [aws_security_group.postgres[0].id]
  parameter_group_name        = aws_db_parameter_group.postgres[0].name
  multi_az                    = var.database.multi_az
  backup_retention_period     = var.database.backup_retention_period
  deletion_protection         = var.database.deletion_protection
  skip_final_snapshot         = var.database.skip_final_snapshot
  final_snapshot_identifier   = var.database.skip_final_snapshot ? null : "${var.name}-final"
  publicly_accessible         = false
  auto_minor_version_upgrade  = true
  copy_tags_to_snapshot       = true
  tags                        = var.tags
}
