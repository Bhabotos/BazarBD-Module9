# Cleanup inventory (BazarBD Module 9)

Audited 2026-12-11, account <ACCOUNT_ID>, ap-south-1. Nothing below has been deleted yet.

## A. Removed by `terraform destroy` (Terraform-managed, 32 in state today; +12 if the CI/CD plan is applied)
| Resource | Notes |
|---|---|
| ASG `BazarBD-Backend-ASG`, scaling policy, launch template | Currently 6 instances (scale-out not yet reversed). ASG destroy terminates them and their root EBS volumes (delete_on_termination = true); policy alarms are removed with the policy |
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
