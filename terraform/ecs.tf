# ---------- Cloud Map (private DNS: product.shop.local) ----------
resource "aws_service_discovery_private_dns_namespace" "shop" {
  name = "shop.local"
  vpc  = aws_vpc.main.id
}

resource "aws_service_discovery_service" "product" {
  name = "product"
  dns_config {
    namespace_id   = aws_service_discovery_private_dns_namespace.shop.id
    routing_policy = "MULTIVALUE"
    dns_records {
      ttl  = 10
      type = "A"
    }
  }
  health_check_custom_config {
    failure_threshold = 1
  }
}

# ---------- Cluster and logs ----------
resource "aws_ecs_cluster" "shop" {
  name = "shop-cluster"
}

resource "aws_cloudwatch_log_group" "svc" {
  for_each          = toset(["product", "cart"])
  name              = "/ecs/shop-${each.key}"
  retention_in_days = 7
}

# ---------- Task definitions ----------
locals {
  db_secret_arn = aws_db_instance.shop.master_user_secret[0].secret_arn
}

resource "aws_ecs_task_definition" "product" {
  family                   = "shop-product"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 512
  execution_role_arn       = aws_iam_role.task_execution.arn

  container_definitions = jsonencode([{
    name         = "product"
    image        = "${aws_ecr_repository.svc["product"].repository_url}:latest"
    essential    = true
    portMappings = [{ containerPort = 8080, protocol = "tcp" }]
    environment = [
      { name = "DB_HOST", value = aws_db_instance.shop.address },
      { name = "DB_USER", value = "admin" },
      { name = "DB_NAME", value = "shopdb" },
    ]
    secrets = [{ name = "DB_PASSWORD", valueFrom = "${local.db_secret_arn}:password::" }]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.svc["product"].name
        "awslogs-region"        = var.region
        "awslogs-stream-prefix" = "product"
      }
    }
  }])
}

resource "aws_ecs_task_definition" "cart" {
  family                   = "shop-cart"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 512
  execution_role_arn       = aws_iam_role.task_execution.arn
  task_role_arn            = aws_iam_role.cart_task.arn

  container_definitions = jsonencode([{
    name         = "cart"
    image        = "${aws_ecr_repository.svc["cart"].repository_url}:latest"
    essential    = true
    portMappings = [{ containerPort = 8080, protocol = "tcp" }]
    environment = [
      { name = "TABLE_NAME", value = aws_dynamodb_table.cart.name },
      { name = "AWS_REGION", value = var.region },
      { name = "PRODUCT_URL", value = "http://product.shop.local:8080" },
    ]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.svc["cart"].name
        "awslogs-region"        = var.region
        "awslogs-stream-prefix" = "cart"
      }
    }
  }])
}

# ---------- Services ----------
resource "aws_ecs_service" "product" {
  name                              = "shop-product"
  cluster                           = aws_ecs_cluster.shop.id
  task_definition                   = aws_ecs_task_definition.product.arn
  desired_count                     = 2
  launch_type                       = "FARGATE"
  health_check_grace_period_seconds = 60

  network_configuration {
    subnets          = aws_subnet.app[*].id
    security_groups  = [aws_security_group.product.id]
    assign_public_ip = false
  }
  load_balancer {
    target_group_arn = aws_lb_target_group.svc["product"].arn
    container_name   = "product"
    container_port   = 8080
  }
  service_registries {
    registry_arn = aws_service_discovery_service.product.arn
  }

  depends_on = [aws_lb_listener_rule.svc, aws_nat_gateway.nat, aws_iam_role_policy.read_db_secret]

  # the GitHub Actions pipeline registers new task definition revisions
  lifecycle {
    ignore_changes = [task_definition, desired_count]
  }
}

resource "aws_ecs_service" "cart" {
  name                              = "shop-cart"
  cluster                           = aws_ecs_cluster.shop.id
  task_definition                   = aws_ecs_task_definition.cart.arn
  desired_count                     = 2
  launch_type                       = "FARGATE"
  health_check_grace_period_seconds = 60

  network_configuration {
    subnets          = aws_subnet.app[*].id
    security_groups  = [aws_security_group.cart.id]
    assign_public_ip = false
  }
  load_balancer {
    target_group_arn = aws_lb_target_group.svc["cart"].arn
    container_name   = "cart"
    container_port   = 8080
  }

  depends_on = [aws_lb_listener_rule.svc, aws_nat_gateway.nat]

  lifecycle {
    ignore_changes = [task_definition, desired_count]
  }
}

# ---------- Auto scaling: min 2, max 4, target CPU 50% ----------
locals {
  scaled = {
    product = aws_ecs_service.product.name
    cart    = aws_ecs_service.cart.name
  }
}

resource "aws_appautoscaling_target" "svc" {
  for_each           = local.scaled
  service_namespace  = "ecs"
  scalable_dimension = "ecs:service:DesiredCount"
  resource_id        = "service/${aws_ecs_cluster.shop.name}/${each.value}"
  min_capacity       = 2
  max_capacity       = 4
}

resource "aws_appautoscaling_policy" "cpu" {
  for_each           = local.scaled
  name               = "${each.key}-cpu-50"
  policy_type        = "TargetTrackingScaling"
  service_namespace  = aws_appautoscaling_target.svc[each.key].service_namespace
  scalable_dimension = aws_appautoscaling_target.svc[each.key].scalable_dimension
  resource_id        = aws_appautoscaling_target.svc[each.key].resource_id

  target_tracking_scaling_policy_configuration {
    target_value = 50
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
  }
}
