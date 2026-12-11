# BazarBD Module 9: The Eid Sale Night

**Three-tier application with Auto Scaling and CI/CD on AWS (ap-south-1)**
Final submission report. Work period: 10-11 December 2026.
Repository: `Bhabotos/BazarBD-Module9` (branch `main`).

**Status labels used in this report:** *Completed* (done and evidenced), *Partially completed*, *Blocked* (cannot be done until something outside my control changes), *Planned* (written but not run) and *Not tested*. I have tried not to call anything completed unless I have evidence for it.

## 1. Project overview

BazarBD is an online shop. On Eid sale night the single backend EC2 server hit 100% CPU and stopped answering, so customers saw 502 errors. The task in Module 9 was to turn that one server into a system that adds servers when traffic rises, removes them when it falls, replaces a broken server by itself, and ships new code without stopping the shop.

I started from my Module 4 three-tier application. The VPC, the two-AZ subnets, the NAT gateway, the Application Load Balancer, the target group, the backend Auto Scaling Group and the MySQL database host already existed and were managed by Terraform, so I reused them instead of rebuilding.

## 2. Objectives

1. Draw the architecture (Task 1).
2. Build a Golden AMI without secrets and test it (Task 2).
3. Run the backend from a launch template in an Auto Scaling Group across two AZs behind the ALB, with CPU target tracking (Task 3).
4. Prove self-healing (Task 4).
5. Load test and watch the group scale out and in (Task 5).
6. Deliver code with CodePipeline and CodeDeploy, prove zero downtime, and prove new instances get the latest revision (Tasks 6-8).
7. Keep the infrastructure in Terraform (Task 9).

## 3. Architecture

![Architecture diagram](architecture.png)

- **Network:** VPC `10.0.0.0/16`. Public subnets `10.0.1.0/24` (1a) and `10.0.2.0/24` (1b) hold the ALB and NAT gateway. App subnets `10.0.11.0/24` and `10.0.12.0/24` are private. DB subnets `10.0.21.0/24` and `10.0.22.0/24` are private.
- **Traffic path:** customer -> ALB (HTTP 80) -> target group `bazarbd-backend-tg` (health check `/api/health`, expects 200) -> backend EC2 on port 3000 -> MySQL 8.4 on port 3306.
- **Security groups:** internet to ALB on 80 only; ALB to backend on 3000 only; backend to database on 3306 only.
- **Backend group:** `BazarBD-Backend-ASG`, min 2, desired 2, max 6, ELB health checks, grace period 900 s, subnets in ap-south-1a and ap-south-1b. Policy `BazarBD-CPU-Target-Tracking` keeps average CPU near 50%.
- **Image and boot:** the launch template (version 5) uses the Golden AMI. At boot a short script reads the database password from SSM Parameter Store with the instance role, writes `/etc/bazarbd/backend.env` (mode 0640) and starts the service.
- **Planned only (dashed in the diagram):** GitHub -> CodePipeline -> CodeDeploy -> the backend ASG. These are written in Terraform but were not applied.

## 4. Part A: Understand the Story (summary)

The complete answers are in `docs/part-A-B answer/Module_9_Part_A_B.pdf` (3 pages), also copied into `docs/report.md`. I checked that the PDF has all five Part A and all seven Part B answers, no cover page, marks fields or drafting notes, and that the comparison table keeps its header when it continues on page 3. I could not render the PDF pages visually here, so I checked its text, structure and page size only.

1. **Post-mortem:** one server was a single point of failure; an ASG plus ALB would have added and replaced instances.
2. **Why not run extra servers all year:** cost; auto scaling keeps a small minimum and adds capacity only when needed.
3. **AMI vs launch template:** the AMI is the prepared image; the launch template is the instruction sheet for starting instances from it.
4. **EC2 vs ELB health checks:** EC2 checks the machine, ELB checks the application on a path; use ELB checks in the ASG.
5. **Self-healing:** the ALB stops sending traffic to an unhealthy target and the ASG replaces the instance without a human.

## 5. Part B: Creative and scenario questions (summary)

6. **Scaling policies:** target tracking for gradual change, step scaling plus pre-built capacity for a 10x flash sale, scheduled scaling for the Friday 9 PM offer.
7. **Min/max/desired:** max 100 is risky (cost, database connections, IPs, quotas); start with 2/2/6 across two AZs and tune after load tests. In my own test the group reached 6 under 100% CPU.
8. **Cooldown story:** scaling oscillation (flapping); use sensible warm-up, alarm evaluation periods and scale-in settings.
9. **CI/CD headache:** a new instance may start with the version baked into its AMI; connect CodeDeploy to the ASG so it gets the latest successful revision. *This is my design answer; I could not test it (Section 7).*
10. **Blue/Green:** the blue shop is live, the green shop is tested, traffic switches, and rollback means switching back.
11. **Deployment methods:** a table compares in-place, rolling and blue/green; I would choose blue/green before the Eid sale if budget allows. My prepared CodeDeploy configuration is in-place, one instance at a time, with load balancer traffic control, and it has not been run.
12. **Console vs Terraform:** Terraform gives review, history and repeatability but needs careful state. I saw drift twice in this project (Section 9).

## 6. Part C: Hands-on Auto Scaling

### Task 1: Architecture diagram (5 marks): Completed
`docs/architecture.png` shows the VPC, two AZs, public/app/DB subnets with CIDRs, ALB, target group, ASG, launch template and Golden AMI, database, SSM, and the CI/CD path. Deployed items are drawn solid; CodePipeline and CodeDeploy are dashed and labelled "planned". It is generated by `docs/generate_architecture.py`.

### Task 2: Golden AMI (5 marks): Completed
- I did not bake from the running instance, because a read-only scan showed its `backend.env` holds the database host and password. I used a clean builder instance (Terraform-managed) that ran `scripts/bake-golden-ami.sh`, then created the AMI with `aws_ami_from_instance`.
- **AMI:** `ami-091252418b89d269b` (`BazarBD-Golden-AMI-v1`), snapshot `snap-0f806e70ecee9c053`, state `available`, created 2026-12-11 04:27Z.
- **In the image:** Ubuntu 24.04.5, Node.js v24.24.0, AWS CLI 2.43.7, CodeDeploy agent 1.8.1, application v1 with its `node_modules`, the backend systemd unit (enabled, not started), and the `bazarbd` service user.
- **Left out:** `backend.env`, the database host and password, shell histories and apt caches.
- **Proof that no secret is in the image:** the builder had an empty `/etc/bazarbd/` before the image was made, and on the test instance `backend.env` is dated 04:40, thirteen minutes after the AMI was created, so it was written at boot.
- **Test instance** `i-09e2d73d3290ff797` (launched from launch template v5): my first check came before the service was up (connection refused); a minute later `/api/health` returned `{"status":"ok","database":"connected"}` and the boot log ended with `BOOT COMPLETE`. It was then terminated.
- Evidence: `docs/evidence/task2-golden-ami-test.txt` (text) and the AWS Console screenshots below (account ID and IAM user name redacted).

![Golden AMI available](screenshots/redacted/T2-02-golden-ami-status-available.jpg)

*Console: `BazarBD-Golden-AMI-v1` is **Available**, created 2026/12/11 10:27 (GMT+6). The AMI ID `ami-091252418b89d269b` is visible in `redacted/T2-01-golden-ami-id-name.jpg`.*

### Task 3: Launch template and Auto Scaling (10 marks): Completed
- Launch template `lt-065c615bc608e48ef`, latest version 5: Golden AMI, `t3.micro`, IMDSv2 required, encrypted gp3 root volume, instance profile `BazarBD-EC2-Role`, and user-data that passes the database IP to the boot script.
- ASG `BazarBD-Backend-ASG` (re-checked read-only on 2026-12-11 11:54): min 2, desired 2, max 6, `ELB` health checks, grace 900 s, zones ap-south-1a and ap-south-1b, 2 InService, target group `bazarbd-backend-tg` with 2 healthy targets, policy `BazarBD-CPU-Target-Tracking` (`ASGAverageCPUUtilization`, target 50).
- Through the ALB, `/api/health` returns `{"status":"ok","database":"connected"}`.
- Evidence: the console screenshots below (redacted), the CLI log `docs/evidence/t3-launch-template-asg-cli.txt`, and the terminal captures `task-5-cpu-target-tracking-policy.png` (policy) and `api-health-check-crud.png` (API through the ALB).

![Launch template version 5](screenshots/redacted/task3-launch-template-v5-golden-ami-redacted.png)

*Launch template version 5 uses AMI `ami-091252418b89d269b`, the Golden AMI (the default version is 1; the ASG uses `$Latest`).*

![ASG health check configuration](screenshots/redacted/task3-asg-health-check-configuration-redacted.png)

*The ASG spans ap-south-1a and ap-south-1b and has health checks "EC2, ELB" with a 900 second grace period.*

![Healthy targets in two availability zones](screenshots/redacted/T3-05-target-group-registered-targets.jpg)

*Target group `bazarbd-backend-tg` (attached to the ASG, see `redacted/task3-asg-attached-target-group-redacted.png`): two targets, one in ap-south-1b and one in ap-south-1a, both Healthy.*

### Task 4: Self-healing (5 marks): Completed, with one failed request recorded
At 10:41:00 on 2026-12-11 I terminated `i-00a9eb2edeb631f90` with `terminate-instances` and logged the ASG, target group and ALB roughly every 12 seconds (`docs/evidence/task4-self-healing.txt`).
- t+12 s: **one ALB sample returned `000` (no answer within 5 s).** From t+31 s every sample returned HTTP 200. So the service was briefly interrupted; I am not claiming it was uninterrupted.
- t+45 s: the ASG marked the instance unhealthy and launched `i-09f6b21aab8292d1a` ("unhealthy instance needing to be replaced").
- t+169 s: the replacement was `healthy` in the target group and the ASG was back to 2 InService.
- The terminated instance stayed listed as "Terminating" for about five minutes.

![Self-healing activity history](screenshots/redacted/T4-01-self-healing-activity.jpg)

*Console, ASG Activity history: the terminated instance is detected as stopped and a replacement is launched "in response to an unhealthy instance needing to be replaced". Timestamps are in `redacted/T4-02-self-healing-timestamps.jpg`.*

### Task 5: Load test (5 marks): Completed

**k6 runs** against `/api/health` (script `load-test/load-test.js`, options overridden on the command line):

| Run | Duration | Requests | Failed | p95 |
|---|---|---|---|---|
| Smoke, 1 VU | 30 s | 29 | 0% | 70.49 ms |
| 10 VUs | 2 min | 1,143 | 0% | 130.83 ms |
| 25 VUs | 3 min | 4,285 | 0% | 107.07 ms |
| 50 VUs | 5 min | 14,305 | 0% | 95.11 ms |

These runs never raised average CPU above the 50% target (the highest CPU value visible in the per-instance capture is about 37%), so they proved capacity, not scaling.

![k6 at 50 VUs](screenshots/part-c/task-5-k6-50-vus.png)

**Controlled scale-out (2026-12-11):** I ran two busy-loop workers on each of the two instances through SSM, limited to 18 minutes, with no infrastructure change. The ASG activity history gives the cause for every step: `AlarmHigh` triggered `BazarBD-CPU-Target-Tracking`.

| Time (UTC) | Desired capacity |
|---|---|
| 04:55:32 | 2 -> 3 |
| 04:56:32 | 3 -> 4 |
| 05:01:32 | 4 -> 6 (maximum) |

Peak average CPU was 99.995%. New instances were healthy in the target group about two minutes after launching. The workload was heavier than it needed to be: it took the group to its maximum.

**Scale-in:** I stopped watching at 11:21 and noted "not observed". About five minutes later the group did scale in, and I found it afterwards in the AWS history. `AlarmLow` entered ALARM at 05:26:04Z (11:26 local) and the same policy reduced the group 6 -> 5 -> 4 -> 3 -> 2 by 05:30:15Z, about 16 minutes after the load ended. CloudWatch `GroupDesiredCapacity` agrees (6.0 until 11:20, 2.0 from 11:35). At 11:54 the group had 2 InService instances (one per AZ) and 2 healthy targets. I did not terminate or resize anything by hand. Because CloudTrail is not readable with my account, the proof is the cause text in the ASG history. Limitation: this part is not in my minute-by-minute log; it is shown in the console screenshots below. Full record: `docs/evidence/task5-scale-out.txt`.

![Scale-out activity](screenshots/redacted/T5-01-scale-out-activity.jpg)

*Launches caused by the `AlarmHigh` alarm triggering the target tracking policy: 2 to 3, 3 to 4 and 4 to 6.*

![Scale-in activity](screenshots/redacted/T5-03-scale-in-activity-3to2-4to3-5to4.jpg)

*Terminations caused by `AlarmLow`: 5 to 4, 4 to 3 and 3 to 2 (the 6 to 5 step is in `redacted/T5-04-scale-in-activity-6to5.jpg`).*

![AlarmHigh graph](screenshots/redacted/T5-08-cloudwatch-alarmhigh-graph.jpg)

*CloudWatch `AlarmHigh` (CPU above 50% for 3 datapoints within 3 minutes) and the CPU spike from the controlled workload.*

![AlarmLow graph](screenshots/redacted/T5-10-cloudwatch-alarmlow-graph.jpg)

*CloudWatch `AlarmLow` (CPU below 35% for 15 datapoints within 15 minutes), which produced the scale-in once the load had ended.*

## 7. Part D: CI/CD and Terraform

### Task 6: CodePipeline and CodeDeploy (10 marks): Blocked (code prepared, not applied)
**The exact blocker.** Every CodeDeploy call with my profile returns `SubscriptionRequiredException: The AWS Access Key Id needs a subscription for the service`, in ap-south-1 and us-east-1, even `list-applications` and `list-deployment-configs`. I probed again on 2026-12-11 and it still fails. This error comes before permission checks, so it means the service is not activated for the account, not that an IAM policy is missing. CodePipeline and CodeBuild fail with ordinary `AccessDenied`, which a policy can fix (`docs/terraform-user-cicd-policy.json`). The GitHub connection status cannot be read with this account.
**What exists:** `appspec.yml` and five lifecycle scripts in `deploy/`; `terraform/codedeploy.tf` (service role, application, deployment group on the existing ASG and target group, in-place one-at-a-time with traffic control, rollback on failure); `terraform/codepipeline.tf` (S3 artifact bucket, GitHub connection, Source -> Deploy pipeline, no CodeBuild because `npm ci` runs on the instance). They validate and plan, but **they have never been run on AWS**. Diagnosis and console steps: `docs/codedeploy-access-check.md`.

### Task 7: Zero-downtime deployment (5 marks): Blocked / Not tested
The repository has a `/api/version` route (`backend/server.js`), but the instances that are running use the Golden AMI built from the old artifact: through the ALB `/api/version` returns HTTP 404. No v1 or v2 deployment happened, and there is no request log from a deployment. I make no claim here.

### Task 8: New instances get the latest revision (5 marks): Blocked / Not tested
This needs the deployment group attached to the ASG. The new instances launched during my scale-out came from the Golden AMI, so they carried the baked version, not a "latest deployed" one; that is the exact risk described in Part B question 9. Not proven either way.

### Task 9: Terraform (5 marks): fmt, validate and plan completed; apply not executed
- `terraform fmt -check -recursive`: passes. `terraform validate`: success.
- `terraform plan` (2026-12-11, read-only): **12 to add, 0 to change, 0 to destroy**. The 12 additions are only the CI/CD resources (CodeDeploy app and group, pipeline, connection, two IAM roles, two role policies, a policy attachment, an S3 bucket with its public-access block and encryption). No existing resource is updated or replaced, and the database is untouched.
- The core stack is applied and managed: 32 entries in state (VPC, subnets, NAT, routes, security groups, ALB, target group, launch template, ASG, scaling policy, database host, AMI builder and Golden AMI, one IAM inline policy).
- Safety fixes I made: ignore `desired_capacity` on the ASG (a plan wanted to force 4 back to 2 during scaling), ignore `ami` on the database host (a newer Ubuntu image would otherwise replace the database), and manage ASG metrics in code.
- Created outside Terraform and reused: IAM role and instance profile `BazarBD-EC2-Role`, S3 bucket for the application zip, SSM parameter for the database password. State is local; backups are stored outside the repository.
- A destroy plan was generated for review only: 31 resources would be destroyed, none added or changed, all of this project. I did not apply it.
- **Not executed:** `terraform apply`. The 12 CI/CD resources exist only as a plan; the applied core stack is unchanged.
- Evidence: the text log `docs/evidence/t9-terraform-validate-plan.txt` (real output of `fmt -check`, `validate` and `plan`) and the terminal screenshot below.

![Terraform plan result](screenshots/redacted/T9-terraform-plan.png)

*Terminal screenshot of the end of `terraform plan`: "Plan: 12 to add, 0 to change, 0 to destroy." and Terraform's note that no `-out` file was saved. It shows the plan result only; the `fmt -check` and `validate` results are in the text log.*

## 8. Implementation results at a glance

| Check | Result |
|---|---|
| Current ASG | 2 desired, 2 InService, 2 healthy targets, one per AZ |
| ALB health | `{"status":"ok","database":"connected"}` |
| Golden AMI | available, used by launch template v5 |
| Boot time from AMI | test instance healthy about one minute after launch (the old boot time was not measured) |
| Self-healing | replacement healthy in 169 s, one failed sample at t+12 s |
| Scale-out | 2 -> 3 -> 4 -> 6 by policy under synthetic CPU load |
| Scale-in | 6 -> 5 -> 4 -> 3 -> 2 by policy about 16 min after the load ended |
| CodeDeploy / pipeline | not applied; CodeDeploy not activated |
| Database outage 2026-12-11 | MySQL OOM-killed four times; recovered with a snapshot and one reboot; ALB 200, 2/2 healthy, ASG 2 InService, DB CPU about 1.07% (Section 10) |

## 9. Technical challenges and troubleshooting

1. **A secret in the image I wanted to bake.** The live instance had the password in `backend.env`. I built from a clean instance and moved the password fetch to boot time.
2. **Terraform drift.** The ASG metrics I turned on by hand showed up in the plan. Later, target tracking changed `desired_capacity` and the plan wanted to reset it, which would have removed instances during a load event. I fixed both in code.
3. **A hidden replacement risk.** The "latest Ubuntu AMI" lookup would eventually have replaced the database host, so I made the database ignore AMI changes.
4. **CodeDeploy is not activated.** The error is account-level, so I documented it and prepared everything else instead of faking results.
5. **A database out-of-memory outage** on the 1 GiB database host; recovered with a snapshot and a reboot, root cause only probable (Section 10).
6. **My own mistakes.** My load test was heavier than needed; I first wrote "200 throughout" for the self-healing test when one sample had failed; and I recorded scale-in as "not observed" after stopping too early. I corrected all three in the records.

## 10. Database Outage, Root Cause Analysis and Recovery

After the main work was finished, the database host failed on 2026-12-11. This section separates **confirmed facts** (things I observed with commands) from the **probable cause** (an inference). The written record is `docs/evidence/db-outage-recovery-2026-12-11.txt`; it is a text record, not a screenshot.

### What happened (confirmed)
- From about 12:21 the database EC2 (`i-073df59bb313abad7`, `t3.micro`, 1 GiB RAM) showed **high CPU (about 100%) and memory pressure**: very heavy disk reads, almost no writes, and no change in network traffic.
- **MySQL was killed four times by the Linux OOM Killer** (kernel console log, about 12:26 to 12:35). Port 3306 then refused connections, the backends logged `ECONNREFUSED`, the ALB `/api/health` returned HTTP 503 (`database: unreachable`) and both targets were unhealthy.
- I ruled out a security-group change, an EC2 status-check failure, a network spike and an external request flood (the ALB saw only a few requests per 5 minutes).
- The target-group screenshot below was taken during the outage (0 healthy, 2 unhealthy); it shows the incident, not the healthy state.

![Target group during the outage: 0 healthy, 2 unhealthy](screenshots/redacted/task3-target-group-targets-current-unhealthy-redacted.png)

### Recovery (two authorised changes only)
| Time (local) | Action |
|---|---|
| 12:46:32 | EBS snapshot **`snap-0a931feb4b1c9dcd0`** started, source volume **`vol-0cc967dfa6dbfc9ce`** (20 GB, encrypted, the database's only volume) |
| 12:56:04 | Snapshot **completed** (100%) and checked against the source volume before going on |
| **12:56:26** | **EC2 reboot** of the database instance (reboot only; no stop/start, no resize, no MySQL or security-group change) |

### Verification after the reboot (confirmed)
| Check | Result |
|---|---|
| MySQL | `active`, started by systemd; error log shows InnoDB crash recovery finished and "ready for connections" |
| Port 3306 | listening; **0 OOM kills** since the reboot |
| Backends | both backends then running reconnected: TCP 3306 OK and `{"status":"ok","database":"connected"}` |
| ALB `/api/health` | **HTTP 200** from 12:57:52, and on every later check |
| Target group | **2 of 2 healthy** from 13:04 (the ASG had replaced the unhealthy backends itself) |
| ASG | desired 2, **2 InService**, one in ap-south-1a and one in ap-south-1b (now `i-047fac08da572cdf8` and `i-087d251c79e791e5a`) |
| Database CPU | about 100% before, **about 1.07%** in the 13:00 five-minute average; EBS reads fell from about 500,000 to 682 per 5 minutes |

The database table is empty (`GET /api/tasks` returns `[]`), so no application data was at risk. Instance IDs quoted earlier in this report are historical: the ASG replaced several backends during the incident.

### Root cause: probable, not confirmed
The first OOM event in the persisted kernel log was invoked by **`localedef`**, a tool that runs while packages are being upgraded, at 06:26:04Z (12:26 local). Ubuntu's `apt-daily-upgrade` had started at 06:25:43Z, and the apt history shows `unattended-upgrade` working from 06:26:30Z. On a 1 GiB host where `mysqld` already holds about 440 MB, the **`localedef` process running during unattended package upgrades may have contributed to the memory exhaustion**. This is the best-supported explanation, but I could not obtain the per-process memory table at the moment of the first OOM, so I cannot prove that the upgrade was the biggest consumer or that nothing else contributed. I am therefore not calling it a confirmed root cause.

### Remaining risk
- Memory is still tight after the reboot: about 909 MB total, about 736 MB used and about 173 MB available (`mysqld` uses about 454 MB).
- **The next automatic upgrade run is scheduled for Saturday 2026-12-12 at 06:42 UTC (12:42 local).** The same failure could happen again. I deliberately changed nothing to prevent it (no instance resize, MySQL tuning, swap or upgrade pause), because those changes were outside what was authorised.
- The recovery snapshot `snap-0a931feb4b1c9dcd0` was created by hand, is outside Terraform and is not removed by `terraform destroy`; it is listed in `docs/cleanup-inventory.md`.

### Lessons learned and recommendations
- **My own single point of failure.** Part A question 1 is about not depending on one server, yet the database is a single `t3.micro`. The backend ASG healed itself perfectly but could not fix a dead database. A managed or replicated database (or at least a bigger instance with backups) is the real fix.
- **Monitoring watched the wrong thing.** Target tracking watches backend CPU. Nothing alarmed on memory, on the ALB returning 5xx, or on unhealthy targets, so I found the problem only by chance. Add alarms for unhealthy host count and ALB 5xx, and memory metrics through the CloudWatch agent.
- **Size for the host's own housekeeping.** Automatic upgrades need headroom: use at least 2 GiB for MySQL, reduce MySQL memory use, add swap, or move upgrades to a maintenance window.
- **Back up before changing anything.** Taking a snapshot first cost about ten minutes but made the reboot low-risk. Regular snapshots (for example AWS Backup) and a tested restore would be better.
- **Do the diagnosis first.** Reading the console log and the network behaviour identified the failure without touching the system; the reboot was only done after a snapshot and approval.
- Recommended next steps (not done, need a decision): resize or tune the database host before 12:42 tomorrow, or finish the assignment clean-up before then.

## 11. Incomplete tasks and limitations

- **Tasks 6, 7 and 8 are not done.** They depend on CodeDeploy being activated on the AWS account. This is about 20 of the 100 marks.
- **Task 9:** `fmt -check`, `validate` and `plan` are completed and evidenced; `terraform apply` was **not executed**, so the 12 CI/CD resources exist only as a plan.
- **Screenshots:** redacted AWS Console screenshots exist for Tasks 2, 3, 4 and 5, and a terminal screenshot of the Terraform plan for Task 9. Still without screenshots: Tasks 6, 7 and 8 (blocked), the terminated Task 2 test instance (text log only), and the final cleanup.
- **Scale-in** is documented from AWS history, not from my own live log.
- **Cleanup is not done.** The final destroy and "resources deleted" evidence still have to be produced after approval. Resources that Terraform will not remove are listed in `docs/cleanup-inventory.md` (IAM role and profile, application S3 bucket, SSM parameter), and two untagged Elastic IPs on the ALB interfaces must be checked after the destroy.
- The Part A/B PDF and this Final Report PDF were checked as text and structure (page count, page numbers, text and image positions, embedded images), not by viewing rendered pages.
- **Database memory risk:** the database host has 1 GiB RAM, the cause of the outage is probable but unproven, and the next automatic upgrade is scheduled for 2026-12-12 06:42 UTC (Section 10). Nothing was changed to prevent a repeat.

## 12. Final reflection (169 words)

Dear Rakib Bhai,

I changed BazarBD from one fragile backend server into an Auto Scaling Group across two Availability Zones behind an Application Load Balancer, using a Golden AMI that contains no secrets. To test self-healing I terminated an instance. The replacement was healthy in under three minutes, although one health-check sample failed right after the termination. A controlled CPU workload then made target tracking scale the group from 2 to 6 instances. About sixteen minutes after the load ended it scaled back to 2 by itself; I only saw that afterwards in the activity history, because I had already stopped watching.

Two parts are not finished. CodePipeline and CodeDeploy exist only as validated Terraform, because CodeDeploy is not activated on my AWS account. So I could not test zero-downtime releases or automatic deployment to new instances.

Terraform taught me to read plans carefully, because autoscaling had changed capacity behind its back. Next I would activate CodeDeploy, enable detailed monitoring for faster scaling, and add database replicas and caching.

## 13. Evidence index

| Item | Location |
|---|---|
| Architecture diagram | `docs/architecture.png` |
| Part A and Part B (PDF) | `docs/part-A-B answer/Module_9_Part_A_B.pdf` |
| Detailed working report | `docs/report.md` |
| Golden AMI evidence | `docs/evidence/task2-golden-ami-test.txt` |
| Self-healing evidence | `docs/evidence/task4-self-healing.txt` |
| Scale-out and scale-in evidence | `docs/evidence/task5-scale-out.txt` |
| k6 and ASG captures (13 images) | `docs/screenshots/part-c/`, described in `docs/screenshots/SCREENSHOT-INDEX.md` |
| Redacted AWS Console screenshots (T2-T5, 26 files) | `docs/screenshots/redacted/` |
| Terraform plan screenshot (T9) | `docs/screenshots/redacted/T9-terraform-plan.png` |
| Terraform fmt, validate and plan log | `docs/evidence/t9-terraform-validate-plan.txt` |
| Launch template and ASG facts (CLI) | `docs/evidence/t3-launch-template-asg-cli.txt` |
| CodeDeploy blocker | `docs/codedeploy-access-check.md` |
| Database outage and recovery | `docs/evidence/db-outage-recovery-2026-12-11.txt` |
| Screenshot index (redacted images) | `docs/screenshots/SCREENSHOT-INDEX.md` |
| Evidence checklist and gaps | `docs/evidence-checklist.md` |
| Cleanup inventory | `docs/cleanup-inventory.md` |
| Terraform, scripts, app | `terraform/`, `scripts/`, `deploy/`, `appspec.yml`, `backend/`, `load-test/` |

## 14. Conclusion

The part of the assignment that depends only on EC2, the load balancer, the Auto Scaling Group and Terraform works, and I have real evidence for it: a secret-free Golden AMI, a two-AZ group behind the ALB, a replacement after a deliberate failure, a scale-out under load and a scale-in afterwards. The CI/CD half (Tasks 6 to 8) is written but untested, because the CodeDeploy service is not available on my account yet. I would finish it first once the account is activated, then add the matching screenshots, and only then remove the AWS resources. The database outage (Section 10) was fixed without data loss, but its cause is only probable and the 1 GiB database host remains a risk until it is resized or the resources are removed.

## Appendix A: Requirement to evidence map

| Section | Item | Marks | Deliverable | Status | Evidence | Missing | Next action |
|---|---|---|---|---|---|---|---|
| A | 5 conceptual questions | 15 | Written answers | Completed | Part A/B PDF, `docs/report.md` | Visual check of PDF | Open the PDF once and look at the layout |
| B | 7 scenario questions | 25 | Written answers + comparison table | Completed | Same PDF | Visual check | Same |
| C | Task 1 Architecture | 5 | `architecture.png` | Completed | `docs/architecture.png` | none | none |
| C | Task 2 Golden AMI | 5 | AMI ID, creation status, test instance, what was kept/left out | Completed | `task2-golden-ami-test.txt`, redacted console screenshots T2-01, T2-02 | none (the test instance was terminated, so it has a text log only) | none |
| C | Task 3 LT + ASG | 10 | LT, ASG in 2 AZs, TG healthy, ELB checks, target tracking | Completed | redacted console screenshots (launch template v5, ASG health check, attached target group, healthy targets in two AZs), CLI log, live re-check | none | none |
| C | Task 4 Self-healing | 5 | Termination, replacement, service response | Completed (one failed sample recorded) | `task4-self-healing.txt`, console screenshots T4-01, T4-02 | none | none |
| C | Task 5 Load test | 5 | Tool, duration, VUs, endpoint, errors, peak CPU, scale-out, scale-in | Completed | k6 images, `task5-scale-out.txt`, console screenshots T5-01 to T5-11 (scale-out, scale-in, alarms) | none (scale-in was documented from AWS history, not the live log) | none |
| D | Task 6 Pipeline | 10 | CodePipeline + CodeDeploy running | Blocked (code planned) | `codedeploy.tf`, `codepipeline.tf`, `appspec.yml`, `deploy/` | Everything run on AWS | Activate CodeDeploy, then apply |
| D | Task 7 Zero downtime | 5 | v1 -> v2 with no failed calls | Blocked / Not tested | `/api/version` in repo only | Whole test | After Task 6 |
| D | Task 8 New instance | 5 | New instance has latest revision | Blocked / Not tested | none | Whole test | After Task 7 |
| D | Task 9 Terraform | 5 | Resources in Terraform; fmt, validate, plan reviewed | Partially completed (fmt, validate and plan completed; apply not executed) | `t9-terraform-validate-plan.txt`, `T9-terraform-plan.png` | CI/CD resources not applied | Apply only after CodeDeploy is activated and approved |
| Final | Reflection (150-200 words) | 5 | Reflection | Completed | Section 12 (169 words) | none | none |
| Submission | Cleanup screenshot, README, report | n/a | Destroy evidence | Not done (README, report done) | `docs/cleanup-inventory.md` | Destroy screenshot | After approved destroy |
