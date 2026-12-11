# Cleanup inventory (BazarBD Module 9)

Audited 2026-12-11, account <ACCOUNT_ID>, ap-south-1. Nothing below has been deleted yet.

## A. Removed by `terraform destroy` (Terraform-managed, 32 in state today; +12 if the CI/CD plan is applied)
| Resource | Notes |
|---|---|
| ASG `BazarBD-Backend-ASG`, scaling policy, launch template | Currently 2 instances (scaled back from 6 by the policy at 11:26-11:30 local on 2026-12-11). ASG destroy terminates them and their root EBS volumes (delete_on_termination = true); policy alarms are removed with the policy |
| ALB `bazarbd-alb`, listener, target group `bazarbd-backend-tg` | See the Elastic IP table below: two untagged EIPs are attached to the ALB's network interfaces but are NOT in Terraform state; verify after destroy |
| NAT Gateway + Elastic IP `BazarBD-NAT-EIP` | Biggest hourly cost; destroy it first if cleaning by hand |
| Database EC2 `BazarBD-Database-EC2` + volume | **Data is lost**; the schema is in `database/schema.sql` |
| Golden AMI `ami-091252418b89d269b` + snapshot `snap-0f806e70ecee9c053` | `aws_ami_from_instance` deregisters the image and deletes its snapshot; verify afterwards |
| Stopped builder `BazarBD-Golden-AMI-Builder` (`i-0ca73ccad1f519863`) + its 20 GB volume | Costs only EBS while stopped |
| VPC, 6 subnets, IGW, route tables, 3 security groups | |
| Inline policy `BazarBD-Read-Database-Password` on the EC2 role | Policy only; the role itself is manual (see B) |
| If CI/CD applied: CodeDeploy app/group + service role, CodePipeline + role + policy, CodeStar connection, `bazarbd-pipeline-artifacts-...` bucket (force_destroy), EC2 role policy `BazarBD-Read-Pipeline-Artifacts` | |

### Elastic IP verification (2026-12-11, `describe-addresses` + `describe-network-interfaces`)
| Allocation ID | Association ID | Public IP | Attached to | In Terraform state? | Cleanup |
|---|---|---|---|---|---|
| `eipalloc-04d0d2dde2bfad50a` | `eipassoc-04ee0760e9f213145` | 13.126.133.51 | ENI `eni-03a4912783164c5d0` = NAT gateway `nat-0e84903a715e46f56`; tag `BazarBD-NAT-EIP` | Yes (`aws_eip.nat`) | `terraform destroy` |
| `eipalloc-0433382842ec798e4` | `eipassoc-0f6dfc7c02f896b28` | 15.252.31.253 | ENI `eni-0e90701c9a163c138`, description `ELB app/bazarbd-alb/...`, requester-managed, subnet 10.0.2.x | **No** (untagged) | see note |
| `eipalloc-0051dc6a899bd1c2c` | `eipassoc-0a428dcda688879f3` | 43.204.158.0 | ENI `eni-0359f4a33ec188c06`, description `ELB app/bazarbd-alb/...`, requester-managed, subnet 10.0.1.x | **No** (untagged) | see note |

Both public IPs of the last two rows are the addresses the ALB DNS name resolves to. They are real allocations in this account, but who allocated them could not be verified (CloudTrail lookup is denied for `terraform_user`). They are attached to ALB-managed interfaces, so expect them to be released with the ALB; **do not assume it**. After the destroy, run `aws ec2 describe-addresses`; if either allocation remains, release it (`aws ec2 release-address --allocation-id <id>`) only after confirming it is unassociated.

## B. Created manually, NOT removed by `terraform destroy`
| Resource | Cleanup (after the destroy completes) |
|---|---|
| IAM role `BazarBD-EC2-Role` + instance profile of the same name | `aws iam remove-role-from-instance-profile`, `delete-instance-profile`, then delete the role (steps below) |
| Managed policy attachment `AmazonSSMManagedInstanceCore` on that role | `aws iam detach-role-policy` |
| Inline policy `BazarBD-Download-Backend-Artifact` on that role | `aws iam delete-role-policy` |
| S3 bucket `bazarbd-deployment-<ACCOUNT_ID>-ap-south-1` (1 object `releases/backend-deployment.zip`, not versioned) | `aws s3 rb s3://bazarbd-deployment-<ACCOUNT_ID>-ap-south-1 --force` |
| SSM parameter `/bazarbd/prod/db_password` | `aws ssm delete-parameter --name /bazarbd/prod/db_password` |
| **EBS snapshot `snap-0a931feb4b1c9dcd0`** (DB recovery backup of `vol-0cc967dfa6dbfc9ce`, created 2026-12-11, 20 GB, encrypted) | `aws ec2 delete-snapshot --snapshot-id snap-0a931feb4b1c9dcd0 --region ap-south-1 --profile terraform` (not in Terraform; `terraform destroy` will NOT remove it; keep it until you are sure the database is not needed) |
| GitHub App authorisation for the AWS connection (only if the connection was authorised) | GitHub -> Settings -> Applications -> Installed GitHub Apps -> AWS Connector -> Uninstall |

`terraform_user` currently lacks `iam:ListRoles` and `ssm:*Parameter` rights, so the IAM and SSM deletions may need an admin profile or the console.

```powershell
$acct = aws sts get-caller-identity --query Account --output text --profile terraform
$r='BazarBD-EC2-Role'
aws iam remove-role-from-instance-profile --instance-profile-name $r --role-name $r --profile terraform
aws iam delete-instance-profile --instance-profile-name $r --profile terraform
aws iam detach-role-policy --role-name $r --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore --profile terraform
aws iam delete-role-policy --role-name $r --policy-name BazarBD-Download-Backend-Artifact --profile terraform
aws iam delete-role --role-name $r --profile terraform
aws s3 rb "s3://bazarbd-deployment-$acct-ap-south-1" --force --profile terraform
aws ssm delete-parameter --name /bazarbd/prod/db_password --region ap-south-1 --profile terraform
```
Order matters: delete the role only after `terraform destroy`, otherwise the EC2 instances and policies that reference it fail to destroy cleanly.

## C. Not part of this project: do not touch
`bhabotos-module8-terraform-state-<ACCOUNT_ID>`, `bhabotos-static-site-2026`, `shopnest-devops-lab-<ACCOUNT_ID>` (S3), CloudWatch alarm `devops-lab-high-cpu`, the default VPC `vpc-0ea6ad6c03223612a`.

## D. Kept locally / on GitHub (never deleted)
Project folder, Terraform code, reports, screenshots, GitHub repo `BazarBD-Module9`, and the state backups in `D:\DevOps-Projects\BazarBD-Module9-state-backup\` (take a fresh backup right before the destroy).

## E. Post-destroy verification
```powershell
terraform state list                       # empty
aws ec2 describe-instances --query "Reservations[].Instances[?State.Name!='terminated'].InstanceId" --region ap-south-1 --profile terraform
aws ec2 describe-volumes --region ap-south-1 --profile terraform --query "Volumes[].VolumeId"
aws ec2 describe-images --owners self --region ap-south-1 --profile terraform
aws ec2 describe-snapshots --owner-ids self --region ap-south-1 --profile terraform
aws ec2 describe-nat-gateways --filter Name=state,Values=available --region ap-south-1 --profile terraform
aws ec2 describe-addresses --region ap-south-1 --profile terraform
aws elbv2 describe-load-balancers --region ap-south-1 --profile terraform
```

## F. Destroy plan review (2026-12-11, review only, NOT applied)
`terraform plan -destroy` (read-only) produced **0 to add, 0 to change, 31 to destroy**. The plan file was saved outside the repository and deleted again, so nothing can be applied from it by accident. All 31 are `aws_*` resources of this project:
`aws_ami_from_instance.golden`, `aws_autoscaling_group.backend`, `aws_autoscaling_policy.cpu_target_tracking`, `aws_eip.nat`, `aws_iam_role_policy.bazarbd_ssm_parameter` (inline policy only, not the role), `aws_instance.database`, `aws_instance.golden_builder`, `aws_internet_gateway.main`, `aws_launch_template.backend`, `aws_lb.main`, `aws_lb_listener.http`, `aws_lb_target_group.backend`, `aws_nat_gateway.main`, 2 route tables, 6 route table associations, 3 security groups, 6 subnets, `aws_vpc.main`.
Not in the plan, so not removed by Terraform: IAM role + instance profile `BazarBD-EC2-Role` and its managed and `BazarBD-Download-Backend-Artifact` policies, the application S3 bucket, the SSM parameter, the two untagged ALB-attached EIPs (see the EIP table above) and anything from the unapplied CI/CD plan (nothing exists for it yet).

## G. State of AWS on 2026-12-11 ~12:00 (read-only check; the backend instance IDs and the snapshot count changed later, see section I)
- ASG: 2 instances (`i-09f6b21aab8292d1a` in 1a, `i-0b655d883a5af230d` in 1b); database `i-073df59bb313abad7` running; builder `i-0ca73ccad1f519863` stopped.
- EBS: 4 volumes of 20 GB (2 backend, database, builder). Snapshot: `snap-0f806e70ecee9c053` (the AMI).
- EIPs: same three as in the table above, unchanged.
- Cost still accruing: 3 running t3.micro, ALB, NAT gateway + its EIP, 4 EBS volumes, 1 snapshot.

## H. Cleanup checklist (do nothing until separately approved)
1. [ ] Take the remaining console screenshots first (list in `docs/screenshots/SCREENSHOT-INDEX.md`); once resources are deleted they cannot be recreated as evidence.
2. [ ] Decide about CodeDeploy: if it gets activated and Tasks 6-8 will be attempted, do that BEFORE destroying. Applying the 12-resource plan adds resources that the destroy must also remove.
3. [ ] Fresh state backup: copy `terraform/terraform.tfstate*` to a new folder under `D:\DevOps-Projects\BazarBD-Module9-state-backup\`.
4. [ ] Re-run `terraform plan -destroy` and compare with section F (expect the same 31, plus the CI/CD resources if they were applied).
5. [ ] Explicit approval -> `terraform destroy`.
6. [ ] Manual cleanup in this order (section B commands): instance profile and role, application S3 bucket, SSM parameter; GitHub AWS-connector authorisation if one was created.
7. [ ] Run the verification commands in section E; check specifically that the two untagged EIPs are gone and, if not, release them only after confirming they are unassociated.
8. [ ] Save the destroy and verification output as `cleanup-destroyed.png` / text evidence in `docs/`.
9. [ ] Keep: the project folder, the GitHub repository, reports, screenshots, Terraform code and the state backups.
Do not touch: the module-8 state bucket, `bhabotos-static-site-2026`, `shopnest-devops-lab-*`, alarm `devops-lab-high-cpu`, the default VPC.

## I. Update after the database recovery (2026-12-11 ~13:05)
Source: `docs/evidence/db-outage-recovery-2026-12-11.txt`.
- **New manual resource:** EBS snapshot `snap-0a931feb4b1c9dcd0` (source volume `vol-0cc967dfa6dbfc9ce`, tags Project=BazarBD, Purpose=pre-reboot-recovery-backup). It is outside Terraform and is not in the destroy plan. Snapshots owned by the account are now 2: this one and `snap-0f806e70ecee9c053` (the Golden AMI, which `terraform destroy` removes with the AMI).
- **Backend instances changed:** the ASG replaced the unhealthy ones during the incident. Current members: `i-047fac08da572cdf8` (ap-south-1a) and `i-087d251c79e791e5a` (ap-south-1b), both InService/Healthy. Any older instance ID in earlier notes is historical.
- **Database instance** `i-073df59bb313abad7` was rebooted once (12:56:26). Same instance, same volume, same private IP `10.0.21.172`; the destroy plan (31 resources) is unchanged by the incident.
- **Cleanup checklist additions:** after `terraform destroy` and the manual deletions in section B, also delete the snapshot above (or decide to keep it), and add `aws ec2 describe-snapshots --owner-ids self` to the verification step (it is already in section E).
- **Timing risk:** the database host has 1 GiB RAM and about 173 MB available after the reboot; the next automatic upgrade run is scheduled for 2026-12-12 06:42 UTC (12:42 local). Finishing the final cleanup before then avoids a repeat; otherwise a bigger instance or lower MySQL memory use is needed (needs approval, not done).
