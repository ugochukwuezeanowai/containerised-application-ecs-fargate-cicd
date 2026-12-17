output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}

output "app_subnet_ids" {
  value = aws_subnet.app[*].id
}

output "db_subnet_ids" {
  value = aws_subnet.db[*].id
}

output "nat_gateway_ids" {
  value = aws_nat_gateway.nat[*].id
}

output "db_endpoint" { value = aws_db_instance.shop.address }
output "ecr_repo_urls" { value = { for k, r in aws_ecr_repository.svc : k => r.repository_url } }
output "deploy_role_arn" { value = aws_iam_role.github_deploy.arn }

output "alb_dns_name" { value = aws_lb.shop.dns_name }
