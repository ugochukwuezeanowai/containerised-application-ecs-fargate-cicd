# Containerised Application on AWS (ECS Fargate + GitHub Actions)

A small online shop made of two containerised microservices on Amazon ECS Fargate, with an automated CI/CD pipeline. I design it, build it by hand in the console, automate deployment with GitHub Actions, then rebuild it as code with Terraform.

![Architecture diagram](architecture.png)

## Project Documentation

- [Phase 1: Architecture Design](documentation/phase-1-architecture-design.md)

## What this project shows

- Containers: Docker images built and stored in Amazon ECR
- ECS Fargate services running with no servers to manage
- An Application Load Balancer with path-based routing (`/product`, `/cart`)
- Service discovery between microservices (AWS Cloud Map)
- Auto scaling for each service
- A relational database (RDS MySQL) and a NoSQL database (DynamoDB), one per service
- CI/CD with GitHub Actions signing in to AWS through OIDC, with no stored AWS keys
- Monitoring with CloudWatch
- Infrastructure as code with Terraform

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
| Amazon S3 | Static front end, and the gateway endpoint for private access |
| Amazon CloudWatch | Logs, alarms and a deploy-time dashboard |
| AWS IAM (OIDC) | Temporary role for GitHub Actions, no stored keys |

## Current Project Status

- [x] Phase 1: Architecture design
- [ ] Phase 2: Build by hand in the AWS console
- [ ] Phase 3: CI/CD with GitHub Actions and measured results
- [ ] Phase 4: Terraform rebuild and final documentation

## Measured Results

These will be filled in with real numbers from test runs: push-to-live deploy time, scale-out time, self-healing time, cost per hour, and the number of stored AWS credentials.
