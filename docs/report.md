# Module 9 Report: BazarBD, The Eid Sale Night

Region ap-south-1, AWS account <ACCOUNT_ID>, work date 2026-12-10 to 2026-12-11.
Every result below comes from a real command run during this project; the raw output is in `docs/evidence/` and `docs/screenshots/part-c/`. Where something was not done or not proven, it says so.

## 1. Summary

| Part / Task | Status | Evidence |
|---|---|---|
| Part A (5 questions) | Answered (section 3) | this report |
| Part B (Q6-Q12) | Answered (section 4) | this report |
| Task 1 Architecture diagram | **Done** | `docs/architecture.png` |
| Task 2 Golden AMI + test instance | **Done** | `docs/evidence/task2-golden-ami-test.txt` |
| Task 3 Launch Template, ASG, Target Group, target tracking | **Done** | AWS CLI outputs, `docs/screenshots/part-c/` |
| Task 4 Self-healing | **Done**, with one failed health sample (see 5.4) | `docs/evidence/task4-self-healing.txt` |
| Task 5 Load test + CloudWatch | **Scale-out done (2 -> 3 -> 4 -> 6). Scale-in NOT observed.** | `docs/evidence/task5-scale-out.txt`, k6 screenshots |
| Task 6 CodePipeline + CodeDeploy | **Blocked**: CodeDeploy is not activated on the AWS account. Code is written and validated, not applied. | `appspec.yml`, `deploy/`, `terraform/codedeploy.tf`, `terraform/codepipeline.tf` |
| Task 7 Zero-downtime v1 -> v2 | **Blocked / pending** (needs Task 6). Only the `/api/version` endpoint exists. | `backend/server.js` |
| Task 8 New instances get the latest revision | **Blocked / pending** (needs Task 6) | none |
| Task 9 Terraform | **Partly done**: core stack applied and clean; CI/CD resources planned (12 to add), not applied | `terraform/`, section 6.4 |
| Final reflection | Done (section 8) | this report |
| Destroy + "all resources deleted" screenshot | **Not yet done** (needs explicit approval) | pending |

## 2. Environment and design

- Existing stack reused, not rebuilt: VPC `10.0.0.0/16`, 2 public + 2 app-private + 2 DB-private subnets, NAT gateway, ALB `bazarbd-alb`, target group `bazarbd-backend-tg` (health check `/api/health`, matcher 200), `BazarBD-Backend-ASG`, MySQL 8.4 on EC2 in a private DB subnet.
- Added in this module: Golden AMI, launch template v5 with a short boot script, ASG metrics collection, `/api/version`, CodeDeploy files, documentation.
- DB password lives only in SSM Parameter Store (`/bazarbd/prod/db_password`). It is read at boot by the instance role and written to `/etc/bazarbd/backend.env` (mode 0640).

![Architecture](architecture.png)

## 3. Part A: Understand the Story (answers from the draft, reviewed)

**1. Post-mortem of Eid night.** BazarBD was running its backend on only one EC2 instance. When the Eid sale started, the number of users increased very quickly and the server could not handle all the requests. Its CPU reached 100%, and later the instance stopped responding. This is a Single Point of Failure because the whole service depended on one server. If an Auto Scaling Group had been configured, it could have launched more instances when demand increased. If the original instance became unhealthy, the ASG could replace it. The ALB would send new requests only to healthy registered instances.

**2. Why not just keep extra servers running all year?** Keeping many EC2 instances running all year would cost BazarBD money even when only a few customers were using the website. Auto Scaling is a better option because it can keep a small number of servers running during normal hours and add more when traffic increases. When the sale is over and traffic goes down, it can remove the extra instances. This helps control the bill without keeping the website dependent on one server. We still need a minimum number of instances so the service can remain available if one instance fails.

**3. AMI vs Launch Template.** I think of an AMI as a prepared computer image. It contains the operating system and the software or application files that were installed before the image was created. A Launch Template is more like the instruction sheet for starting a new EC2 instance. It tells AWS which AMI to use, what instance type to launch, which security groups and IAM role to attach, and what storage or user data is needed. So, the AMI provides the starting image, while the Launch Template describes how to launch the server.

**4. Two doctors, one patient: health checks.** An EC2 health check mainly tells us whether the EC2 instance and its system status are healthy. An ELB health check goes further and checks whether the application can respond to a request on a configured port and path. For example, the Linux server may still be running, but the Node.js process may have crashed. In that case, the EC2 check may still show the instance as healthy, while the ALB health check can mark the target as unhealthy. For this situation, I would use the ELB health check and configure the ASG to use ELB health checks as well.

**5. What is self-healing?** Self-healing means the system can recover from a server failure without waiting for an engineer to replace it manually. If a backend instance stops working, the ALB health check can mark it unhealthy and stop sending new requests to it. When the ASG is configured to use ELB health checks, it can detect that the instance is unhealthy and replace it. The ASG launches a new EC2 instance from the Launch Template and registers it with the target group. After the application becomes healthy, the ALB can send traffic to it. The database and network access must also be working for the application to recover properly.

## 4. Part B: Creative and Scenario-Based Questions (answers from the draft, reviewed)

**6. Pick the right scaling policy.**

| Situation | Policy I would choose | Reason |
|---|---|---|
| Traffic rises and falls gradually during the day | Target Tracking | It keeps a metric, such as average CPU utilization, close to a target. It can add or remove instances as demand changes. |
| A flash sale suddenly increases traffic by 10 times | Step Scaling, with enough capacity prepared in advance | Step Scaling can add different numbers of instances depending on how far the alarm metric goes above its threshold. For a very sudden sale, I would also prepare capacity before the event because new instances take time to start. |
| A live offer starts every Friday at 9 PM | Scheduled Scaling | The event time is known, so I can increase capacity before 9 PM and reduce it after the offer ends. |

**7. The Min, Max, Desired puzzle.** Setting the maximum capacity to 100 without checking the application would be risky. It could increase the AWS bill very quickly, and a large number of backend instances could open too many database connections. It may also use up subnet IP addresses or reach AWS service quotas. For an initial test, I would start with min=2, desired=2 and max=6, with instances spread across two Availability Zones. This is only a starting point, not a final production size. After load testing, I would check CPU, response time, database capacity, available IP addresses and service quotas before increasing the maximum.
*Added after my own test:* my synthetic 100% CPU workload took the group to the max of 6 within about 10 minutes, so 6 is a safe ceiling for this lab, but I did not measure database connection limits, so I would not raise it without that check.

**8. The cooldown story.** This behaviour is called scaling oscillation, or flapping. It happens when the group scales out and then scales in too quickly, before the new instances have fully started and the metric has settled. The metric may rise again, so the group adds instances once more. I would set an appropriate instance warm-up period based on the application startup time and avoid an unnecessarily short cooldown or scale-in period. I would also review the CloudWatch alarm evaluation periods and use a sensible scale-in policy. The aim is to give new instances enough time to become useful before another scaling decision is made.

**9. The CI/CD headache.** The new instance may start with the application version that is already included in its AMI or bootstrap setup. It should not be assumed that it will automatically receive a deployment that was already in progress. This can leave the Auto Scaling Group with a mixture of old and new application versions. CodeDeploy can help by connecting the deployment process to the Auto Scaling Group. I would configure the deployment group and the required instance setup so that newly launched instances receive the latest successful application revision. After scaling out, I would check the CodeDeploy deployment status and call the API on the new instance to confirm its version.
*Note:* this answer describes the design. It was **not tested** here because CodeDeploy is blocked (Tasks 6-8). In my own stack the Golden AMI contains app v1, which is exactly the "old version on a new instance" risk described above.

**10. Blue/Green: a tale of two shops.** BazarBD has two identical shops. The Blue shop is the current live version, and customers are using it every day. The team prepares the Green shop with the new application version and tests it before sending customers there. When the Green shop is ready, the load balancer changes the traffic from Blue to Green. Customers now use the new version, while the old Blue environment is kept for a short time. Suppose the new version has a serious problem after the switch. The team can move the traffic back to Blue, which is the rollback. After the Green version is confirmed stable, the old environment can be removed according to the deployment settings.

**11. You are the Architect: compare deployment methods.**

| Method | How it works | Advantages | Disadvantages / cost | Rollback |
|---|---|---|---|---|
| In-Place | The application is updated on the existing instances. | Simple and usually needs less extra infrastructure. | There may be downtime or service impact while the application is being replaced. | Usually requires deploying the previous version again. |
| Rolling | Instances are updated in groups, one group after another. | Uses less extra capacity than Blue/Green and can keep some instances serving traffic. | Different versions may run at the same time during deployment; configuration must be compatible. | Roll back by updating the instances to the previous version. |
| Blue/Green | A separate environment is prepared for the new version, then traffic is switched. | The new version can be tested separately; traffic can be switched back quickly. | Needs extra instances and therefore costs more while both environments exist. | Switch traffic back to the old environment. |

For the night before BazarBD's Eid sale, I would choose Blue/Green if the budget and capacity allow it. The sale is important, so I would prefer to test the new version separately and keep the old version ready for rollback. It costs more for a short period, but it gives us a safer way to release the update.
*Note:* the Terraform I prepared uses CodeDeploy in-place, one-at-a-time, with ALB traffic control (a rolling style), chosen to avoid doubling the instance cost in a lab. It has not been run.

**12. Creative challenge: Console vs Terraform.** I agree that managing Auto Scaling only through the Console can become difficult as the infrastructure grows. When resources are created manually, it is easy to forget a setting or make different configurations in different environments. Terraform keeps the infrastructure configuration in code, so the team can review changes, track them in Git and recreate the same setup when needed. It also makes it easier to see planned changes before applying them. However, Terraform needs careful state management, and manual changes in the Console can cause configuration drift. For BazarBD, I would use Terraform for repeatable infrastructure changes and use the AWS Console mainly to monitor and troubleshoot.
*Seen in this project:* the ASG's CloudWatch metrics were first enabled by hand and showed up as drift in `terraform plan`; later the autoscaler changed `desired_capacity` to 4 and a plan wanted to reset it to 2. Both were fixed in code (section 6.4).

## 5. Part C: Hands-on Auto Scaling

### 5.1 Task 1: Architecture diagram
`docs/architecture.png` (above) shows the VPC, two AZs, public / app-private / DB-private subnets with CIDRs, ALB, target group, backend ASG, launch template + Golden AMI, database, SSM, and the CI/CD path. The CI/CD boxes are drawn dashed and labelled "planned" because they are not deployed. The diagram is generated by `docs/generate_architecture.py`.

### 5.2 Task 2: Golden AMI
- **Secret check first.** I did not bake from the running instance `i-00a9eb2edeb631f90`: a read-only scan over SSM showed `/etc/bazarbd/backend.env` holds the DB host and password. No copy of the password was in logs, journal, cloud-init data or shell history, and the only `.pem` files were system CA certificates.
- **Clean build instead.** A builder instance (`i-0ca73ccad1f519863`, Terraform-managed) ran `scripts/bake-golden-ami.sh`, then `aws_ami_from_instance` created the image.
- **AMI:** `ami-091252418b89d269b` (`BazarBD-Golden-AMI-v1`, snapshot `snap-0f806e70ecee9c053`), state `available`.
- **Kept in the image:** Ubuntu 24.04.5, Node.js v24.24.0, AWS CLI 2.43.7, CodeDeploy agent 1.8.1 (enabled), app v1 code with `node_modules`, `bazarbd-backend` systemd unit (enabled, not started), the `bazarbd` service user.
- **Left out:** `backend.env`, DB host, DB password, shell histories, apt caches. The password is fetched from SSM at boot by `scripts/backend-boot.sh`.
- **Test instance:** `i-09e2d73d3290ff797` launched from launch template v5. The first check hit the service before it was up (`curl` refused); the next check about a minute later showed `{"status":"ok","database":"connected"}` and `BOOT COMPLETE`. It was then terminated. Output: `docs/evidence/task2-golden-ami-test.txt`.
- The previous approach installed everything in user-data and needed a 900 s health-check grace period. I did not measure its boot time, so I only claim the AMI boots to healthy in about a minute.

### 5.3 Task 3: Launch Template, ASG, Target Group, Target Tracking
- Launch template `lt-065c615bc608e48ef`, latest version 5, image = Golden AMI, t3.micro, IMDSv2 required, encrypted gp3, instance profile `BazarBD-EC2-Role`, user-data = DB IP + `backend-boot.sh`.
- `BazarBD-Backend-ASG`: min 2 / desired 2 / max 6, two private subnets (ap-south-1a and 1b), `health_check_type = ELB`, grace 900 s, attached to `bazarbd-backend-tg`.
- Policy `BazarBD-CPU-Target-Tracking`: `ASGAverageCPUUtilization`, target 50.
- Verified: both instances InService/Healthy in different AZs, both targets healthy, `GET /api/health` through the ALB returns `{"status":"ok","database":"connected"}`.
- Screenshots: `task-5-asg-baseline.png`, `task-5-cpu-target-tracking-policy.png`, `api-health-check-crud.png` (these are terminal captures, not console screenshots).

### 5.4 Task 4: Self-healing
Terminated `i-00a9eb2edeb631f90` with `terminate-instances` at 10:41:00 and logged ASG state, target health and the ALB response every ~12 s (`docs/evidence/task4-self-healing.txt`):
- t+12 s: **one ALB sample returned `000` (no response within 5 s)**; from t+31 s every sample returned 200. So the service was not perfectly uninterrupted.
- t+45 s: ASG marked the old instance Terminating/Unhealthy and launched `i-09f6b21aab8292d1a` (cause: "unhealthy instance needing to be replaced").
- t+169 s: replacement `healthy` in the target group; ASG back to 2 InService.
- The terminated instance stayed listed as "Terminating" for about 5 minutes.
- The replacement launched from the Golden AMI.

### 5.5 Task 5: Load test and CloudWatch
**k6 (earlier, real):** smoke, 10, 25 and 50 VUs against `/api/health` (`load-test/load-test.js`). At 50 VUs for 5 min: 14,305 requests, 0.00% failed, p95 95.11 ms, avg 49.68 ms, 100% checks passed (`task-5-k6-50-vus.png`). That load never raised ASG CPU high enough to scale (a one-instance peak of about 53% in one hourly sample, average about 1%), so it proved capacity, not scaling.

**Controlled scale-out test (2026-12-11):** 2 busy-loop workers per instance on the 2 original instances for at most 18 minutes, started over SSM, no infrastructure change (`docs/evidence/task5-scale-out.txt`). Confirmed in the ASG activity history, each step caused by `AlarmHigh` triggering `BazarBD-CPU-Target-Tracking`:

| Time (UTC) | Desired capacity |
|---|---|
| 04:55:32 | 2 -> 3 |
| 04:56:32 | 3 -> 4 |
| 05:01:32 | 4 -> 6 (MaxSize) |

- Peak ASG average CPU: 99.995% (5-minute datapoint). Instances use basic monitoring, so alarms lag by several minutes.
- New instances became healthy in the target group about 2 minutes after launch.
- **Final observed state:** Desired 6, InService 6, TotalInstances 6, all 6 targets healthy, `AlarmLow` = OK, ALB `/api/health` OK.
- The workload was heavier than necessary: it drove the group to its maximum.

**Scale-in: NOT observed in this test.** The workload had expired (verified: no busy-loop processes on any instance) and CPU was about 0.2% from about 11:07, but no instance was terminated before monitoring was stopped by decision. The assignment asks for scale-in evidence; it is missing.
Related earlier evidence, to be read carefully: on 2026-12-10 the activity history shows the group set from 2 to 3 **manually** at 18:09:59Z and then reduced 3 -> 2 **automatically** at 18:15:18Z by `AlarmLow` triggering the policy. That demonstrates the scale-in path works, but it did not follow a load-driven scale-out.

## 6. Part D: CI/CD and Terraform

### 6.1 Task 6: CodePipeline + CodeDeploy: BLOCKED
Every CodeDeploy API call with the project credentials fails (ap-south-1 and us-east-1, even read-only `list-deployment-configs`):
`SubscriptionRequiredException: The AWS Access Key Id needs a subscription for the service`.
CodePipeline and CodeBuild fail with ordinary `AccessDenied`, which is an IAM matter. The CodeDeploy error happens before IAM evaluation, so it is an account-level activation problem, not a permissions one. Diagnosis and console steps: `docs/codedeploy-access-check.md`. The Terraform plan for CI/CD was **not applied**.

Prepared and validated but **never run on AWS**: `appspec.yml` with five lifecycle hooks (`deploy/*.sh`), `terraform/codedeploy.tf` (service role, application, deployment group on the existing ASG and target group, in-place OneAtATime with ALB traffic control, auto-rollback on failure), `terraform/codepipeline.tf` (GitHub connection, S3 artifact bucket, pipeline Source -> Deploy). No CodeBuild is used because `npm ci` runs on the instance in `AfterInstall`. Least-privilege IAM for the Terraform user: `docs/terraform-user-cicd-policy.json`. The GitHub connection would additionally need a one-time manual authorisation in the console.

### 6.2 Task 7: Zero-downtime v1 -> v2: BLOCKED / PENDING
Done: `GET /api/version` returns `{"version":"v1","release":"1.0.0"}` style data from `package.json`. Not done: no deployment of any version, no v2, no request loop during a deployment. No result is claimed.

### 6.3 Task 8: New instances get the latest revision: BLOCKED / PENDING
Needs the deployment group attached to the ASG (Task 6). Observation relevant to the design: scale-out instances launched today booted from the Golden AMI, i.e. they carry app v1, not a "latest deployment". Without CodeDeploy attached, that is the mixed-version risk from Part B Q9.

### 6.4 Task 9: Terraform
- Files: `terraform/` (network, security groups, ALB/target group, launch template, ASG, scaling policy, database, Golden AMI, CodeDeploy, CodePipeline, outputs).
- `terraform fmt -recursive` and `terraform validate` pass.
- State has 32 entries (including one data source): VPC, subnets, NAT/EIP, IGW, routes, SGs, ALB/listener/TG, launch template, ASG, policy, DB instance, builder instance, Golden AMI, one IAM inline policy.
- Current `terraform plan`: **12 to add, 0 to change, 0 to destroy**: only the CI/CD resources.
- Fixes made for safety: ASG `ignore_changes = [desired_capacity]` (before this, a plan wanted to force capacity 4 -> 2 mid-scale), DB instance `ignore_changes = [ami]` (the "most recent Ubuntu" lookup would otherwise eventually replace the database host), ASG metrics moved into code.
- Created **outside** Terraform (reused): IAM role/instance profile `BazarBD-EC2-Role`, S3 bucket `bazarbd-deployment-<ACCOUNT_ID>-ap-south-1`, SSM parameter `/bazarbd/prod/db_password`. These need manual cleanup (`docs/cleanup-inventory.md`).
- State is local; backups are kept outside the repository. A remote backend with locking would be better for a team.

## 7. Problems met and what they taught
1. The live backend held the DB password in `backend.env`, so baking it would have leaked the secret into the AMI. Fix: build from a clean builder and fetch the password at boot.
2. Manual ASG metrics and autoscaler-changed capacity both appeared as Terraform drift.
3. CodeDeploy is not activated on the account; Tasks 6-8 cannot be completed until it is.
4. My own mistakes: the synthetic load overshot to max capacity, and I first described the self-healing test as "200 throughout" when the log shows one failed sample.

## 8. Final reflection (168 words)
Dear Rakib Bhai,

We replaced BazarBD's single backend server with a self-healing design. The backend now runs in an Auto Scaling Group across two Availability Zones behind an Application Load Balancer, launched from a Golden AMI that contains no secrets. To prove self-healing I terminated one instance. The group launched a replacement that was healthy in under three minutes, although one health-check sample failed just after the termination. A controlled CPU workload then made target tracking scale the group from 2 to 3, 4 and finally 6 instances, its maximum.

Two things are not finished. Scale-in after the load stopped was not observed in the time we waited, and the CodePipeline and CodeDeploy stages are written in Terraform but not deployed, because CodeDeploy is not activated on our AWS account. So I cannot yet claim zero-downtime releases.

Next we should activate CodeDeploy, prove v1 to v2 releases without failed requests, enable detailed monitoring for faster scaling decisions, and add database replicas and caching before the next big sale.

## 9. Resources and cleanup
See `docs/cleanup-inventory.md` for every remaining AWS resource, who owns it (Terraform or manual) and the removal commands. Nothing has been destroyed yet; `terraform destroy` will only be run after explicit approval, followed by the manual deletions and the verification commands in that file. The "all resources deleted" screenshot required by the assignment will be added after that.

## 10. Evidence index
| File | Content |
|---|---|
| `docs/architecture.png` | Task 1 |
| `docs/evidence/task2-golden-ami-test.txt` | Task 2 AMI, launch template, test instance output |
| `docs/evidence/task4-self-healing.txt` | Task 4 timeline |
| `docs/evidence/task5-scale-out.txt` | Task 5 scale-out record and final state |
| `docs/screenshots/part-c/*.png` | k6 runs and earlier ASG/CloudWatch terminal captures |
| `docs/codedeploy-access-check.md` | CodeDeploy blocker diagnosis |
| `docs/cleanup-inventory.md` | Resource ownership and cleanup |
| `docs/evidence-checklist.md` | What is captured and what is still missing |
