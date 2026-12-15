# Phase 1: Architecture design

This is the design for a containerised application on AWS. Nothing is built yet. Phase 2 builds it by hand in the console, Phase 3 adds the CI/CD pipeline and measures it, and Phase 4 rebuilds everything with Terraform.

![Architecture diagram](../architecture.png)

## Scenario

Anycompany wants a small online shop split into independent services that can be deployed and scaled separately, without managing servers. A code change should reach production automatically and safely.

## What gets built

| Part | Choice | Purpose |
|---|---|---|
| Product service | Container on ECS Fargate | Lists products |
| Cart service | Container on ECS Fargate | Holds a shopping cart |
| Front end | Static page on Amazon S3 | Simple web page that calls the two services |
| Load balancer | Application Load Balancer | Routes `/product` and `/cart` to the right service |
| Product data | Amazon RDS MySQL 8.4, Single-AZ, private | Relational data |
| Cart data | Amazon DynamoDB | Key-value data, no servers |
| Image store | Amazon ECR, 2 repositories | Stores the container images |
| Service discovery | AWS Cloud Map | Lets services find each other by name |
| Secrets | AWS Secrets Manager (RDS-managed) | Database password never appears in code |
| Monitoring | Amazon CloudWatch | Logs, alarms and a deploy-time dashboard |
| CI/CD | GitHub Actions with OIDC | Build, push and deploy on every push, no stored AWS keys |

## Network plan

- **Region:** ca-central-1 (Canada Central), two Availability Zones.
- **VPC:** 10.2.0.0/16 (separate from the earlier project VPCs).

| Subnet | AZ A | AZ B | Holds |
|---|---|---|---|
| Public | 10.2.1.0/24 | 10.2.2.0/24 | ALB, NAT gateways |
| Private app | 10.2.11.0/24 | 10.2.12.0/24 | Fargate tasks |
| Private DB | 10.2.21.0/24 | 10.2.22.0/24 | RDS |

- An internet gateway serves the public subnets.
- One NAT gateway per AZ gives private tasks outbound access (ECR image pulls, AWS APIs).
- A free **gateway endpoint** for S3 and DynamoDB keeps that traffic on the AWS network.
- Private DB subnets have no internet route.

## How a request flows

1. The browser loads the static page from S3.
2. The page calls the ALB over HTTP.
3. The ALB routes `/product` to the product service and `/cart` to the cart service. Tasks run in both AZs.
4. The product service reads from RDS (port 3306). The cart service reads and writes DynamoDB through the gateway endpoint.
5. Services find each other through Cloud Map names.

## How a deployment flows

1. A push to GitHub triggers GitHub Actions.
2. GitHub Actions signs in to AWS with OIDC and assumes a temporary IAM role (no AWS keys stored in GitHub).
3. The workflow builds the Docker image, pushes it to ECR, and updates the ECS service.
4. ECS starts new tasks, waits for health checks, and replaces the old ones.

## Security design

- Security groups chain from tier to tier: internet to ALB, ALB to tasks, tasks to RDS. The database accepts connections only from the product service.
- Tasks run in private subnets with no public IP.
- The RDS master password is generated and stored by Secrets Manager (`manage_master_user_password`). The task role is allowed to read only that secret.
- The GitHub role trusts only this repository and has only the permissions the pipeline needs (ECR push, ECS deploy).
- Each service gets its own task role with least privilege (the cart service can reach only its DynamoDB table).

## Design decisions and trade-offs

| Decision | Why | Trade-off |
|---|---|---|
| ECS Fargate, not EC2 or EKS | No servers or cluster nodes to manage | Costs more per vCPU than EC2, and less control than EKS |
| Two services with their own databases | Shows independent scaling and the right data store for each | More moving parts than one app |
| RDS for products, DynamoDB for the cart | Relational data in SQL, simple key-value data in NoSQL | Two databases to secure and monitor |
| One NAT gateway per AZ | No cross-AZ dependency | Two NAT gateways cost about double |
| Single-AZ RDS | Free plan blocks Multi-AZ | No database failover |
| Gateway endpoint for S3 and DynamoDB | Free, keeps traffic private | ECR still needs NAT (interface endpoints cost extra) |
| HTTP only, no custom domain | Keeps the focus on containers and the pipeline | Not production-ready until HTTPS is added |
| Static front end on S3 | Cheap, no server | Website endpoint is HTTP only, so HTTPS would need CloudFront |
| GitHub Actions with OIDC | No long-lived AWS keys in GitHub | Needs an IAM identity provider and a trust policy |
| Cloud Map service discovery | Services call each other by name, not IP | One more service to configure |
| CPU target tracking at 50% | Scales without hand-tuned thresholds | Not tuned to real traffic |

## Cost estimate

About $0.20 to $0.30 per hour while the stack runs (two NAT gateways, the ALB, small Fargate tasks and a small RDS). This is an estimate. The real figure will be taken from Cost Explorer after the build.

## What will be measured

The final write-up will lead with real numbers, taken from test runs:

| Measure | How |
|---|---|
| Push-to-live deploy time | Time several pipeline runs from `git push` to the new version answering requests, and report the median |
| Stored AWS credentials | Count in GitHub (target: zero, because of OIDC) |
| Scale-out time | Load test, then time how long until new tasks are running |
| Self-healing time | Stop a task and time how long ECS takes to replace it |
| Cost per hour | Cost Explorer, before credits |
| Resources in Terraform | Count from `terraform plan` |

## Phases

1. **Design** (this document and the diagram)
2. **Build by hand in the console:** VPC, NAT, ECR, task definitions, ECS services, ALB path routing, Cloud Map, DynamoDB, RDS, S3 front end, auto scaling, tests.
3. **CI/CD and measured results:** GitHub Actions with OIDC, deploy-time measurements, monitoring.
4. **Terraform rebuild and documentation.**
