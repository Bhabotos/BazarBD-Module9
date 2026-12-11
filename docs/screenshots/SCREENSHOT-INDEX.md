# Screenshot and evidence index

Audit date: 2026-12-11 (read-only). All 40 images (13 earlier PNGs, 20 JPGs, 6 additional T3 PNGs, 1 T9 PNG) were opened and read. "Genuine" means an original capture of a real console or terminal session from this project; nothing was generated or altered by me. The `redacted/` copies were made by blacking out only the account ID and IAM user name; the originals were left untouched. No two images are byte-identical.

Status words: **Accepted** (visibly proves what it is filed under), **Accepted, partial** (proves part of it; the gap is named), **Unclear** (cannot be judged from the image alone), **Missing**.

> **Which images may be published.** Use only files under **`docs/screenshots/redacted/`** (and the account-free terminal captures in `docs/screenshots/part-c/`). All paths below are given relative to `docs/screenshots/`.
> - The 20 original JPGs in `docs/screenshots/` (all show the account ID and IAM user name in the top-right corner; four also in a column or ARN) are **kept out of git**: `.gitignore` excludes every `*.jpg`, `*.jpeg` and `*.png` directly in `docs/screenshots/` plus any `original/`, `originals/` or `unredacted/` folder.
> - Redacted copies of those 20 are in `redacted/` with the same file names. Only the account ID and the IAM user name were blacked out; resource names, AMI IDs, statuses, timestamps and alarm data are visible. I opened and checked T2-01, T2-02, T3-01, T3-04 and T5-07 for leftover digits; T2-01, T3-01 and T3-04 needed a second pass.
> - **Do not publish `redacted/task3-asg-health-check-configuration-part1-capacity-redacted.png`:** its "Owner" field still shows `arn:aws:iam::<account id>:user/terraform_user`. It is excluded in `.gitignore` until a corrected copy exists. No screenshot was modified or deleted.

## 1. Console screenshots, `redacted/*.jpg` (20 files, each 894 x 567)

| File | Task | What is visible | Status | Notes |
|---|---|---|---|---|
| `redacted/T2-01-golden-ami-id-name.jpg` | 2 | EC2 -> AMIs (Owned by me, 1/1): name `BazarBD-Golden-AMI-v1`, AMI ID `ami-091252418b89d269b` | Accepted | Region Asia Pacific (Mumbai). |
| `redacted/T2-02-golden-ami-status-available.jpg` | 2 | Same AMI: Status **Available**, Visibility Private, creation date 2026/12/11 10:27 GMT+6 | Accepted | Matches the 04:27Z creation time in the text log. |
| `redacted/T3-01-asg-capacity-overview.jpg` | 3 | `BazarBD-Backend-ASG` capacity overview: desired 2, scaling limits 2-6, status "At desired capacity", created 2026-12-10 22:31 | Accepted | Shows min 2 and max 6 as one range. |
| `redacted/T3-02-asg-desired-min-max.jpg` | 3 | ASG list row: Instances 2, **2/2 Healthy**, desired 2, min 2, max 6, "2 Availability Zones" | Accepted, partial | The AZ names are cut off here; they are visible in T3-05. |
| `redacted/T3-03-asg-inservice-instances.jpg` | 3 | Instances (2): `i-09f6b21aab8292d1a`, `i-0b655d883a5af230d`, both InService, t3.micro, launch template column cut off | Accepted, partial | Launch template and AZ columns are not readable. |
| `redacted/T3-04-target-group-health-summary.jpg` | 3 | Target group `bazarbd-backend-tg`: HTTP 3000, load balancer `bazarbd-alb`, 2 total, **2 healthy**, 0 unhealthy | Accepted | |
| `redacted/T3-05-target-group-registered-targets.jpg` | 3 | Registered targets: `i-0b655d883a5af230d` in **ap-south-1b** and `i-09f6b21aab8292d1a` in **ap-south-1a**, both Healthy, port 3000 | Accepted | Best proof of two AZs. |
| `redacted/T4-01-self-healing-activity.jpg` | 4 | ASG Activity history: Terminating `i-00a9eb2edeb631f90` (cause: "taken out of service ... it has been terminated or stopped") and Launching `i-09f6b21aab8292d1a` ("launched in response to an unhealthy instance needing to be replaced"), both Successful, 2026-12-11T04:41:40Z | Accepted | Cause text is cut off at the right; completed in T4-02 and the text log. |
| `redacted/T4-02-self-healing-timestamps.jpg` | 4 | Same two rows scrolled right: termination start 10:41:40 +06, replacement launch start 10:41:42, ends 10:46:43 and 10:41:47 | Accepted | Also shows scale-out rows 2->3 and 3->4 above. |
| `redacted/T5-01-scale-out-activity.jpg` | 5 | Launches with cause: `AlarmHigh` ... desired **2 to 3** (04:55:32Z), **3 to 4** (04:56:32Z), **4 to 6** (05:01:32Z, two launches) | Accepted | Cause text partly cut off at the right. |
| `redacted/T5-02-scale-out-timestamps.jpg` | 5 | Timestamps for the same rows (10:56:39 start for 3->4, two 11:01:42 starts for 4->6, a 11:26:12 start for 6->5) | Accepted | Overlaps T5-01 by design (left and right halves of the table). |
| `redacted/T5-03-scale-in-activity-3to2-4to3-5to4.jpg` | 5 | Terminations with cause `AlarmLow` ... **3 to 2** (05:30:15Z), **4 to 3** (05:27:50Z), **5 to 4** (05:27:04Z) | Accepted | |
| `redacted/T5-04-scale-in-activity-6to5.jpg` | 5 | Termination of `i-0afe26e9387d24ce5`, cause `AlarmLow` ... **6 to 5** (05:26:04Z); below it the 4->6 launches | Accepted | |
| `redacted/T5-05-scale-in-timestamps-3to2-4to3.jpg` | 5 | Activity history (28): scale-in rows with start 11:30:21 and 11:27:59 | Accepted | |
| `redacted/T5-06-scale-in-timestamps-4to3-5to4-6to5.jpg` | 5 | Scale-in rows start 11:27:59, 11:27:10, 11:26:12 (end times 11:34:01, 11:33:13, 11:31:34) | Accepted | The 4->3 row also appears in T5-05 (overlap, not a duplicate). |
| `redacted/T5-07-cloudwatch-alarms-list.jpg` | 5 | CloudWatch Alarms (3): `AlarmLow` **In alarm**, `AlarmHigh` **OK**, actions enabled | Accepted, partial | Third alarm (`devops-lab-high-cpu`, not this project) is below the visible area. Banner "Metrics data not verified" is a console notice. |
| `redacted/T5-08-cloudwatch-alarmhigh-graph.jpg` | 5 | `AlarmHigh`: "CPUUtilization > 50 for 3 datapoints within 3 minutes", graph (UTC) peaking at about 100% | Accepted | |
| `redacted/T5-09-cloudwatch-alarmhigh-state-timeline.jpg` | 5 | `AlarmHigh` state timeline: green (OK), one red (In alarm) block about 04:55-05:07 UTC, then OK | Accepted | |
| `redacted/T5-10-cloudwatch-alarmlow-graph.jpg` | 5 | `AlarmLow`: "CPUUtilization < 35 for 15 datapoints within 15 minutes", same CPU spike, state In alarm | Accepted | |
| `redacted/T5-11-cloudwatch-alarmlow-state-timeline.jpg` | 5 | `AlarmLow` timeline: red before the load, green (OK) while loaded, red again from about 05:26 UTC | Accepted | Matches the alarm history (OK -> ALARM at 11:26:04 local). |

## 1b. Additional T3 console screenshots, `redacted/task3-*.png` (6 files)

| File | Task | What is visible | Status | Notes |
|---|---|---|---|---|
| `redacted/task3-launch-template-v5-golden-ami-redacted.png` | 3 | Launch template `BazarBD-Backend-9c146fca9af15fba3c64447c98` (`lt-065c615bc608e48ef`): default version 1, **version 5 selected**, created 2026-12-11T04:38:36Z, **AMI ID `ami-091252418b89d269b`**, `t3.micro` | Accepted | Proves the Golden AMI is in version 5. Two fields on the right are blacked out. The default version is 1; the ASG uses `$Latest`. |
| `redacted/task3-asg-health-check-configuration-redacted.png` | 3 | ASG Details: zones ap-south-1a and ap-south-1b with two subnets, **Health check type "EC2, ELB"**, **grace period 900** | Accepted | The console shows the type as "EC2, ELB", i.e. ELB checks are on. |
| `redacted/task3-asg-attached-target-group-redacted.png` | 3 | ASG Integrations tab: Load balancer target group `bazarbd-backend-tg`; capacity overview desired 2, limits 2-6 | Accepted | |
| `redacted/task3-target-group-health-check-config-redacted.png` | 3 | Target group Health checks tab: HTTP, path `/api/health`, traffic port, healthy threshold 2, unhealthy threshold 3, timeout 5 s, interval 30 s, success code 200 | Accepted for the **settings** | The header of this capture shows 0 healthy / 2 unhealthy (see the incident note, section 7); that is the live state at capture time and is not evidence of a healthy group. |
| `redacted/task3-target-group-targets-current-unhealthy-redacted.png` | incident | Registered targets: `i-0b655d883a5af230d` (1b) and `i-09f6b21aab8292d1a` (1a), both **Unhealthy** ("Health checks failed ..."), taken 2026-12-11 around 12:30 | Accepted as **incident evidence**; not Task 3 evidence | Do not use it to show a healthy target group; use `redacted/T3-04` and `redacted/T3-05` (taken earlier, both healthy). |
| `redacted/task3-asg-health-check-configuration-part1-capacity-redacted.png` | 3 | ASG Details tab: launch template, AMI `ami-091252418b89d269b`, version Latest, `t3.micro` | **Not publishable as is** | The "Owner" field still shows the account ID and IAM user name. Excluded from git. Needs a corrected redaction; the same facts are in the other T3 images. |

## 1c. T9 terminal screenshot, `redacted/T9-terraform-plan.png`

| File | Task | What is visible | Status | Notes |
|---|---|---|---|---|
| `redacted/T9-terraform-plan.png` | 9 | Tail of `terraform plan`: the S3 encryption resource block ("will be created"), then **"Plan: 12 to add, 0 to change, 0 to destroy."** and Terraform's note that no `-out` option was used, so nothing was saved or applied | Accepted for the **plan result** | Shows the plan only. `fmt -check` and `validate` are not visible in it; they are evidenced by the text log `../evidence/t9-terraform-validate-plan.txt`. No account ID is visible (the bucket name reads "known after apply"). |

## 2. Earlier terminal captures, `docs/screenshots/part-c/` (13 files)

| File | Task | What is visible | Status | Notes |
|---|---|---|---|---|
| `api-health-check-crud.png` | 3 (app answers) | `curl` POST /api/tasks 201, PATCH 200, DELETE 204 through the ALB, 2026-12-10 18:27-18:28 GMT | Accepted, partial | Shows prompt `User@DESKTOP-BDMKA4V`. Supporting evidence only. |
| `task-5-asg-baseline.png` | 3 / 5 baseline | `describe-auto-scaling-groups`: Desired 2, Max 6, two instances InService/Healthy | Accepted | Pre-AMI instance IDs. |
| `task-5-cpu-target-tracking-policy.png` | 3 | `describe-policies`: `BazarBD-CPU-Target-Tracking`, TargetTrackingScaling, `ASGAverageCPUUtilization`, 50.0 | Accepted | Only proof of the policy; no console view of it. |
| `task-5-asg-scaling-activity.png` | 3 / 4 | Min 2 / desired 2 / max 6, two InService instances, 10 setup-time activities (2026-12-10) | Accepted, partial | Setup events, not the Task 4 or 5 tests. |
| `task-5-asg-scaling-activity-history.png` | 5 (context) | 20 activities, 2026-12-10 16:51-18:15Z | Accepted, partial | Context only. |
| `task-5-asg-cloudwatch-capacity-metrics.png` | 5 baseline | `GroupTotalInstances`, 60 s, all 2.0 (2026-12-11 00:55-01:12 +06) | Accepted, partial | Flat baseline. |
| `task-5-asg-desired-capacity-history.png` | 5 baseline | Cropped datapoints, all 2.0; command not visible | Unclear | Cannot tell which metric it shows. |
| `task-5-asg-inservice-metrics.png` | 5 baseline | A `GroupDesiredCapacity` query, 2026-12-10T18:55-19:35Z, values 2.0 | Accepted, partial | **File name is misleading** (shows desired capacity, not in-service). |
| `task-5-cloudwatch-cpu.png` | 5 | Per-instance CPU for `i-0afe26e9387d24ce5`, 2026-12-10 18:00Z to 12-11 00:00Z; the highest value visible is about 37% (cropped) | Accepted, partial | Shows the earlier k6 runs stayed below the 50% target. |
| `task-5-k6-smoke-test.png` | 5 | k6 1 VU, 30 s: 29 requests, 0% failed, p95 70.49 ms | Accepted | |
| `task-5-k6-10-vus.png` | 5 | k6 10 VUs, 2 min: 1,143 requests, 0% failed, p95 130.83 ms | Accepted | |
| `task-5-k6-25-vus.png` | 5 | k6 25 VUs, 3 min: 4,285 requests, 0% failed, p95 107.07 ms | Accepted | |
| `task-5-k6-50-vus.png` | 5 | k6 50 VUs, 5 min: 14,305 requests, 0% failed, p95 95.11 ms | Accepted | |

## 3. Text evidence (`docs/evidence/`) and diagram
| File | Task | Content |
|---|---|---|
| `../architecture.png` | 1 | Generated diagram, CI/CD boxes dashed and labelled "planned" |
| `../evidence/task2-golden-ami-test.txt` | 2 | AMI, launch template v5, test-instance checks, no-secret addendum |
| `../evidence/task4-self-healing.txt` | 4 | Timeline with the one failed ALB sample at t+12 s; replacement healthy at 169 s |
| `../evidence/task5-scale-out.txt` | 5 | Scale-out 2->3->4->6 and later scale-in 6->5->4->3->2 with causes, alarm history, metric |

## 4. Evidence completeness by task

| Task | Rubric item | Evidence | Verdict |
|---|---|---|---|
| 1 | Diagram | `architecture.png` | **Accepted** |
| 2 | AMI ID and status | T2-01, T2-02 | **Accepted** |
| 2 | Test instance from the AMI starts and answers | text log only (the test instance was terminated, so no screenshot exists) | **Accepted, partial**: text evidence, no screenshot |
| 2 | What is in / out of the image | report and text addendum | Accepted (documentation) |
| 3 | ASG min/desired/max, 2 AZs | T3-01, T3-02, T3-05 | **Accepted** |
| 3 | Instances InService | T3-03 | **Accepted, partial** (columns cut off) |
| 3 | Target group healthy | `redacted/T3-04`, `redacted/T3-05` (taken while healthy) | **Accepted** (the later "unhealthy" capture is incident evidence, section 7) |
| 3 | Launch template uses the Golden AMI | `redacted/task3-launch-template-v5-golden-ami-redacted.png` (version 5, `ami-091252418b89d269b`); CLI log `../evidence/t3-launch-template-asg-cli.txt` | **Accepted** (default version is 1; ASG uses `$Latest` = 5) |
| 3 | ASG health check type ELB and grace period; target group attachment | `redacted/task3-asg-health-check-configuration-redacted.png` ("EC2, ELB", 900 s), `redacted/task3-asg-attached-target-group-redacted.png` (`bazarbd-backend-tg`), `redacted/task3-target-group-health-check-config-redacted.png` (`/api/health`, 200); same CLI log | **Accepted** |
| 3 | Scaling policy | CLI capture `task-5-cpu-target-tracking-policy.png` | **Accepted, partial** (no console view) |
| 3 | App API responds | `api-health-check-crud.png` (2026-12-10) | **Accepted, partial** |
| 4 | Termination and replacement in Activity history | T4-01, T4-02 | **Accepted** |
| 4 | Replacement healthy, service answering | text log; T3-04/T3-05 show healthy targets afterwards | **Accepted, partial**: no screenshot of the ALB answering after recovery, and none of the target group during recovery |
| 5 | Load test (tool, VUs, errors) | 4 k6 captures | **Accepted** |
| 5 | Baseline before load | `task-5-asg-baseline.png`, capacity metric captures | **Accepted, partial** |
| 5 | Scale-out with alarm cause | T5-01, T5-02, T5-07 to T5-09 | **Accepted** |
| 5 | Scale-in with alarm cause | T5-03 to T5-06, T5-07, T5-10, T5-11 | **Accepted** |
| 5 | CloudWatch CPU during the test | T5-08, T5-10 (alarm graphs show the spike) | **Accepted** |
| 5 | ALB TargetResponseTime | none | **Missing** (guide suggests it; optional) |
| 6 | Pipeline stages, CodeDeploy success | none | **Missing / Blocked**: CodeDeploy not activated |
| 7 | API version before/after a deployment | none | **Missing / Blocked** |
| 8 | New instance with latest revision, CodeDeploy event | none | **Missing / Blocked** |
| 9 | `terraform fmt -check` and `terraform validate` success | `../evidence/t9-terraform-validate-plan.txt` (real output, 2026-12-11 12:26, re-run 13:14: fmt exit 0, "Success! The configuration is valid.") | **Accepted**: text log (not visible in the screenshot) |
| 9 | `terraform plan` summary | `redacted/T9-terraform-plan.png` ("Plan: 12 to add, 0 to change, 0 to destroy.") and the same line in the text log; 12 CI/CD resources, nothing existing changed, **apply not executed** | **Accepted** |
| Cleanup | Resources destroyed | none | **Missing** (destroy not approved) |

## 5. Duplicates, overlaps, naming
- **Exact duplicates:** none among the 33 images checked by hash; the 6 additional PNGs were viewed individually.
- **Intentional overlaps** (not duplicates): T5-01/T5-02 and T5-03/T5-05 are the left and right halves of the same Activity table; T4-02 and T5-02 share rows; T5-05 and T5-06 share the 4->3 row; T5-08/T5-10 and T5-09/T5-11 are the same graph for the two alarms.
- **Cut-off text:** the cause column is cut at the right in T4-01, T5-01, T5-03, T5-04; the matching timestamp images and the text logs complete the picture.
- **Resolution:** all 20 new images are 894 x 567; text is readable but small.
- **Misleading file name:** `part-c/task-5-asg-inservice-metrics.png` shows desired capacity. Files were not renamed, so existing links stay valid.
- **Where they are used:** `README.md`, `docs/Final_Submission_Report.md` and `docs/Final_Submission_Report.pdf` embed redacted images only (README: T2-02, the three T3 console PNGs, T3-05, T4-01, T5-01, T5-03, T5-08, T5-10, plus T9 after this update; Final Report: T2-02, launch template, ASG health check, T3-05, T4-01, T5-01, T5-03, T5-08, T5-10, T9 and the outage-time target group capture). `docs/report.md` and `docs/evidence-checklist.md` cite them by name.

## 6. Still missing (manual screenshots)
No tool in my session can operate the AWS Console or photograph a terminal window, so these must be taken by you. The CLI/text logs above hold the same facts, but they are not screenshots.
- [x] **T9:** done (`redacted/T9-terraform-plan.png`). Optional: a second screenshot showing `terraform fmt -check -recursive` and `terraform validate` (their results are in the text log only).
- [ ] **T3 (corrected copy):** re-redact the "Owner" field of `task3-asg-health-check-configuration-part1-capacity` or leave it out; the other T3 images already cover the same facts.
- [ ] **T3 (healthy target group, optional):** the outage in section 7 is resolved and the target group has shown 2 healthy targets since 13:04; a fresh console capture of that (redacted before use) is possible but not required.
- [ ] **T4 (optional):** ALB `/api/health` answering after recovery.
- [ ] **T5 (optional):** ALB `TargetResponseTime` during the load.
- [ ] **Cleanup:** after an approved destroy, `cleanup-destroyed.png` plus the verification commands.
- [ ] **T6-T8:** only if CodeDeploy gets activated and those tasks are actually run.
When you take new console screenshots, hide the account menu (top-right) before capturing, or tell me and I will redact copies the same way.

## 7. Incident note: database outage on 2026-12-11 and its recovery
Full record: `docs/evidence/db-outage-recovery-2026-12-11.txt`. Summary, with confirmed facts kept apart from the probable cause.

**Confirmed (observed):**
- While the extra T3 screenshots were being taken, the database host ran out of memory. From about 12:21 its CPU was about 100% with very heavy disk reads; the kernel log (EC2 console output) shows the OOM killer killing `mysqld` four times (about 12:26-12:35). MySQL was down: TCP 3306 was refused, the ALB `/api/health` returned HTTP 503 `{"status":"error","database":"unreachable"}` and both targets were unhealthy. Security groups, EC2 status checks and request volume were normal.
- That is why `redacted/task3-target-group-targets-current-unhealthy-redacted.png` and `redacted/task3-target-group-health-check-config-redacted.png` show 0 healthy / 2 unhealthy: they are genuine captures taken **during the outage**.
- Recovery (authorised): EBS snapshot `snap-0a931feb4b1c9dcd0` of `vol-0cc967dfa6dbfc9ce` completed 12:56:04, then an EC2 reboot of `i-073df59bb313abad7` at 12:56:26. MySQL came back by itself (active, listening on 3306, InnoDB crash recovery finished).
- Verified afterwards: ALB `/api/health` HTTP 200 (first at 12:57:52, repeatedly since), target group 2/2 healthy from 13:04, ASG 2 InService across ap-south-1a and ap-south-1b, DB CPU back to 1.07% in the 13:00 five-minute point (it was about 100% before).

**Probable cause (inference, not fully proven):** Ubuntu's daily `apt-daily-upgrade` / `unattended-upgrade` run (started 06:25:43Z = 12:25:43 local; first OOM invoked by `localedef`) on a 1 GiB `t3.micro` that already holds about 440 MB in `mysqld`. I did not obtain the per-process memory table, so this is the best-supported explanation, not a certainty.

**Remaining risk:** memory is still tight (about 173 MB available) and the next automatic upgrade is scheduled for 2026-12-12 06:42 UTC (12:42 local). Nothing was changed to prevent a repeat.

**What this means for the screenshots:** the "healthy" target group evidence (`redacted/T3-04`, `redacted/T3-05`) was captured before the outage and the system is healthy again; the two "unhealthy" captures must not be used as proof of a healthy group, but they are honest evidence of the incident. No screenshot was added, edited or deleted for the recovery; the recovery evidence is text only.
