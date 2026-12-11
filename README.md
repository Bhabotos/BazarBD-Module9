# BazarBD: The Eid Sale Night (Module 9)

A highly available, auto-scaling backend for a 3-tier To-Do/shop API on AWS (ap-south-1), with a Golden AMI, an ALB, an Auto Scaling Group with target tracking, and a CodePipeline/CodeDeploy delivery path. Everything is defined in Terraform.

![Architecture](docs/architecture.png)

## Status

| Task | Status |
|---|---|
| 1 Architecture diagram | Done |
| 2 Golden AMI + test instance | Done |
| 3 Launch Template, ASG, ALB target group, target tracking | Done |
| 4 Self-healing proof | Done |
| 5 k6 load test + CloudWatch evidence | k6 runs done; controlled load scaled the ASG 2 -> 3 -> 4 -> 6 (max). **Scale-in was not observed** |
| 6 CodePipeline + CodeDeploy | Code ready and validated, **not applied**: CodeDeploy is not activated on the AWS account (see `docs/codedeploy-access-check.md`) |
| 7 Zero-downtime v1 -> v2 | Blocked by Task 6 |
| 8 New instances get the latest revision | Blocked by Task 6 |
| 9 Terraform | Core stack applied; CI/CD (12 resources) planned |

The ASG's `desired_capacity` is ignored by Terraform on purpose (target tracking owns it), so it may differ from the configured 2 after a load event.

Full details and evidence: [`docs/report.md`](docs/report.md), [`docs/evidence-checklist.md`](docs/evidence-checklist.md).

## Repository layout

```
terraform/      VPC, ALB, TG, ASG, launch template, Golden AMI, scaling policy, DB, CodeDeploy, CodePipeline
scripts/        bake-golden-ami.sh (AMI builder), backend-boot.sh (launch-template user-data), database-setup.sh (DB instance user-data)
backend/        Express + MySQL API (GET /api/health, GET /api/version, GET|POST|DELETE /api/tasks)
database/       schema.sql
appspec.yml     CodeDeploy application spec (revision root)
deploy/         CodeDeploy lifecycle hooks (stop, before_install, after_install, start, validate)
load-test/      k6 script
docs/           report, diagram, evidence, screenshots, cleanup inventory
```

## How the design works
- **Golden AMI** (`BazarBD-Golden-AMI-v1`): Ubuntu 24.04 + Node.js 24 + AWS CLI v2 + CodeDeploy agent + app v1 and dependencies. It is baked from a clean builder instance and contains **no secrets**: no DB host, no password, no `backend.env`.
- **Launch template user-data** (`scripts/backend-boot.sh`) receives the DB private IP from Terraform, reads the DB password from SSM Parameter Store through the instance role, writes `/etc/bazarbd/backend.env` (mode 0640) and starts the service. A test instance reached healthy about 1 minute after launch (the previous install-everything user-data needed a 900 s health-check grace period; its boot time was not measured).
- **ASG**: min 2, desired 2, max 6, ELB health checks, spread over two private subnets. **Target tracking** keeps average CPU near 50%.
- **Security groups**: internet -> ALB :80; ALB -> backend :3000 only; backend -> DB :3306 only. IMDSv2 required, encrypted gp3 volumes.
- **CI/CD design**: GitHub (CodeConnections) -> CodePipeline -> CodeDeploy in-place, one-at-a-time, with ALB traffic control, attached to the existing ASG. Attaching the ASG gives new instances a launch hook so they receive the latest successful revision. No CodeBuild stage is needed because `npm ci` runs on the instance in `AfterInstall`.

## Run it with Terraform
Prerequisites: Terraform >= 1.5, AWS CLI, AWS profile `terraform` with rights in ap-south-1, the SSM SecureString `/bazarbd/prod/db_password`, the IAM role/instance profile `BazarBD-EC2-Role` and the S3 bucket `bazarbd-deployment-<ACCOUNT_ID>-ap-south-1` with `releases/backend-deployment.zip` (these three are created outside Terraform; see `docs/cleanup-inventory.md`).

```powershell
cd terraform
terraform init
terraform fmt -recursive
terraform validate
terraform plan -out=bazarbd.tfplan   # review: no destroys/replacements expected
terraform apply bazarbd.tfplan
terraform output alb_dns_name
curl http://<alb_dns_name>/api/health
```
Two-step AMI note: the builder instance must finish `scripts/bake-golden-ami.sh` (`/var/lib/bazarbd-bake-complete` exists) before `aws_ami_from_instance` snapshots it; on a first run apply `-target=aws_instance.golden_builder`, wait, then apply the rest.

CI/CD (only after CodeDeploy is enabled and the policy in `docs/terraform-user-cicd-policy.json` is attached): apply the CodeDeploy/CodePipeline resources, then authorise the pending GitHub connection once in the console (Developer Tools -> Settings -> Connections).

## Load test
```powershell
k6 run -e BASE_URL=http://<alb_dns_name> load-test/load-test.js
```

## Cleanup
See [`docs/cleanup-inventory.md`](docs/cleanup-inventory.md). In short: back up state, `terraform plan -destroy`, review, `terraform destroy`, then delete the manually created IAM role/profile, S3 bucket and SSM parameter, and run the verification commands in that file.

## Secrets
No credentials, state files, plans or `.env` files are in this repository (`.gitignore` excludes them). The DB password lives only in SSM Parameter Store and in `/etc/bazarbd/backend.env` on running instances.
