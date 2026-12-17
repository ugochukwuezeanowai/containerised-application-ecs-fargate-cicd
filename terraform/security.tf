# Security groups chain together: internet -> load balancer -> services -> database.

resource "aws_security_group" "alb" {
  name        = "${var.name}-alb-sg"
  description = "Load balancer: HTTP from the internet"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "${var.name}-alb-sg" }
}

resource "aws_security_group" "product" {
  name        = "${var.name}-product-sg"
  description = "Product service: port 8080 from the load balancer and the cart service"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "${var.name}-product-sg" }
}

resource "aws_security_group" "cart" {
  name        = "${var.name}-cart-sg"
  description = "Cart service: port 8080 from the load balancer"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "${var.name}-cart-sg" }
}

resource "aws_security_group" "db" {
  name        = "${var.name}-db-sg"
  description = "Database: MySQL from the product service only"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "${var.name}-db-sg" }
}

# Load balancer
resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
  description       = "HTTP from the internet"
}

resource "aws_vpc_security_group_egress_rule" "alb_out" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "All outbound"
}

# Product service
resource "aws_vpc_security_group_ingress_rule" "product_from_alb" {
  security_group_id            = aws_security_group.product.id
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
  description                  = "From the load balancer"
}

resource "aws_vpc_security_group_ingress_rule" "product_from_cart" {
  security_group_id            = aws_security_group.product.id
  referenced_security_group_id = aws_security_group.cart.id
  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
  description                  = "From the cart service"
}

resource "aws_vpc_security_group_egress_rule" "product_out" {
  security_group_id = aws_security_group.product.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "All outbound"
}

# Cart service
resource "aws_vpc_security_group_ingress_rule" "cart_from_alb" {
  security_group_id            = aws_security_group.cart.id
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
  description                  = "From the load balancer"
}

resource "aws_vpc_security_group_egress_rule" "cart_out" {
  security_group_id = aws_security_group.cart.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "All outbound"
}

# Database
resource "aws_vpc_security_group_ingress_rule" "db_from_product" {
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = aws_security_group.product.id
  from_port                    = 3306
  to_port                      = 3306
  ip_protocol                  = "tcp"
  description                  = "MySQL from the product service"
}
