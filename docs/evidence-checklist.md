# Evidence checklist

Legend: [x] captured and verified, [ ] not available. Text logs in `docs/evidence/` are real command output. Only the redacted console screenshots in `docs/screenshots/redacted/` are published; the terminal captures in `docs/screenshots/part-c/` contain no account ID. What each image shows: `docs/screenshots/SCREENSHOT-INDEX.md`.

| Task | Evidence | Status |
|---|---|---|
| 1 Architecture | `docs/architecture.png` | [x] Completed |
| 2 Golden AMI | `redacted/T2-01`, `redacted/T2-02` (AMI ID, name, Available, created 10:27 GMT+6); text log `docs/evidence/task2-golden-ami-test.txt` (test instance, no-secret proof) | [x] Completed |
| 3 Launch template, ASG, target group, scaling policy | `redacted/task3-launch-template-v5-golden-ami-redacted.png`, `redacted/task3-asg-health-check-configuration-redacted.png`, `redacted/task3-asg-attached-target-group-redacted.png`, `redacted/T3-01` to `T3-05`, `redacted/task3-target-group-health-check-config-redacted.png`; CLI log `docs/evidence/t3-launch-template-asg-cli.txt`; policy: `part-c/task-5-cpu-target-tracking-policy.png` | [x] Completed |
| 4 Self-healing | `redacted/T4-01`, `redacted/T4-02`; log `docs/evidence/task4-self-healing.txt` (one failed ALB sample at t+12 s, replacement healthy at 169 s) | [x] Completed |
| 5 k6 load test | `part-c/task-5-k6-smoke-test.png`, `-10-vus`, `-25-vus`, `-50-vus` (0% failed) | [x] Completed |
| 5 Scale-out 2->3->4->6 | `redacted/T5-01`, `T5-02`, `T5-07`, `T5-08`, `T5-09`; log `docs/evidence/task5-scale-out.txt` | [x] Completed |
| 5 Scale-in 6->5->4->3->2 | `redacted/T5-03` to `T5-06`, `T5-10`, `T5-11`; addendum in `task5-scale-out.txt` (found in the ASG history after live monitoring had stopped, not in the minute log) | [x] Completed (documented from AWS history) |
| 6 CodePipeline / CodeDeploy | none; CodeDeploy `SubscriptionRequiredException`, CodePipeline `AccessDeniedException` (`docs/codedeploy-access-check.md`) | [ ] Blocked |
| 7 Zero-downtime v1 -> v2 | none | [ ] Not tested (needs Task 6) |
| 8 New instance gets latest revision | none | [ ] Not tested (needs Task 6) |
| 9 Terraform | `redacted/T9-terraform-plan.png` (end of `terraform plan`: 12 to add, 0 to change, 0 to destroy); log `docs/evidence/t9-terraform-validate-plan.txt` (`fmt -check` exit 0, `validate` success, `plan`) | [x] fmt, validate and plan completed; **apply not executed** |
| Database outage and recovery | `docs/evidence/db-outage-recovery-2026-12-11.txt` (snapshot, reboot, MySQL recovery, ALB 200, 2/2 healthy; cause is probable, not proven); outage-time capture `redacted/task3-target-group-targets-current-unhealthy-redacted.png` | [x] Documented |
| Documentation | `README.md`, `docs/report.md`, `docs/Final_Submission_Report.md` and `.pdf`, `docs/screenshots/SCREENSHOT-INDEX.md`, `docs/cleanup-inventory.md` | [x] |
| Cleanup | `terraform destroy` output and verification commands | [ ] Not done (needs explicit approval) |

Known gaps: no screenshots for Tasks 6-8 (blocked); no screenshot of the terminated Task 2 test instance (text log only); `redacted/task3-asg-health-check-configuration-part1-capacity-redacted.png` still shows the account ID and is excluded from git; the Final Report PDF and Part A/B PDF were verified by measuring text and image positions, not by viewing rendered pages.
