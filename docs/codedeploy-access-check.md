# CodeDeploy access check (SubscriptionRequiredException)

## Symptom
Every CodeDeploy API call made with the `terraform` profile (IAM user `terraform_user`, account <ACCOUNT_ID>) fails in ap-south-1 and us-east-1, including read-only calls such as `list-applications` and `list-deployment-configs`:

```
SubscriptionRequiredException: The AWS Access Key Id needs a subscription for the service
```

CodePipeline and CodeBuild, by contrast, return a normal `AccessDenied` (missing IAM permission). So the CodeDeploy error is **not an IAM policy problem**: the request is rejected before IAM evaluation, which means the service is not enabled for this account/credential. No IAM change will fix it.

## Console steps (sign in as the account root user or an administrator)
1. Open https://ap-south-1.console.aws.amazon.com/codesuite/codedeploy/applications (region **Asia Pacific (Mumbai)**).
   - Page loads normally with "Create application": CodeDeploy is enabled for the account in the console. Go to step 4.
   - Page shows a subscription / "sign up" / verification message: the account is not activated for the service. Go to step 2.
2. Billing and Cost Management -> **Account** (or Billing preferences): confirm the account is fully verified (payment method valid, phone verified) and check the **account plan**. A Free-plan account can have some services unavailable until it is upgraded to a paid plan.
3. If everything is verified and the console still blocks CodeDeploy, open **Support Center -> Create case -> Account and billing**, Service: *Account*, Category: *Other account issues*. Text to use:
   > CodeDeploy API calls in ap-south-1 return SubscriptionRequiredException ("The AWS Access Key Id needs a subscription for the service") for account <ACCOUNT_ID>. Please activate AWS CodeDeploy for this account.
4. Prove access from the CLI, using an admin or root-created access key (do not put it in the repo):
   ```powershell
   aws deploy list-applications --region ap-south-1 --profile <admin-profile>
   ```
   Expected when working: `{ "applications": [] }`.
5. Re-run the same command with `--profile terraform`. If admin works but `terraform_user` still returns SubscriptionRequired, the old access key predates the activation: create a **new access key** for `terraform_user` (IAM -> Users -> terraform_user -> Security credentials), update the `terraform` profile (`aws configure --profile terraform`), and deactivate the old key.
6. The policy file contains the placeholder `<ACCOUNT_ID>`. Create a filled copy outside the repo, then attach that copy:
   ```powershell
   $acct = aws sts get-caller-identity --query Account --output text --profile <admin-profile>
   (Get-Content docs\terraform-user-cicd-policy.json -Raw).Replace('<ACCOUNT_ID>', $acct) | Set-Content $env:TEMP\bazarbd-cicd-policy.json
   ```
   Attach that filled copy to `terraform_user` (IAM -> Users -> terraform_user -> Add permissions -> Create inline policy -> JSON) so Terraform can create the CodeDeploy, CodePipeline, connection and IAM role resources. Do not use the raw repo file.

## What to tell me
Reply with the result of step 4/5 (the CLI output, no keys). Only then will the 12-resource CI/CD plan be applied.

## If CodeDeploy cannot be enabled in time
Tasks 6-8 require CodeDeploy; there is no honest substitute. I would document the block, keep the validated Terraform/appspec/scripts in the repo, and mark Tasks 6-8 as not completed rather than faking evidence.
