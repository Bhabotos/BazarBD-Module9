# BazarBD: The Eid Sale Night

**A highly available, auto-scaling AWS backend for a 3-tier web application: Golden AMI, Application Load Balancer, Auto Scaling Group and Terraform.**

Module 9 assignment project, built in `ap-south-1` (Mumbai). This README describes what was actually built and tested, what is blocked, and what is still planned. Evidence lives under [`docs/`](docs/).

| | |
|---|---|
| Region | ap-south-1 |
| Infrastructure as code | Terraform (AWS provider ~> 6.0) |
| Scaling | Auto Scaling Group, min 2 / max 6, CPU target tracking at 50% |
| Status | Core stack deployed and tested; CI/CD (Tasks 6-8) blocked, see [section 13](#13-cicd-implementation-status) |

## Table of contents
1. [Project overview](#1-project-overview)
2. [Project objectives](#2-project-objectives)
3. [Technology stack](#3-technology-stack)
4. [AWS 3-tier architecture](#4-aws-3-tier-architecture)
5. [Architecture diagram](#5-architecture-diagram)
6. [Infrastructure components](#6-infrastructure-components)
7. [Auto scaling and self-healing](#7-auto-scaling-and-self-healing)
8. [Load testing and scaling results](#8-load-testing-and-scaling-results)
9. [CloudWatch monitoring](#9-cloudwatch-monitoring)
10. [AWS implementation evidence](#10-aws-implementation-evidence)
11. [Database outage and recovery](#11-database-outage-and-recovery)
12. [Terraform validation and plan](#12-terraform-validation-and-plan)
13. [CI/CD implementation status](#13-cicd-implementation-status)
14. [Assignment task completion matrix](#14-assignment-task-completion-matrix)
15. [Project documentation and reports](#15-project-documentation-and-reports)
16. [AWS cleanup considerations](#16-aws-cleanup-considerations)
17. [Lessons learned](#17-lessons-learned)

## 1. Project overview
BazarBD is a Dhaka-based online shop. On Eid sale night its single backend server hit 100% CPU and stopped answering. This project turns that single server into a system that adds servers when load rises, removes them when it falls, and replaces a failed server without a person.

The application is an AWS-hosted 3-tier design:
- **Application layer:** a Node.js (Express) REST API in [`backend/`](backend/) running on EC2 instances in private subnets, reached only through the load balancer. This repository covers the application and database tiers; the Module 4 frontend is not included here.
- **Database layer:** MySQL 8.4 on a separate EC2 instance in a private database subnet.
- **Application Load Balancer** in public subnets, forwarding to a target group with an `/api/health` check.
- **Auto Scaling Group** across two Availability Zones, built from a **Launch Template** that uses a **Golden AMI** (no secrets baked in).
- **CloudWatch** alarms drive the scaling and are used to observe it.
- **Terraform** provisions the network, load balancer, scaling group, database host and Golden AMI.

## 2. Project objectives
- Draw the architecture (Task 1).
- Bake a secret-free Golden AMI and test an instance from it (Task 2).
- Run the backend from a Launch Template in an ASG behind the ALB with CPU target tracking (Task 3).
- Prove self-healing (Task 4).
- Load test and observe scale-out and scale-in (Task 5).
- Deliver code through CodePipeline and CodeDeploy, prove zero downtime and new-instance deployment (Tasks 6-8).
- Keep the infrastructure in Terraform (Task 9).

## 3. Technology stack
Each item was checked against the files in this repository.

| Area | Technology | Where it is used |
|---|---|---|
| Cloud | AWS: VPC, EC2, ALB, Auto Scaling, Launch Templates, AMI/EBS, NAT Gateway, S3, Systems Manager Parameter Store, IAM, CloudWatch | `terraform/`, `scripts/` |
| Infrastructure as code | Terraform >= 1.5, AWS provider ~> 6.0 | `terraform/` |
| Operating system | Ubuntu 24.04 LTS | `terraform/database.tf`, `scripts/bake-golden-ami.sh` |
| Application | Node.js 24, Express 5, mysql2, dotenv | `backend/` |
| Database | MySQL 8.4 LTS on EC2 (not RDS) | `scripts/database-setup.sh`, `database/schema.sql` |
| Load testing | k6 | `load-test/load-test.js` |
| Deployment (prepared, not run) | AWS CodeDeploy appspec and lifecycle scripts, CodePipeline in Terraform | `appspec.yml`, `deploy/`, `terraform/codedeploy.tf`, `terraform/codepipeline.tf` |
| Source control | Git and GitHub | this repository |
| Documentation tooling | Python (matplotlib, reportlab) | `docs/generate_architecture.py`, `docs/build_final_pdf.py` |

Not used in this repository: Nginx, Docker.

## 4. AWS 3-tier architecture

| Tier | Subnets | What runs there |
|---|---|---|
| Public (edge) | `10.0.1.0/24` (1a), `10.0.2.0/24` (1b) | Application Load Balancer, NAT Gateway, Internet Gateway route |
| Application (private) | `10.0.11.0/24` (1a), `10.0.12.0/24` (1b) | Backend ASG instances (Node.js, port 3000) |
| Database (private) | `10.0.21.0/24` (1a), `10.0.22.0/24` (1b, unused) | MySQL 8.4 on one EC2 instance (port 3306) |

Traffic path: Internet -> ALB (HTTP 80) -> target group `bazarbd-backend-tg` -> backend EC2 (3000) -> MySQL (3306).
Security groups allow: internet to ALB on 80 only; ALB to backend on 3000 only; backend to database on 3306 only.

## 5. Architecture diagram
![BazarBD architecture](docs/architecture.png)

Solid boxes are deployed. The dashed purple CI/CD path (GitHub, CodePipeline, CodeDeploy) is labelled "planned": it is written in Terraform but was not applied.

## 6. Infrastructure components

| Component | Configuration |
|---|---|
| VPC | `10.0.0.0/16`, 6 subnets in 2 AZs, Internet Gateway, one NAT Gateway |
| Load balancer | `bazarbd-alb`, HTTP :80 listener; target group `bazarbd-backend-tg`, port 3000, health check `/api/health` (success code 200, interval 30 s, healthy 2, unhealthy 3, timeout 5 s) |
| Golden AMI | `BazarBD-Golden-AMI-v1` (`ami-091252418b89d269b`): Ubuntu 24.04, Node.js 24, AWS CLI v2, CodeDeploy agent, application v1. Built from a clean builder instance; contains no database host or password |
| Launch Template | version 5, Golden AMI, `t3.micro`, IMDSv2 required, encrypted gp3 volume, IAM instance profile. User-data (`scripts/backend-boot.sh`) reads the DB password from SSM Parameter Store at boot |
| Auto Scaling Group | `BazarBD-Backend-ASG`, min 2 / desired 2 / max 6, two private subnets, ELB health checks with a 900 s grace period, 1-minute group metrics |
| Scaling policy | `BazarBD-CPU-Target-Tracking`, average CPU target 50% |
| Database | `BazarBD-Database-EC2`, `t3.micro` (1 GiB RAM), MySQL 8.4, private subnet |
| Secrets | DB password only in SSM Parameter Store and in the instance's `/etc/bazarbd/backend.env` (mode 0640) |

Created outside Terraform and reused: IAM role and instance profile `BazarBD-EC2-Role`, the S3 bucket that holds the application zip, and the SSM parameter. See [section 16](#16-aws-cleanup-considerations).

## 7. Auto scaling and self-healing
- The backend ASG keeps at least two instances, one per Availability Zone, and registers them with the target group.
- With ELB health checks enabled, an instance that fails `/api/health` is replaced automatically.
- **Self-healing test (2026-12-11 10:41):** one instance was terminated on purpose. The ASG launched a replacement within about a minute, and it was `healthy` in the target group after 169 seconds. **One ALB sample returned no response at 12 seconds** after the termination (a brief interruption); all later samples returned HTTP 200. Log: [`docs/evidence/task4-self-healing.txt`](docs/evidence/task4-self-healing.txt).
- A test instance launched from the Golden AMI reached healthy about one minute after launch.

## 8. Load testing and scaling results

### Historical test results (2026-12-10 and 2026-12-11)
**k6 against `/api/health`** (script: [`load-test/load-test.js`](load-test/load-test.js), options set per run on the command line):

| Run | Duration | Requests | Failed requests | p95 latency |
|---|---|---|---|---|
| 1 VU (smoke) | 30 s | 29 | 0% | 70.49 ms |
| 10 VUs | 2 min | 1,143 | 0% | 130.83 ms |
| 25 VUs | 3 min | 4,285 | 0% | 107.07 ms |
| 50 VUs | 5 min | 14,305 | 0% | 95.11 ms |

These runs proved capacity but never pushed CPU over the 50% target, so they did not trigger scaling.

**Controlled scale-out and scale-in** (2026-12-11). Load was a bounded CPU workload started over SSM on the two instances (not k6), with no infrastructure change. Every step below is recorded in the ASG activity history with the alarm named as the cause:

| Phase | Desired capacity | Trigger |
|---|---|---|
| Scale-out | 2 -> 3 -> 4 -> 6 (maximum) | `AlarmHigh` (CPU > 50%) |
| Scale-in | 6 -> 5 -> 4 -> 3 -> 2, about 16 minutes after the load ended | `AlarmLow` (CPU < 35%) |

The scale-in happened after live monitoring had been stopped, so it is documented from the AWS activity history and alarm history rather than from the live capture. Details: [`docs/evidence/task5-scale-out.txt`](docs/evidence/task5-scale-out.txt).

### Current live state (checked 2026-12-11 13:14, may change)
| Item | Value |
|---|---|
| ASG | desired 2, **2 InService**, one in ap-south-1a and one in ap-south-1b |
| Target group | **2 healthy targets** |
| ALB `/api/health` | HTTP 200, `database: connected` |

## 9. CloudWatch monitoring
- **Alarms (created by target tracking):** `AlarmHigh` fires when CPU is above 50% for 3 datapoints within 3 minutes; `AlarmLow` fires when CPU is below 35% for 15 datapoints within 15 minutes.
- **ASG group metrics:** `GroupDesiredCapacity`, `GroupInServiceInstances`, `GroupTotalInstances` at 1-minute granularity.
- **EC2 metrics** are basic (5-minute) monitoring, so scaling reacts a few minutes after the load changes.
- **Gap:** there are no memory alarms and no alarms on unhealthy targets or ALB 5xx, which is why the database outage in [section 11](#11-database-outage-and-recovery) went unnoticed until checked by hand.

![AlarmHigh graph](docs/screenshots/redacted/T5-08-cloudwatch-alarmhigh-graph.jpg)

*`AlarmHigh` threshold line at 50% and the CPU spike produced by the controlled workload.*

![AlarmLow graph](docs/screenshots/redacted/T5-10-cloudwatch-alarmlow-graph.jpg)

*`AlarmLow` threshold at 35% for 15 datapoints; the same spike, with the alarm in the "In alarm" state once load had ended.*

## 10. AWS implementation evidence
Console screenshots below have the account ID and IAM user name blacked out. Originals are not published.

### Task 2: Golden AMI
![Golden AMI available](docs/screenshots/redacted/T2-02-golden-ami-status-available.jpg)

*`BazarBD-Golden-AMI-v1` is in the **Available** state, created 2026/12/11 10:27 (GMT+6).*

### Task 3: Launch Template, Auto Scaling Group and target group
![Launch Template version 5](docs/screenshots/redacted/task3-launch-template-v5-golden-ami-redacted.png)

*Launch Template version 5 uses AMI `ami-091252418b89d269b`, the Golden AMI.*

![ASG health check configuration](docs/screenshots/redacted/task3-asg-health-check-configuration-redacted.png)

*The ASG spans ap-south-1a and ap-south-1b and has health checks "EC2, ELB" with a 900 second grace period.*

![ASG attached target group](docs/screenshots/redacted/task3-asg-attached-target-group-redacted.png)

*The ASG is attached to the load balancer target group `bazarbd-backend-tg`.*

![Healthy targets across two AZs](docs/screenshots/redacted/T3-05-target-group-registered-targets.jpg)

*Two registered targets, one in ap-south-1b and one in ap-south-1a, both **Healthy**.*

### Task 4: Self-healing
![Self-healing activity history](docs/screenshots/redacted/T4-01-self-healing-activity.jpg)

*Activity history: the terminated instance is detected as stopped and a replacement is launched "in response to an unhealthy instance needing to be replaced".*

### Task 5: Scale-out and scale-in
![Scale-out activity](docs/screenshots/redacted/T5-01-scale-out-activity.jpg)

*Launches caused by the `AlarmHigh` alarm triggering the target tracking policy: 2 to 3, 3 to 4 and 4 to 6.*

![Scale-in activity](docs/screenshots/redacted/T5-03-scale-in-activity-3to2-4to3-5to4.jpg)

*Terminations caused by `AlarmLow`: 5 to 4, 4 to 3 and 3 to 2. The 6 to 5 step is in [`T5-04`](docs/screenshots/redacted/T5-04-scale-in-activity-6to5.jpg).*

### Task 9: Terraform
![Terraform plan result](docs/screenshots/redacted/T9-terraform-plan.png)

*End of `terraform plan`: "Plan: 12 to add, 0 to change, 0 to destroy." plus Terraform's note that no `-out` file was saved, so nothing was applied. The screenshot shows the plan only; the `fmt -check` and `validate` results are in the text log [`docs/evidence/t9-terraform-validate-plan.txt`](docs/evidence/t9-terraform-validate-plan.txt) and summarised in [section 12](#12-terraform-validation-and-plan).*

### Screenshot gallery
Browse the folder: [`docs/screenshots/redacted/`](docs/screenshots/redacted/). Full index with what each image proves and what is missing: [`SCREENSHOT-INDEX.md`](docs/screenshots/SCREENSHOT-INDEX.md).

| Task | Evidence files |
|---|---|
| [T2 Golden AMI Evidence](docs/screenshots/SCREENSHOT-INDEX.md) | [AMI ID and name](docs/screenshots/redacted/T2-01-golden-ami-id-name.jpg), [AMI available](docs/screenshots/redacted/T2-02-golden-ami-status-available.jpg), [test log](docs/evidence/task2-golden-ami-test.txt) |
| [T3 Auto Scaling Evidence](docs/screenshots/SCREENSHOT-INDEX.md) | [capacity](docs/screenshots/redacted/T3-01-asg-capacity-overview.jpg), [min/desired/max](docs/screenshots/redacted/T3-02-asg-desired-min-max.jpg), [instances](docs/screenshots/redacted/T3-03-asg-inservice-instances.jpg), [target group health](docs/screenshots/redacted/T3-04-target-group-health-summary.jpg), [targets](docs/screenshots/redacted/T3-05-target-group-registered-targets.jpg), [target group health check settings](docs/screenshots/redacted/task3-target-group-health-check-config-redacted.png), [CLI facts](docs/evidence/t3-launch-template-asg-cli.txt) |
| [T4 Self-Healing Evidence](docs/screenshots/SCREENSHOT-INDEX.md) | [activity](docs/screenshots/redacted/T4-01-self-healing-activity.jpg), [timestamps](docs/screenshots/redacted/T4-02-self-healing-timestamps.jpg), [timeline log](docs/evidence/task4-self-healing.txt) |
| [T5 Load Testing and Scaling Evidence](docs/screenshots/SCREENSHOT-INDEX.md) | [scale-out](docs/screenshots/redacted/T5-01-scale-out-activity.jpg), [scale-out times](docs/screenshots/redacted/T5-02-scale-out-timestamps.jpg), [scale-in 5->4, 4->3, 3->2](docs/screenshots/redacted/T5-03-scale-in-activity-3to2-4to3-5to4.jpg), [scale-in 6->5](docs/screenshots/redacted/T5-04-scale-in-activity-6to5.jpg), [alarms](docs/screenshots/redacted/T5-07-cloudwatch-alarms-list.jpg), [AlarmHigh timeline](docs/screenshots/redacted/T5-09-cloudwatch-alarmhigh-state-timeline.jpg), [AlarmLow timeline](docs/screenshots/redacted/T5-11-cloudwatch-alarmlow-state-timeline.jpg), [k6 50 VUs](docs/screenshots/part-c/task-5-k6-50-vus.png), [scale log](docs/evidence/task5-scale-out.txt) |
| [T9 Terraform Evidence](docs/evidence/t9-terraform-validate-plan.txt) | [plan screenshot](docs/screenshots/redacted/T9-terraform-plan.png), [fmt/validate/plan log](docs/evidence/t9-terraform-validate-plan.txt) |

## 11. Database outage and recovery
On 2026-12-11 the database host ran out of memory, MySQL was killed repeatedly and the application returned HTTP 503 for about 25 minutes (observed 12:32 to 12:57).

**Confirmed (observed):**
- The database EC2 (`t3.micro`, 1 GiB RAM) went to about 100% CPU with heavy disk reads from about 12:21.
- The kernel log shows the Linux OOM killer killing `mysqld` four times. Port 3306 refused connections and the ALB `/api/health` returned HTTP 503.
- An EBS snapshot (`snap-0a931feb4b1c9dcd0`) of the database volume was created and verified, then the database EC2 was **rebooted** (12:56:26). No other change was made.
- MySQL recovered by itself and listened on 3306 again. The ALB returned **HTTP 200**, the target group returned to **2/2 healthy**, the ASG had **2 InService** across two AZs and database CPU fell to about 1.07%.

**Probable cause (not conclusively proven):** memory pressure during Ubuntu's automatic `unattended-upgrade`. The first OOM event was triggered by `localedef`, a tool used in package upgrades, one minute after the daily upgrade started, on a 1 GiB host where `mysqld` already used about 440 MB. I could not capture a per-process memory table, so this is the best-supported explanation, not a certainty.

**Remaining risk:** the host still has little free memory (about 173 MB available) and the next automatic upgrade is scheduled for 2026-12-12 06:42 UTC. Nothing was changed to prevent a repeat.

Full record: [`docs/evidence/db-outage-recovery-2026-12-11.txt`](docs/evidence/db-outage-recovery-2026-12-11.txt).

## 12. Terraform validation and plan
Checked on 2026-12-11 (no apply was run):

```text
terraform fmt -check -recursive   -> exit code 0
terraform validate                -> Success! The configuration is valid.
terraform plan                    -> Plan: 12 to add, 0 to change, 0 to destroy.
```

- The 12 additions are only the CI/CD resources (CodeDeploy application and deployment group, CodePipeline, GitHub connection, two IAM roles, two role policies, a policy attachment, and the pipeline S3 bucket with its public-access block and encryption). Nothing that exists is updated, replaced or destroyed.
- The core stack is applied (32 entries in state). Safety settings: the ASG ignores `desired_capacity` (target tracking owns it) and the database host ignores AMI changes.
- **The plan was not applied.** Evidence: the terminal screenshot [`T9-terraform-plan.png`](docs/screenshots/redacted/T9-terraform-plan.png) (plan result) and the text log [`t9-terraform-validate-plan.txt`](docs/evidence/t9-terraform-validate-plan.txt) (`fmt -check`, `validate` and `plan` output).

## 13. CI/CD implementation status
**No working CI/CD pipeline exists.** The files are written and validate, but they were never run on AWS.

| Task | Status | Reason |
|---|---|---|
| T6 CodePipeline and CodeDeploy | **Blocked** | CodeDeploy returns `SubscriptionRequiredException` (the service is not activated for the AWS account); CodePipeline returns `AccessDeniedException` (no IAM permission). Re-checked 2026-12-11. Details: [`docs/codedeploy-access-check.md`](docs/codedeploy-access-check.md) |
| T7 Zero-downtime v1 to v2 | **Not tested** | Depends on T6. `/api/version` exists in the repository, but the running instances use the older artifact (HTTP 404) |
| T8 New instance gets latest revision | **Not tested** | Depends on T6 |
| T9 Terraform | **Validation and plan completed; apply not executed** | See [section 12](#12-terraform-validation-and-plan) |

Prepared but unused: [`appspec.yml`](appspec.yml), the five lifecycle scripts in [`deploy/`](deploy/), [`terraform/codedeploy.tf`](terraform/codedeploy.tf) and [`terraform/codepipeline.tf`](terraform/codepipeline.tf).

## 14. Assignment task completion matrix
Official marks are from the assignment guide; this is a status table, not a grade.

| Item | Marks | Status | Evidence |
|---|---|---|---|
| Part A: 5 conceptual questions | 15 | Completed | [Part A/B PDF](docs/part-A-B%20answer/Module_9_Part_A_B.pdf) |
| Part B: 7 scenario questions | 25 | Completed | [Part A/B PDF](docs/part-A-B%20answer/Module_9_Part_A_B.pdf) |
| T1 Architecture diagram | 5 | Completed | [diagram](docs/architecture.png) |
| T2 Golden AMI and test instance | 5 | Completed | [screenshots](docs/screenshots/redacted/T2-02-golden-ami-status-available.jpg), [test log](docs/evidence/task2-golden-ami-test.txt) |
| T3 Launch Template, ASG, target group, target tracking | 10 | Completed | [section 10](#10-aws-implementation-evidence) |
| T4 Self-healing | 5 | Completed (one failed health sample recorded) | [log](docs/evidence/task4-self-healing.txt) |
| T5 Load test and scaling | 5 | Completed (scale-out and scale-in recorded) | [log](docs/evidence/task5-scale-out.txt) |
| T6 CodePipeline and CodeDeploy | 10 | **Blocked** | [analysis](docs/codedeploy-access-check.md) |
| T7 Zero-downtime deployment | 5 | **Not tested** | depends on T6 |
| T8 New instance gets latest revision | 5 | **Not tested** | depends on T6 |
| T9 Terraform | 5 | fmt, validate and plan completed; **apply not executed** | [plan screenshot](docs/screenshots/redacted/T9-terraform-plan.png), [log](docs/evidence/t9-terraform-validate-plan.txt) |
| Final reflection (150-200 words) | 5 | Completed (169 words) | [final report](docs/Final_Submission_Report.pdf) |
| Cleanup evidence | n/a | Not done yet | [inventory](docs/cleanup-inventory.md) |

## 15. Project documentation and reports

| Document | Link |
|---|---|
| Part A and Part B answers (PDF) | [`Module_9_Part_A_B.pdf`](docs/part-A-B%20answer/Module_9_Part_A_B.pdf) |
| Final submission report (PDF) | [`Final_Submission_Report.pdf`](docs/Final_Submission_Report.pdf) |
| Final submission report (Markdown) | [`Final_Submission_Report.md`](docs/Final_Submission_Report.md) |
| Detailed technical report | [`report.md`](docs/report.md) |
| Screenshot index | [`SCREENSHOT-INDEX.md`](docs/screenshots/SCREENSHOT-INDEX.md) |
| Evidence checklist | [`evidence-checklist.md`](docs/evidence-checklist.md) |
| Cleanup inventory | [`cleanup-inventory.md`](docs/cleanup-inventory.md) |
| CodeDeploy access analysis | [`codedeploy-access-check.md`](docs/codedeploy-access-check.md) |
| Database outage record | [`db-outage-recovery-2026-12-11.txt`](docs/evidence/db-outage-recovery-2026-12-11.txt) |

### Repository layout
```text
terraform/      VPC, ALB, target group, ASG, launch template, Golden AMI, scaling policy, database, CodeDeploy, CodePipeline
scripts/        bake-golden-ami.sh (AMI builder), backend-boot.sh (launch template user-data), database-setup.sh
backend/        Express + MySQL API: GET /api/health, GET /api/version, GET|POST|DELETE /api/tasks
database/       schema.sql
appspec.yml     CodeDeploy application spec (prepared, not run)
deploy/         CodeDeploy lifecycle hooks (prepared, not run)
load-test/      k6 script
docs/           reports, diagram, evidence, redacted screenshots, cleanup inventory
```

### Run it with Terraform
Prerequisites: Terraform >= 1.5, AWS CLI, the `terraform` AWS profile with rights in ap-south-1, the SSM SecureString `/bazarbd/prod/db_password`, the IAM role and instance profile `BazarBD-EC2-Role`, and the S3 bucket with `releases/backend-deployment.zip`. These three are created outside Terraform.

```powershell
cd terraform
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan                  # review before any apply
```
The Golden AMI needs the builder instance to finish `scripts/bake-golden-ami.sh` before the image is created; on a first run apply `-target=aws_instance.golden_builder`, wait, then apply the rest.

### Load test
```powershell
k6 run -e BASE_URL=http://<alb_dns_name> --vus 50 --duration 5m load-test/load-test.js
```

## 16. AWS cleanup considerations
Full inventory and commands: [`docs/cleanup-inventory.md`](docs/cleanup-inventory.md). Nothing has been deleted yet.

| Category | Resources |
|---|---|
| Removed by `terraform destroy` (31 resources in the reviewed destroy plan) | VPC and subnets, route tables, security groups, ALB and target group, NAT Gateway and its Elastic IP, ASG, policy, Launch Template, database instance, AMI builder instance, Golden AMI and its snapshot, one IAM inline policy |
| **Manual, not removed by Terraform** | IAM role and instance profile `BazarBD-EC2-Role`, S3 deployment bucket, SSM parameter `/bazarbd/prod/db_password`, EBS snapshot `snap-0a931feb4b1c9dcd0` (database recovery backup) |
| To verify after the destroy | Two untagged Elastic IPs attached to the ALB's network interfaces. Do not assume they disappear with the ALB |
| Do not touch | other projects' S3 buckets, the `devops-lab-high-cpu` alarm, the default VPC |

## 17. Lessons learned
- **Do not bake secrets into an image.** The running instance held the database password in its environment file, so I built the AMI from a clean builder and fetch the password from SSM at boot.
- **Terraform drift is real.** Manually enabled metrics and autoscaling-changed capacity both appeared as plan differences; `ignore_changes` on `desired_capacity` prevents a plan from fighting the scaler.
- **Record evidence while it happens.** I stopped watching the scale-in five minutes too early and had to recover it from the activity history afterwards.
- **A single database is still a single point of failure.** The backend self-healed perfectly but could not fix a dead database; a bigger instance, a managed or replicated database, and backups are the real fix.
- **Monitor the right signals.** Scaling watched backend CPU only; memory, unhealthy targets and ALB 5xx need alarms.
- **Diagnose before acting.** The outage was identified from read-only checks, and the recovery was a snapshot first, then a single reboot.
- **State what is blocked.** CodeDeploy is not activated on the account, so Tasks 6-8 are documented as blocked instead of being presented as done.

## Secrets and repository hygiene
No credentials, Terraform state, plans or `.env` files are committed (`.gitignore` excludes them). Console screenshots are published only in their redacted form. The database password exists only in SSM Parameter Store and in `/etc/bazarbd/backend.env` on running instances.
