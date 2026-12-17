# Screenshots

Account IDs are blacked out or cropped.

## Phase 2: build

- `phase-2-build/01-dashboard-top.png`: CloudWatch dashboard: ECS CPU per service and RDS CPU over 12 hours (UTC). The ECS spike is the scale-out load test.
- `phase-2-build/02-dashboard-bottom.png`: Same dashboard: RDS connections, healthy tasks per service, requests through the load balancer.
- `phase-2-build/03-services-running.png`: ECS cluster shop-cluster with both services, shop-product and shop-cart, Active.
- `phase-2-build/04-scale-out-event.png`: ECS event: alarm product-cpu-50 AlarmHigh set the desired count to 4.
- `phase-2-build/05-alarms-1.png`: CloudWatch alarms (1 of 2). AlarmLow showing In alarm is normal while the service sits at its minimum of 2 tasks.
- `phase-2-build/06-alarms-2.png`: CloudWatch alarms (2 of 2): auto scaling AlarmLow and AlarmHigh.
- `phase-2-build/07-self-healing-tasks.png`: shop-product tasks after one was stopped by hand: ECS started a replacement and the service stayed at 2 running.
- `phase-2-build/08-product-api.png`: GET /product through the load balancer returns the 4 products stored in RDS MySQL.
- `phase-2-build/09-product-db-health.png`: GET /product/health/db: the product service reaches the private database.
- `phase-2-build/10-cart-health.png`: GET /cart/health through the load balancer.
- `phase-2-build/11-cart-tests.png`: Cart service tests from CloudShell: add an item, reject an unknown product, read the cart, and 404 on the root path.
- `phase-2-build/12-vpc-resource-map.png`: VPC resource map: route tables and the internet gateway shop-igw.
- `phase-2-build/13-subnets.png`: The six subnets: public, app and database, in two Availability Zones.
- `phase-2-build/14-nat-gateways.png`: One NAT gateway per Availability Zone, both Available.
- `phase-2-build/15-private-route-table-a.png`: shop-private-rt-a: default route goes to the NAT gateway in AZ a.
- `phase-2-build/16-private-route-table-b.png`: shop-private-rt-b: default route goes to the NAT gateway in AZ b.
- `phase-2-build/17-alb-listener-rules.png`: ALB listener rules: /cart* and /product* routed to their own target groups, anything else returns the default response.
- `phase-2-build/18-security-groups.png`: Security groups for the load balancer, product service and cart service.
- `phase-2-build/19-dynamodb-shop-cart.png`: DynamoDB table shop-cart, on-demand, partition key cartId and sort key productId.
- `phase-2-build/20-rds-shop-db.png`: RDS MySQL shop-db, db.t4g.micro, Available.
- `phase-2-build/21-db-subnet-group.png`: RDS subnet group using the two private database subnets.
- `phase-2-build/22-ecr-repositories.png`: Private ECR repositories shop-product and shop-cart.
- `phase-2-build/23-task-definition-cart.png`: Task definition shop-cart: Fargate, awsvpc, its own task role.
- `phase-2-build/24-iam-task-execution-role.png`: shop-task-execution-role: the AWS managed ECS policy plus a small inline policy to read the database secret.
- `phase-2-build/25-iam-cart-task-role.png`: shop-cart-task-role: the role the cart containers use to reach DynamoDB.
- `phase-2-build/26-log-groups.png`: CloudWatch log groups /ecs/shop-product and /ecs/shop-cart.
- `phase-2-build/27-cloud-map-namespace.png`: Cloud Map private namespace shop.local for service discovery.
- `phase-2-build/28-vpc-details.png`: VPC anycompany-shop-vpc, 10.2.0.0/16.

## Phase 3: CI/CD

- `phase-3-cicd/01-oidc-provider.png`: IAM OpenID Connect provider for GitHub Actions.
- `phase-3-cicd/02-deploy-role.png`: shop-github-deploy-role: the role GitHub Actions assumes, with the deploy-to-ecs policy.
- `phase-3-cicd/03-github-secret.png`: The only repository secret is the role ARN. No AWS access keys are stored in GitHub.
- `phase-3-cicd/04-pipeline-run-6-green.png`: GitHub Actions run #6: both services built and deployed, total 3m 56s.
- `phase-3-cicd/05-service-revision-3.png`: shop-product on task definition revision 3 after a pipeline deploy: 2 running, deployment Success.
- `phase-3-cicd/06-live-switch-all-200.png`: Health check polled once per second during a rollout: every response 200, then version 2 appears.

## Phase 4: Terraform

- `phase-4-terraform/01-shop-frontend.png`: The S3 front end: products read from RDS through the product service, and a cart item stored in DynamoDB through the cart service.
- `phase-4-terraform/02-product-api.png`: GET /product through the Terraform-built load balancer returns the 4 products.
- `phase-4-terraform/03-pipeline-run-7.png`: GitHub Actions run #7 on the Terraform-built stack: both services deployed, total 3m 58s.
- `phase-4-terraform/04-terraform-no-changes.png`: `terraform plan` after an apply was cut off by a lost connection: No changes, the infrastructure matches the code.
- `phase-4-terraform/05-resource-count-79.png`: `terraform state list` without data sources: 79 resources.
- `phase-4-terraform/06-destroy-complete.png`: `terraform destroy`: 79 destroyed in 4m 52s.

