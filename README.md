# Containerised Application on AWS (ECS Fargate + GitHub Actions)

**Result:** a push to `main` reaches live traffic in about 2 minutes with 0 failed requests and 0 AWS keys stored in GitHub; a stopped task is replaced in about 2 minutes with 0 failed requests; the shop scales from 2 to 4 tasks in about 7 minutes under load; the whole system costs about $0.20 per hour to run.

A small online shop made of two containerised microservices on Amazon ECS Fargate, with an automated CI/CD pipeline. I design it, build it by hand in the console, automate deployment with GitHub Actions, then rebuild it as code with Terraform.

![Architecture diagram](architecture.png)

## Project Documentation

- [Phase 1: Architecture Design](documentation/phase-1-architecture-design.md)
- [Phase 2: Build by hand in the console](documentation/phase-2-build.md)
- [Phase 3: CI/CD with GitHub Actions](documentation/phase-3-cicd.md)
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
- Infrastructure as code with Terraform (Phase 4, not started yet)

## AWS Services

| AWS Service | Purpose |
|---|---|
| Amazon VPC, subnets, NAT gateways | Network across two Availability Zones, with private subnets for the app and the database |
| Amazon ECS on AWS Fargate | Runs the product and cart containers with no servers to manage |
| Amazon ECR | Stores the container images |
| Application Load Balancer | Routes `/product` and `/cart` to the right service |
| Amazon RDS (MySQL) | Product data |
| Amazon DynamoDB | Cart data |
| AWS Secrets Manager | Database password managed by RDS |
| AWS Cloud Map | Service discovery |
| Amazon CloudWatch | Logs, alarms and a dashboard |
| Amazon SNS | Alarm emails |
| AWS IAM (OIDC) | Temporary role for GitHub Actions, no stored keys |

## Current Project Status

- [x] Phase 1: Architecture design
- [x] Phase 2: Build by hand in the AWS console
- [x] Phase 3: CI/CD with GitHub Actions and measured results
- [ ] Phase 4: Terraform rebuild and final documentation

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
| Running cost, full day (usage cost at normal prices) | $4.75, about $0.20 per hour |
| Resources created by Terraform, and full rebuild time | to be measured in Phase 4 |

Details and how each number was measured: [Phase 2](documentation/phase-2-build.md) and [Phase 3](documentation/phase-3-cicd.md).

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

## What it costs to run

Measured in Cost Explorer for one full day with everything running (Dec 16, UTC, usage cost at normal prices): **$4.75, about $0.20 per hour.** Left on 24/7 that is about $145 a month, calculated from the measured day.

| Item | Cost for the day |
|---|---|
| NAT gateways and their data (EC2-Other) | $1.96 |
| Fargate tasks (ECS) | $1.04 |
| Route 53 private zone from Cloud Map (monthly fee, charged once) | $0.50 |
| Load balancer | $0.47 |
| RDS | $0.39 |
| VPC | $0.38 |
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

More in the [screenshots index](screenshots/README.md).
