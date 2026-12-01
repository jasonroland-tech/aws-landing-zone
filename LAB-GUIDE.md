# Lab guide: AWS multi account landing zone

**Scenario:** Lakeview Health is moving its patient portal to AWS. Before any app is built, the platform team needs a foundation: separate accounts, guardrails nobody can switch off, an audit trail of every API call, and sign in through Okta.

**Three parts, 35 to 45 minutes each. Cost:** about $0 (CloudTrail's first organization trail is free for management events; S3 logs cost pennies; the first two budgets are free).

📸 = screenshot for the README. Redact account IDs, the organization ID and your emails.

## Before you start

**Accounts**
- [ ] **The AWS organization from the Okta to AWS lab.** The new AWS sign up's "advanced features" already created it with three accounts: **Management**, **Identity Delegated Admin** (runs IAM Identity Center, home Region us-east-1) and a workload account. Root MFA is on, and Identity Center trusts Okta.
- [ ] **Two new email addresses** for the new accounts. Gmail plus addressing works: `you+lz-logs@gmail.com` and `you+lz-dev@gmail.com`.

**Software on your Mac** (VS Code's terminal)
| Tool | Check | Install |
| --- | --- | --- |
| Terraform 1.10+ | `terraform -version` | `brew install hashicorp/tap/terraform` |
| AWS CLI v2 | `aws --version` | `brew install awscli` |

**An admin identity for yourself, from Okta.** Use a Lakeview user (`jason.roland@lakeviewhealth.example`), not a personal or business login, so it's the name AWS and CloudTrail record.
1. Okta: create the user (password set by admin), a group `AWS-Platform-Admins` with that user, assign the group to the AWS IAM Identity Center app, and **Push Groups**.
2. AWS, signed in to the **management account** (Identity Center, us-east-1): Permission sets > Create > Predefined > **AdministratorAccess**, name `LakeviewPlatformAdmin`, 1 hour session. AWS accounts > management account > Assign > `AWS-Platform-Admins` > `LakeviewPlatformAdmin`. 📸
*Why from the management account:* a delegated administrator can't grant access to the management account. Only the management account can.

**Sign in from the terminal without access keys.**
```bash
aws configure sso --profile lakeview-mgmt      # session lakeview, start URL = access portal URL, SSO region us-east-1, default region us-east-2
aws sts get-caller-identity --profile lakeview-mgmt
```
📸 the Arn showing `AWSReservedSSO_LakeviewPlatformAdmin` and your Lakeview user.
*Why:* no long lived access keys on your laptop. The CLI gets short term credentials through Okta and Identity Center.

**If the browser shows Okta "400 Bad SAML request":** AWS has two sets of sign in addresses (dual stack and IPv4). Okta's AWS app must list the ACS URL for the access portal you start from. Pick one set and use it everywhere: in Identity Center > Settings > Identity source > Manage authentication, copy the ACS URL from the same tab (Dual stack or IPv4 only) as your start URL into Okta's **AWS SSO ACS URL**.

```bash
cd ~/Desktop/"Jason Github Labs"
git clone https://github.com/jasonroland-tech/aws-landing-zone.git && cd aws-landing-zone
export AWS_PROFILE=lakeview-mgmt
```

## Part 1: Organization, accounts and guardrails (40 min)

**1. Discover what already exists.** Read only; changes nothing.
```bash
aws organizations describe-organization --query "Organization.[Id,FeatureSet]" --output text
aws organizations list-accounts --query "Accounts[].[Name,Status]" --output table
aws organizations list-roots --query "Roots[0].PolicyTypes[?Status=='ENABLED'].Type" --output table
aws organizations list-aws-service-access-for-organization --query "EnabledServicePrincipals[].ServicePrincipal" --output table
```
*Why:* Terraform owns the organization's list of trusted services and policy types. Anything missing from the code gets switched off on apply, including Identity Center. The services found here are in `existing_service_access_principals` in [`variables.tf`](stacks/01-organization/variables.tf); add any policy types found to `existing_policy_types` in your tfvars.

**2. Prepare the stack.**
```bash
cd stacks/01-organization
cp terraform.tfvars.example terraform.tfvars     # new account emails, the two existing accounts' emails, budget email
aws organizations list-accounts --query "Accounts[].[Name,Id,Email]" --output table   # IDs and emails for the imports (don't screenshot)
terraform init
```

**3. Import what exists.** Terraform should manage these, not create duplicates.
```bash
terraform import aws_organizations_organization.this <org id>
terraform import aws_organizations_account.identity_admin <identity delegated admin account id>
terraform import aws_organizations_account.sandbox <workload account id>
```
*Why:* importing is how teams bring things that were clicked into existence under code. The two imported accounts have `prevent_destroy`, so Terraform can move them into OUs but never close them.

**4. Plan, read, apply.**
```bash
terraform plan
```
Read the plan before applying. Expect: 2 OUs, 2 new accounts, 2 accounts **moved** (updated in place, not replaced), 4 SCPs + 1 tag policy and their attachments, 1 budget, and the organization updated in place to add CloudTrail. **Stop if the organization shows any service or policy type being removed.**
```bash
terraform apply
```
Creating the accounts takes a few minutes. 📸 the `Apply complete!` line and `accounts_by_ou`, then AWS Organizations > AWS accounts showing the Security and Workloads OUs.

**What you built:**
| Piece | Why |
| --- | --- |
| Management account | Only billing and the organization. No workloads ever run here |
| Identity Delegated Admin (existing, Security OU) | Runs IAM Identity Center day to day, so identity work stays out of the management account |
| Sandbox (existing, Workloads OU) | The Okta to AWS lab account, now under the same guardrails |
| Log Archive account | Holds audit logs where the people who run apps can't delete them |
| Dev account | Where the next projects deploy. Isolated: a mistake here can't touch logs or billing |
| 4 SCPs on both OUs | Guardrails that even an account admin can't override |
| Tag policy | Standard tag keys and values (Environment, Owner, Project, DataClass) across every account, in report mode first |
| Budget | Emails you at 50% spent and when the month is forecast to go over |

Confirm the budget email subscription if AWS sends one.

## Part 2: Prove the guardrails and turn on the audit trail (35 min)

**5. A profile for the dev account.** Use your dev account ID from `terraform output dev_account_id`:
```bash
aws configure set role_arn arn:aws:iam::DEV_ACCOUNT_ID:role/OrganizationAccountAccessRole --profile lakeview-dev-breakglass
aws configure set source_profile lakeview-mgmt --profile lakeview-dev-breakglass
aws configure set region us-east-2 --profile lakeview-dev-breakglass
aws configure set role_session_name <your.name>-breakglass --profile lakeview-dev-breakglass   # so CloudTrail shows who used break glass
aws sts get-caller-identity --profile lakeview-dev-breakglass    # Arn ends in OrganizationAccountAccessRole/<your.name>-breakglass
```
*What this is:* the role AWS Organizations put in every new account. Real teams treat it as break glass access and use Identity Center for daily work (Part 3).

**6. Try to break the rules.** Each of these runs as a full admin in the dev account:
```bash
aws ec2 describe-vpcs --region us-east-2 --profile lakeview-dev-breakglass     # works: allowed region
aws ec2 describe-vpcs --region us-west-1 --profile lakeview-dev-breakglass     # denied: region guard
aws organizations leave-organization --profile lakeview-dev-breakglass         # denied: can't leave
```
The denied calls say **"with an explicit deny in a service control policy."** 📸 both errors.
*Why it matters:* an attacker with admin in dev still can't spin up crypto miners in another region or pull the account out of the organization's controls.

**7. Turn on the organization trail.**
```bash
cd ../02-logging
cp terraform.tfvars.example terraform.tfvars     # log archive account ID
terraform init && terraform apply
```
Terraform makes the bucket **inside the Log Archive account** (through the second provider block) and the trail in the management account. One trail now records every API call in every account, including accounts created later.

**8. Find your denied call in the Log Archive.** CloudTrail event history is kept per Region, so the obvious move is `aws cloudtrail lookup-events --region us-west-1`. Try it: the region guard denies that too. Even *reading* logs is blocked outside the allowed Regions. 📸 that error, it's a nice proof.

That is exactly why the organization trail exists: it copies every Region's events from every account into one bucket in the Log Archive account. Read the evidence there.

First, repeat the denied call so it happens after the trail was turned on:
```bash
aws ec2 describe-vpcs --region us-west-1 --profile lakeview-dev-breakglass
```
Then a break glass profile for the Log Archive account (ID from `terraform output` in 01-organization):
```bash
aws configure set role_arn arn:aws:iam::LOG_ARCHIVE_ACCOUNT_ID:role/OrganizationAccountAccessRole --profile lakeview-logs-breakglass
aws configure set source_profile lakeview-mgmt --profile lakeview-logs-breakglass
aws configure set region us-east-2 --profile lakeview-logs-breakglass
aws configure set role_session_name <your.name>-breakglass --profile lakeview-logs-breakglass
```
Wait 5 to 15 minutes for CloudTrail to deliver the file, then search it:
```bash
python3 ../../scripts/find-event.py --bucket lakeview-org-cloudtrail-LOG_ARCHIVE_ACCOUNT_ID --org ORG_ID --account DEV_ACCOUNT_ID --region us-west-1 --event DescribeVpcs --profile lakeview-logs-breakglass
```
It prints the event with `errorCode` Client.UnauthorizedOperation (EC2's name for access denied), the "explicit deny in a service control policy" message, and **who**: the break glass role with your session name. The guardrail stopped it, and the audit trail recorded who tried, in an account the dev admin can't touch. 📸
📸 the bucket in the S3 console too (signed in to the Log Archive account), showing `AWSLogs/<org-id>/<account>/CloudTrail/<region>/`.

## Part 3: Okta sign in to the dev account (40 min)

**9. Create the groups in Okta.**
- `AWS-Dev-Admins`: you and Cara. `AWS-Dev-ReadOnly`: Ava.
- In the **AWS IAM Identity Center** app from the Okta lab: Assignments > assign both groups. Push Groups > push both. Confirm they appear in Identity Center > Groups.

**10. Apply the access stack.**
```bash
cd ../03-access
cp terraform.tfvars.example terraform.tfvars     # dev account ID
terraform init && terraform apply
```
| Permission set | Who | Session | Notes |
| --- | --- | --- | --- |
| Lakeview-Dev-Admin | AWS-Dev-Admins | 1 hour | Admin in dev only |
| Lakeview-Dev-ReadOnly | AWS-Dev-ReadOnly | 4 hours | Read only, plus a deny on reading secrets and S3 objects |

**11. Test as Ava.** First give her something to fail on, a fake secret in dev:
```bash
aws secretsmanager create-secret --name lakeview/test-db-password --secret-string not-a-real-password --region us-east-2 --profile lakeview-dev-breakglass
```
Private window > Okta as Ava > AWS tile > lakeview-dev > Lakeview-Dev-ReadOnly, Region **us-east-2**. She can open the EC2 and Secrets Manager pages and see the secret's name, but **Retrieve secret value** fails with an explicit deny. 📸
Then delete the secret (about $0.40 a month if left):
```bash
aws secretsmanager delete-secret --secret-id lakeview/test-db-password --force-delete-without-recovery --region us-east-2 --profile lakeview-dev-breakglass
```
*Why the extra deny:* AWS's ReadOnlyAccess policy can read data, not just settings. Support and auditors need to see configuration, not patient data.

**12. Your daily profile for the next projects.**
```bash
aws configure sso --profile lakeview-dev     # pick lakeview-dev > Lakeview-Dev-Admin
aws sts get-caller-identity --profile lakeview-dev
```
From now on, projects deploy into dev with `AWS_PROFILE=lakeview-dev`.

**13. Push.** `terraform fmt -recursive`, then `git add . && git commit -m "Landing zone built" && git push`. Check that `.tfvars` and `.tfstate` files are not in `git status`.

## Keep it running

The next projects deploy into `lakeview-dev`. Don't destroy this stack until you're done with the whole series. When you do: run `terraform destroy` in `03-access`, then `02-logging` (empty the bucket first), then `01-organization`, which closes the two accounts. AWS keeps closed accounts suspended for 90 days.
