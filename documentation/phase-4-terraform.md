# Phase 4: Terraform rebuild

**Result:** the whole system is now code. 79 Terraform resources build the network, database, containers, load balancer, auto scaling, monitoring and a static front end, and `terraform destroy` removed all 79 in 4 min 52 s. The GitHub Actions pipeline then deployed to the Terraform-built stack in 3 min 58 s, with no change to the pipeline or its GitHub secret.

## What was built

Everything in Phase 2, written as Terraform in the [`terraform/`](../terraform) folder, plus two things the Phase 1 design promised but the console build left out: the free S3 and DynamoDB gateway endpoints, and the S3 static front end.

| File | What it defines | Resources |
|---|---|---|
| `network.tf`, `security.tf` | VPC, 6 subnets in 2 AZs, internet gateway, one NAT gateway per AZ, route tables, S3 and DynamoDB gateway endpoints, 4 security groups and their rules | 35 |
| `data.tf`, `iam.tf` | RDS MySQL (password managed by Secrets Manager), DynamoDB `shop-cart`, ECR repositories, task execution role, cart task role, GitHub OIDC provider and deploy role | 13 |
| `alb.tf`, `ecs.tf` | Application Load Balancer with `/product` and `/cart` rules, Cloud Map `shop.local`, ECS cluster, task definitions, services, log groups, auto scaling (min 2, max 4, CPU 50%) | 19 |
| `monitoring.tf` | SNS topic, email subscription, 3 alarms, CloudWatch dashboard | 6 |
| `frontend.tf`, `site/` | S3 website bucket and the page that calls both services | 6 |
| **Total** | `terraform state list` without data sources | **79** |

![Resource count: 79](../screenshots/phase-4-terraform/05-resource-count-79.png)

## Design choices

- **Same names as the console build.** The IAM roles keep their names (`shop-github-deploy-role` and the others), so the one GitHub secret, the role ARN, stayed valid and the pipeline needed no change.
- **The pipeline owns the running version.** The ECS services ignore changes to `task_definition` and `desired_count`, because GitHub Actions registers new task definition revisions and auto scaling changes the count. Without this, every `terraform apply` would undo a deployment.
- **Images before services.** The ECS services need an image to start, so the order was: ECR repositories, then `push-images.sh` (builds both images and pushes `:latest`), then the rest.
- **Nothing personal in the repository.** The alert email address is a variable with no default, passed with `TF_VAR_alert_email`. The load balancer address is written into the front end page by Terraform at apply time. The S3 bucket name gets a random suffix.
- **Same structure, same security groups.** The load balancer takes HTTP from the internet, the services take port 8080 only from the load balancer (and the product service also from the cart service), and MySQL takes connections only from the product service.

## Measured results

| Measurement | Result |
|---|---|
| Resources managed by Terraform | 79 |
| `terraform destroy`, all 79 resources | 4 min 52 s |
| GitHub Actions run on the Terraform-built stack (run #7, started by hand) | 3 min 58 s, both services green |
| `terraform plan` after an apply that was cut off by a lost connection | No changes (the infrastructure matched the code) |
| Billable resources left after destroy (NAT gateways, Elastic IPs, load balancers, RDS, ECS clusters, secrets, S3 buckets) | 0 of 7 checked |

![No changes after the interrupted apply](../screenshots/phase-4-terraform/04-terraform-no-changes.png)

![Destroy complete: 79 destroyed in 4 min 52 s](../screenshots/phase-4-terraform/06-destroy-complete.png)

The pipeline run on the Terraform-built stack sits inside the range measured in Phase 3 (3 min 43 s to 4 min 01 s).

![Pipeline run on the Terraform-built stack](../screenshots/phase-4-terraform/03-pipeline-run-7.png)

Two later pipeline runs (#8 and #9, 8 min 9 s and 7 min 24 s) were slower because two pushes in a row, one per app file, started two deployments that overlapped. Both succeeded. They are not used as the pipeline time.

## The front end

A static page on S3 lists the products from the product service (RDS MySQL) and adds items to the cart service (DynamoDB). To let a browser on another address call the services, both apps now send CORS headers, which the pipeline deployed like any other change.

![The S3 front end: products from RDS, cart item stored in DynamoDB](../screenshots/phase-4-terraform/01-shop-frontend.png)

![GET /product through the load balancer](../screenshots/phase-4-terraform/02-product-api.png)

## Problems and how they were fixed

- **The database subnet group already existed.** The first apply stopped with `DBSubnetGroupAlreadyExists`: the console build had left a subnet group with the same name behind after the database and the VPC were deleted. I deleted that empty leftover with one CLI command and ran apply again. Terraform created only what was missing.
- **CloudShell ran out of disk.** The home folder is about 1 GB and an older project's Terraform provider cache used 777 MB. Deleting that cache freed the space.
- **A lost connection cut an apply in half.** Terraform kept the state it had written, and a fresh `terraform plan` reported "No changes", so nothing had to be repaired.

## Trade-offs

| Decision | Why | What it costs |
|---|---|---|
| Terraform state stays in CloudShell, no remote backend | One person, one environment, no extra bucket or lock table to run | The state is lost if the CloudShell home folder is deleted, and two people could not safely apply at once |
| S3 website is public and HTTP only | Simple for a demo with public product data | No encryption in transit. A real site would put CloudFront and HTTPS in front |
| The APIs allow any origin (`*`) | The front end address is created at apply time, so it is not known when the images are built | Any website could call the read endpoints from a browser. A real system would allow only the front end's address |

## Running it again

```
export TF_VAR_alert_email="you@example.com"
cd terraform
terraform init
terraform apply -target=aws_ecr_repository.svc   # repositories first
bash push-images.sh                              # images before the services
terraform apply
terraform output frontend_url
```

When finished: `terraform destroy`. The system costs money only while it is up (about $0.20 per hour, see the main README).
