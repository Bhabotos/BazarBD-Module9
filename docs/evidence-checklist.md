# Evidence checklist

Legend: [x] captured and verified, [ ] missing. Text logs in `docs/evidence/` are real command output. Existing PNGs in `docs/screenshots/part-c/` are terminal captures. AWS Console screenshots (suggested filenames below) can only be taken by you.

| Task | Evidence | Status |
|---|---|---|
| 1 Architecture | `docs/architecture.png` | [x] |
| 2 Golden AMI | `docs/evidence/task2-golden-ami-test.txt` (AMI available, LT v5, test instance health) | [x] |
| 2 | Console: EC2 -> AMIs `BazarBD-Golden-AMI-v1` available -> `task-02-golden-ami.png` | [ ] |
| 3 LT/ASG/TG/policy | `task-5-asg-baseline.png`, `task-5-cpu-target-tracking-policy.png`, `api-health-check-crud.png` | [x] |
| 3 | Console: ASG (2 AZs, ELB health, min2/max6), Target group all healthy -> `task-03-asg.png` | [ ] |
| 4 Self-healing | `docs/evidence/task4-self-healing.txt` (one failed ALB sample at t+12 s, replacement healthy at 169 s) | [x] |
| 4 | Console: ASG Activity history -> `task-04-self-healing.png` | [ ] |
| 5 k6 | `task-5-k6-smoke-test.png`, `-10-vus`, `-25-vus`, `-50-vus` | [x] |
| 5 Scale-out | `docs/evidence/task5-scale-out.txt`: 2 -> 3 -> 4 -> 6, final Desired 6 / InService 6 / 6 targets healthy | [x] |
| 5 Scale-out | Console: ASG Activity history with the 04:55-05:01Z launches, `AlarmHigh` ALARM, CPU graph -> `task-05-scale-out.png` (do this while history is still shown; it is also in the CLI output) | [ ] |
| 5 Scale-in | Not observed. Only the 2026-12-10 manual 2->3 then automatic `AlarmLow` 3->2 exists (see `task5-scale-out.txt`) | [ ] NOT OBSERVED |
| 6 CodePipeline/CodeDeploy | Pipeline run and deployment success | [ ] BLOCKED: CodeDeploy not activated |
| 7 Zero downtime | Request loop with status + version across a v1 -> v2 deploy | [ ] BLOCKED (needs 6) |
| 8 New instance revision | New instance reports latest version; CodeDeploy event | [ ] BLOCKED (needs 6) |
| 9 Terraform | fmt/validate pass; plan = 12 add, 0 change, 0 destroy (CI/CD only) | [x] code and plan; apply of CI/CD pending |
| 9 | Console or terminal capture of `terraform plan` -> `task-09-terraform.png` | [ ] |
| Cleanup | `terraform destroy` output + verification commands -> `cleanup-destroyed.png` | [ ] after approval |
| Docs | `README.md`, `docs/report.md` (Parts A, B, Tasks 1-9, reflection), cleanup inventory | [x] |
