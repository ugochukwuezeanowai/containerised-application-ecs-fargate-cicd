# ---------- Database subnet group + RDS MySQL (single-AZ) ----------
resource "aws_db_subnet_group" "shop" {
  name       = "shop-db-subnet-group"
  subnet_ids = aws_subnet.db[*].id
}

resource "aws_db_instance" "shop" {
  identifier        = "shop-db"
  engine            = "mysql"
  engine_version    = "8.0"
  instance_class    = "db.t4g.micro"
  allocated_storage = 20
  storage_type      = "gp3"

  username                    = "admin"
  manage_master_user_password = true # RDS creates and stores the password in Secrets Manager

  db_subnet_group_name   = aws_db_subnet_group.shop.name
  vpc_security_group_ids = [aws_security_group.db.id]
  multi_az               = false
  publicly_accessible    = false

  backup_retention_period = 0
  skip_final_snapshot     = true
  deletion_protection     = false
  apply_immediately       = true
}

# ---------- DynamoDB cart table ----------
resource "aws_dynamodb_table" "cart" {
  name         = "shop-cart"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "cartId"
  range_key    = "productId"

  attribute {
    name = "cartId"
    type = "S"
  }
  attribute {
    name = "productId"
    type = "S"
  }
}

# ---------- ECR repositories ----------
resource "aws_ecr_repository" "svc" {
  for_each             = toset(["product", "cart"])
  name                 = "shop-${each.key}"
  force_delete         = true # lets terraform destroy remove repos that still hold images
  image_tag_mutability = "MUTABLE"
}
