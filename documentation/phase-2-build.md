# Phase 2: Build the containerised shop by hand

**Result:** Two containerised services (product and cart) run on ECS Fargate across two Availability Zones behind one load balancer. Measured on the running system: product deployment 1 min 57 s, cart deployment 1 min 21 s, self-healing after a stopped task about 2 minutes with 0 failed requests, scale-out from 2 to 4 tasks about 7 minutes after load started, and scale-in back to 2 tasks about 22 minutes after the load stopped. Running cost for the whole system: about $0.22 per hour.

Region: ca-central-1. Everything was built by hand in the console first, so that Phase 4 (Terraform) rebuilds something already understood.

## What was built

| Layer | Resources |
|---|---|
| Network | VPC 10.2.0.0/16; 2 public, 2 app and 2 database subnets across 2 AZs; internet gateway; one NAT gateway per AZ; route tables per tier |
| Entry point | Internet-facing Application Load Balancer, HTTP :80; rules `/product*` and `/cart*`; default action returns 404 |
| Compute | ECS cluster `shop-cluster` (Fargate); services `shop-product` and `shop-cart`, 2 tasks each, in private app subnets, no public IPs |
| Images | ECR repositories `shop-product` and `shop-cart`, built in CloudShell (Docker was not needed on the laptop) |
| Data | Product service: RDS MySQL (single-AZ, private subnets, password managed by Secrets Manager). Cart service: DynamoDB table `shop-cart` (on-demand) |
| Service discovery | Cloud Map private namespace `shop.local`; the cart service calls `product.shop.local:8080` to validate products |
| Scaling | Service auto scaling, target tracking on CPU 50%, minimum 2, maximum 4 tasks, per service |
| Observability | CloudWatch log groups per service; 3 alarms (unhealthy product targets, unhealthy cart targets, ALB 5XX errors) emailing through SNS; the 2 auto scaling alarms per service; a 5-graph dashboard |

## Security design

- Security groups chain together: the load balancer accepts HTTP from the internet; the services accept port 8080 only from the load balancer (and the product service also from the cart service); MySQL accepts connections only from the product service.
- Tasks have no public IPs. Outbound traffic goes through a NAT gateway in the same AZ.
- The database password is created and rotated by RDS in Secrets Manager. It is never in the code, the task definition text or the repository. The task execution role may read that one secret only.
- The cart task role may only get, put, delete and query items in the one DynamoDB table.

## Measured results

| Measurement | Result | How it was measured |
|---|---|---|
| Product service deployment | 1 min 57 s | ECS Deployments page, "Completed in" |
| Cart service deployment | 1 min 21 s | same |
| Self-healing | about 2 minutes (stopped 12:24, back to 2 healthy tasks 12:26) | Stopped one `shop-product` task by hand while a loop requested `/product` through the load balancer once per second |
| Failed requests during self-healing | 0 (every response was HTTP 200) | same loop |
| Scale-out | 2 to 4 tasks; alarm fired 6 minutes after load started, all 4 tasks running about 7 minutes after | 64 parallel request threads from CloudShell; ECS service events and Deployments page |
| Scale-in | back to 2 tasks about 22 minutes after the load stopped (3 at +16 min, 2 at +22 min) | ECS service events |

Times are read from consoles to the minute, so they are stated as "about".

## Problems met and fixed

- **Cart service would not start:** the container image address had been pasted twice into the task definition. Fixed with a new task definition revision.
- **Product service returned HTTP 500:** the database host in the task definition was still a placeholder. The `/product/health/db` route printed the exact database error, which made it a two-minute fix.
- **Database "unknown database shopdb":** the RDS instance was created without an initial database. The product service now creates the database itself on first connection.
- **First load test did not trigger scaling:** 120 `curl` loops from CloudShell peaked at about 37% CPU because CloudShell was the bottleneck. A small multi-threaded script reached the 50% target.

## Cost

Measured in Cost Explorer for one full day with the whole system running (Dec 16, UTC, usage cost at normal prices): **$5.87, about $0.22 per hour.** The $0.50 Route 53 line is a monthly fee charged once, so it is left out of the hourly figure ($5.37 over 24 hours).

| Item (Cost Explorer service) | Cost for the day |
|---|---|
| EC2-Other (holds the two NAT gateways and their data) | $2.46 |
| Elastic Container Service (Fargate tasks) | $1.31 |
| Route 53 (private DNS zone created by Cloud Map; a monthly fee charged once) | $0.50 |
| Elastic Load Balancing | $0.59 |
| Relational Database Service | $0.51 |
| VPC | $0.48 |
| Secrets Manager | $0.01 |
| ECR, DynamoDB, CloudWatch, S3, SNS, others | $0.00 |
| **Total** | **$5.87** |

That day the system ran at its normal size (2 tasks per service), apart from the first 17 minutes (scaling back in after the load test) and a few short pipeline deployments. Cost Explorer figures are estimates and Cost Explorer revises recent days; these are the figures as read on Dec 18 (line items are rounded, so they add up to $5.86).  The two NAT gateways are the largest single cost, which is the price of one gateway per Availability Zone.

## Screenshots

![CloudWatch dashboard: CPU](../screenshots/phase-2-build/01-dashboard-top.png)

![CloudWatch dashboard: connections, healthy tasks, requests](../screenshots/phase-2-build/02-dashboard-bottom.png)

![Auto scaling event: desired count set to 4](../screenshots/phase-2-build/04-scale-out-event.png)

![Self-healing: a stopped task replaced](../screenshots/phase-2-build/07-self-healing-tasks.png)

![Alarms](../screenshots/phase-2-build/05-alarms-1.png)

![One NAT gateway per Availability Zone](../screenshots/phase-2-build/14-nat-gateways.png)

![Load balancer path rules](../screenshots/phase-2-build/17-alb-listener-rules.png)

All images are listed in [the screenshots index](../screenshots/README.md). `AlarmLow` showing "In alarm" is normal while a service sits at its minimum of 2 tasks.

## What this phase does not cover

HTTPS and a custom domain, WAF, multi-AZ database failover, and automated deployments. Automated deployments are Phase 3.
