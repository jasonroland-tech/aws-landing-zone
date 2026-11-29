# Lab guide: AWS multi account landing zone

**Scenario:** Lakeview Health is moving its patient portal to AWS. Before any app is built, the platform team needs a foundation: separate accounts, guardrails nobody can switch off, an audit trail of every API call, and sign in through Okta.

**Three labs, 35 to 45 minutes each. Cost:** about $0 (CloudTrail's first organization trail is free for management events; S3 logs cost pennies; the first two budgets are free).

📸 = screenshot for the README. Redact account IDs, the organization ID and your emails.

## Before you start

**Accounts**
- [ ] **AWS account from the Okta to AWS lab.** It becomes the **management account**. Root MFA is on, and IAM Identity Center is enabled with Okta.
- [ ] **Two new email addresses** for the new accounts. Gmail plus addressing works: `you+lz-logs@gmail.com` and `you+lz-dev@gmail.com`.

**Software on your Mac**
| Tool | Check | Install |
| --- | --- | --- |
| Terraform 1.10+ | `terraform -version` | `brew install hashicorp/tap/terraform` |
| AWS CLI v2 | `aws --version` | `brew install awscli` |

**Sign in from the terminal without access keys.**
1. Identity Center (management account) > Permission sets > Create > Predefined > **AdministratorAccess**. Then AWS accounts > your management account > Assign users > **you** > AdministratorAccess.
2. In the terminal:
```bash
aws configure sso --profile lakeview-mgmt      # start URL = your AWS access portal URL, region us-east-2
aws sts get-caller-identity --profile lakeview-mgmt
export AWS_PROFILE=lakeview-mgmt
```
*Why:* no long lived access keys on your laptop. The CLI gets short term credentials from Identity Center, the same way people sign in.

```bash
cd ~/Desktop/"Jason Github Labs"
git clone https://github.com/jasonroland-tech/aws-landing-zone.git && cd aws-landing-zone
```

## Part 1: Organization, accounts and guardrails (40 min)

**1. Check for an existing organization.** Enabling Identity Center in the Okta lab probably created one.
```bash
aws organizations describe-organization --query Organization.Id --output text
```
An ID like `o-abc123` means it exists. An `AWSOrganizationsNotInUseException` error means it doesn't.

**2. Prepare the stack.**
```bash
cd stacks/01-organization
cp terraform.tfvars.example terraform.tfvars     # put in your two plus emails and your budget email
terraform init
```

**3. If the organization exists, import it.** Terraform should manage it, not create a second one.
```bash
terraform import aws_organizations_organization.this o-abc123
```
*Why:* importing is how teams bring things that were clicked into existence under code. It's the same idea as the Okta drift lab, from the other direction.

**4. Plan and apply.**
```bash
terraform plan        # expect: 2 OUs, 2 accounts, 4 SCPs + 1 tag policy and their attachments, 1 budget (and the org if you didn't import)
terraform apply
```
Creating the accounts takes a few minutes. 📸 the `Apply complete!` line, then AWS Organizations > AWS accounts showing `lakeview-log-archive` under **Security** and `lakeview-dev` under **Workloads**.

**What you built:**
| Piece | Why |
| --- | --- |
| Management account | Only billing, the organization and identity. No workloads ever run here |
| Log Archive account | Holds audit logs where the people who run apps can't delete them |
| Dev account | Where the next projects deploy. Isolated: a mistake here can't touch logs or billing |
| 4 SCPs on both OUs | Guardrails that even an account admin can't override |
| Tag policy | Standard tag keys and values (Environment, Owner, Project, DataClass) across every account, in report mode first |
| Budget | Emails you at 50% spent and when the month is forecast to go over |

Confirm the budget email subscription if AWS sends one.

## Part 2: Prove the guardrails and turn on the audit trail (35 min)

**5. A profile for the dev account.** Add this to `~/.aws/config` (use your dev account ID from `terraform output`):
```ini
[profile lakeview-dev-breakglass]
role_arn = arn:aws:iam::DEV_ACCOUNT_ID:role/OrganizationAccountAccessRole
source_profile = lakeview-mgmt
region = us-east-2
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

**8. Find your denied call.** In the console, switch to the dev account (top right > Switch role, or the access portal after Part 3) > CloudTrail > Event history > filter **Event name = DescribeVpcs**. The us-west-1 call shows **AccessDenied**. 📸
Within about 15 minutes, log files also land in the Log Archive bucket under `AWSLogs/<org-id>/`.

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

**11. Test as Ava.** Private window > Okta > AWS tile > lakeview-dev > Lakeview-Dev-ReadOnly. She can see EC2 and S3 bucket lists but gets **AccessDenied** opening a secret. 📸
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
