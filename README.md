# Containerised Application on AWS (ECS Fargate + GitHub Actions)

**Result:** a push to `main` reaches live traffic in about 2 minutes with 0 failed requests and 0 AWS keys stored in GitHub; a stopped task is replaced in about 2 minutes with 0 failed requests; the shop scales from 2 to 4 tasks in about 7 minutes under load; the whole system is 79 Terraform resources that destroy in 4 min 52 s and costs about $0.22 per hour to run.

A small online shop made of two containerised microservices on Amazon ECS Fargate, with an automated CI/CD pipeline. I designed it, built it by hand in the console, automated deployment with GitHub Actions, then rebuilt it as code with Terraform.

![Architecture diagram](architecture.png)

## Project Documentation

- [Phase 1: Architecture Design](documentation/phase-1-architecture-design.md)
- [Phase 2: Build by hand in the console](documentation/phase-2-build.md)
- [Phase 3: CI/CD with GitHub Actions](documentation/phase-3-cicd.md)
- [Phase 4: Terraform rebuild](documentation/phase-4-terraform.md)
- [Screenshots index](screenshots/README.md)

## What this project shows

- Containers: Docker images built and stored in Amazon ECR
- ECS Fargate services running with no servers to manage
- An Application Load Balancer with path-based routing (`/product`, `/cart`)
- Service discovery between microservices (AWS Cloud Map)
- Auto scaling for each service
- A relational database (RDS MySQL) and a NoSQL database (DynamoDB), one per service
- CI/CD with GitHub Actions signing in to AWS through OIDC, with no stored AWS keys
- Monitoring with CloudWatch
- Infrastructure as code: the whole system, 79 resources, built and destroyed with Terraform
- A static front end on S3 that uses both services

## AWS Services

| AWS Service | Purpose |
|---|---|
| Amazon VPC, subnets, NAT gateways | Network across two Availability Zones, with private subnets for the app and the database, and free gateway endpoints for S3 and DynamoDB |
| Amazon ECS on AWS Fargate | Runs the product and cart containers with no servers to manage |
| Amazon ECR | Stores the container images |
| Application Load Balancer | Routes `/product` and `/cart` to the right service |
| Amazon RDS (MySQL) | Product data |
| Amazon DynamoDB | Cart data |
| AWS Secrets Manager | Database password managed by RDS |
| AWS Cloud Map | Service discovery |
| Amazon CloudWatch | Logs, alarms and a dashboard |
| Amazon SNS | Alarm emails |
| Amazon S3 | Static front end (website hosting) |
| Terraform | Defines all of the above as code |
| AWS IAM (OIDC) | Temporary role for GitHub Actions, no stored keys |

## Current Project Status

- [x] Phase 1: Architecture design
- [x] Phase 2: Build by hand in the AWS console
- [x] Phase 3: CI/CD with GitHub Actions and measured results
- [x] Phase 4: Terraform rebuild and final documentation

## Measured Results

Every number below was measured on the running system. Times are read to the minute, so they are stated as "about".

| Measurement | Result |
|---|---|
| Push-to-live (commit until new code answers live) | about 2 minutes |
| Pipeline run time (median of 4 clean runs) | 3 min 57 s (range 3m 43s to 4m 01s) |
| Failed requests during a rollout | 0 |
| AWS credentials stored in GitHub | 0 |
| Product service deployment in the console | 1 min 57 s |
| Cart service deployment in the console | 1 min 21 s |
| Self-healing after a task was stopped by hand | about 2 minutes, 0 failed requests |
| Scale-out, 2 to 4 tasks under load | about 7 minutes after load started (alarm after 6 minutes) |
| Scale-in, back to 2 tasks after the load stopped | about 22 minutes |
| Running cost, full day (usage cost at normal prices) | $5.87, about $0.22 per hour |
| Resources managed by Terraform | 79 |
| `terraform destroy`, all 79 resources | 4 min 52 s |
| Pipeline run on the Terraform-built stack | 3 min 58 s |

Details and how each number was measured: [Phase 2](documentation/phase-2-build.md), [Phase 3](documentation/phase-3-cicd.md) and [Phase 4](documentation/phase-4-terraform.md).

## Trade-offs

| Decision | Why | What it costs |
|---|---|---|
| One NAT gateway per Availability Zone (2 in total) | Tasks in each AZ keep their outbound access if the other AZ fails | The two NAT gateways are the largest cost line |
| Single-AZ RDS database | Lower cost and simpler to run | If that AZ fails, the product data is offline until it recovers |
| HTTP only, no domain or certificate | Keeps the focus on containers and delivery | Traffic is not encrypted in transit |
| Fargate, not EC2 | No servers to patch or size | Pay per task while it runs |
| Cloud Map for service-to-service calls, not an internal load balancer | No second load balancer to pay for | A small monthly fee for the private DNS zone it creates ($0.50) |
| GitHub Actions signs in with an OIDC role, not access keys | No long-lived secret to leak or rotate | More to set up, and a real debugging session (see Phase 3) |
| Auto scaling: minimum 2, maximum 4 tasks, CPU target 50% | Minimum 2 keeps both AZs covered; the maximum caps the bill | Scale-in is slow: about 22 minutes to return to 2 tasks |
| Terraform state kept in CloudShell, no remote backend | One person and one environment, no extra bucket or lock table | State is lost if the CloudShell home folder is deleted; no safe teamwork |
| Public, HTTP-only S3 front end; APIs allow any origin | Simple for a demo with public product data | Not encrypted, and any site could call the read endpoints. A real site would add CloudFront and HTTPS |

## What it costs to run

Measured in Cost Explorer for one full day with everything running (Dec 16, UTC, usage cost at normal prices): **$5.87, about $0.22 per hour.** The $0.50 Route 53 line is a monthly fee charged once, so it is left out of the hourly figure ($5.37 over 24 hours). Left on 24/7 that is about $165 a month, calculated from the measured day. Cost Explorer revises recent days, so this is the figure as read on Dec 18.

| Item | Cost for the day |
|---|---|
| NAT gateways and their data (EC2-Other) | $2.46 |
| Fargate tasks (ECS) | $1.31 |
| Route 53 private zone from Cloud Map (monthly fee, charged once) | $0.50 |
| Load balancer | $0.59 |
| RDS | $0.51 |
| VPC | $0.48 |
| Everything else | $0.01 |

Because the system is built to be created and destroyed, it only costs money while it is up. Full breakdown in [Phase 2](documentation/phase-2-build.md).

## Screenshots

![Pipeline run: both services deployed in 3m 56s](screenshots/phase-3-cicd/04-pipeline-run-6-green.png)

![Rollout polled once per second: every response 200, then version 2](screenshots/phase-3-cicd/06-live-switch-all-200.png)

![Auto scaling event: desired count set to 4](screenshots/phase-2-build/04-scale-out-event.png)

![CloudWatch dashboard](screenshots/phase-2-build/01-dashboard-top.png)

![Self-healing: a stopped task is replaced](screenshots/phase-2-build/07-self-healing-tasks.png)

![The only repository secret is the role ARN](screenshots/phase-3-cicd/03-github-secret.png)

![One NAT gateway per Availability Zone](screenshots/phase-2-build/14-nat-gateways.png)

![The S3 front end: products from RDS, cart item stored in DynamoDB](screenshots/phase-4-terraform/01-shop-frontend.png)

![terraform destroy: 79 resources in 4 min 52 s](screenshots/phase-4-terraform/06-destroy-complete.png)

More in the [screenshots index](screenshots/README.md).
