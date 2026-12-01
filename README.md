# AWS Landing Zone with Terraform

> **Loom walkthrough:** _link coming soon_ · **Status:** built and tested

**AWS Lab 1 of the Lakeview Health cloud engineering series.**

Before Lakeview Health deploys anything to AWS, it needs a foundation: separate accounts, guardrails nobody can switch off, an audit trail of every API call, and sign in through Okta instead of IAM users. This repo builds that foundation in Terraform, in three layered stacks.

## What this proves

| Skill | Evidence |
| --- | --- |
| Multi account governance | AWS Organizations, Security and Workloads OUs, Log Archive and Dev accounts ([`01-organization`](stacks/01-organization)) |
| Service control policies | Region guard, deny leaving the org, protect CloudTrail, deny root in member accounts ([`policies/`](stacks/01-organization/policies)) |
| Centralized audit logging | Organization CloudTrail into a locked bucket in a separate account ([`02-logging`](stacks/02-logging)) |
| Identity federation | Okta groups (SCIM) mapped to Identity Center permission sets per account ([`03-access`](stacks/03-access)) |
| Least privilege | 1 hour admin sessions; read only that can't read secrets or object data |
| Terraform at work | Importing an existing organization, cross account providers with `assume_role`, layered stacks |
| Cost control | Organization budget with actual and forecast alerts; tag policy so every resource carries Environment, Owner, Project and DataClass |

## Design

```
                    ┌──────────── Management account ────────────┐
   Okta ──SCIM──▶   │ IAM Identity Center · Organizations · Budget │
                    │ Organization CloudTrail ─────────┐           │
                    └──────────────────────────────────┼───────────┘
            SCPs ▼                                      │
   ┌─ Security OU ───────────────┐    ┌─ Workloads OU ──┼──────────┐
   │ lakeview-log-archive        │◀───┘ lakeview-dev               │
   │  S3: org trail logs         │      (app projects deploy here) │
   └─────────────────────────────┘    └────────────────────────────┘
```

## Results

| Test | Expected | Result |
| --- | --- | --- |
| Take over the existing organization | Import, then a plan that only adds | ✅ 20 added, 3 changed, 0 destroyed. Existing accounts moved into OUs, nothing replaced |
| Accounts created | Log Archive in Security, Dev in Workloads | ✅ |
| Region guard | `describe-vpcs` in us-west-1 denied by SCP | ✅ Denied, even as full admin |
| Leave org | Denied by SCP | ✅ Denied |
| Audit trail | Denied call found in the Log Archive bucket, with who did it | ✅ Found by [`scripts/find-event.py`](scripts/find-event.py), attributed to the named break glass session |
| Okta read only | Ava signs in to dev, can't read a secret | ✅ Sees the secret's name, "Failed to get the secret value" |
| Daily access | Engineer signs in through Okta, 1 hour admin in dev only | ✅ `AWSReservedSSO_Lakeview-Dev-Admin` role, no access keys |

## Screenshots

All screenshots are redacted: account, organization and resource IDs, emails and role session IDs.

| # | Shows |
| --- | --- |
| 01, 01a | Platform admins group from Okta, pushed by SCIM and assigned to the management account |
| 02 | AWS CLI signed in through Okta SAML |
| 03, 04 | Import of the existing organization: the plan only adds, then apply complete |
| 05 | Accounts sorted into the Security and Workloads OUs |
| 06 | Guardrails block a full admin: wrong Region and leaving the organization |
| 07 | Organization trail and the Log Archive bucket applied |
| 08 | The denied call, found in the Log Archive bucket, with who tried it |
| 09, 09a | Dev groups created in Okta and pushed to Identity Center |
| 10, 10a | Permission sets and assignments applied and provisioned |
| 11, 11a | Ava's read only access: secret value denied |
| 12 | Daily admin profile through Okta |

## What I learned

- **Discovery before code.** The organization already existed. Terraform fully owns the list of trusted services and policy types, so writing it from scratch would have quietly turned off 7 service integrations and Resource Control Policies. I read the live settings first, then wrote them into the code.
- **One SAML URL, not two.** SP initiated sign in failed with "400 Bad SAML request" because Okta had the dual stack ACS URL and the CLI used the IPv4 portal. Standardizing on the IPv4 URL fixed it.
- **Guardrails stop reading too.** The region guard also blocks `cloudtrail lookup-events` in a blocked Region. The organization trail is how you still see what happened there.
- **Break glass needs a name.** `role_session_name` puts the engineer's name in every CloudTrail record made with the shared break glass role.
- **AWS ReadOnlyAccess reads data.** It can read secret values and S3 objects, so the read only permission set adds an explicit deny.

## Security notes

- No access keys: Terraform runs with short term Identity Center credentials (`aws configure sso`).
- `terraform.tfvars` (emails, account IDs) and state files are ignored by Git.
- Production next steps: remote state per stack, delegated administrators for security services, and a separate audit account.

## Engineering standards

- **Every push:** format and validate checks, tests, and a Trivy scan for misconfigurations and committed secrets, published to the repo's Security tab.
- **Dependabot** opens grouped monthly pull requests to keep GitHub Actions, Terraform providers, packages and base images current.
- **Changes go through pull requests** with a template (what and why, testing, risk and rollback, security impact) and a CODEOWNERS review.

## Run it

See [LAB-GUIDE.md](LAB-GUIDE.md). Next project: [aws-app-platform](https://github.com/jasonroland-tech/aws-app-platform) deploys into the dev account.

---

## Lakeview Health cloud engineering series

| # | Project | Focus |
| --- | --- | --- |
| 1 | **aws-landing-zone** (this repo) | Organizations, SCPs, org CloudTrail, Okta sign in |
| 2 | [aws-app-platform](https://github.com/jasonroland-tech/aws-app-platform) | VPC, ECS Fargate, ALB with WAF, Multi AZ RDS |
| 3 | [aws-cicd-oidc](https://github.com/jasonroland-tech/aws-cicd-oidc) | GitHub Actions to ECS with OIDC, no stored keys, then Terraform through a PR pipeline |
| 4 | [docker-kubernetes-lab](https://github.com/jasonroland-tech/docker-kubernetes-lab) | Docker, Kubernetes, Helm, then EKS |
| 5 | [aws-ssm-linux-ops](https://github.com/jasonroland-tech/aws-ssm-linux-ops) | Linux and Windows fleet ops with Systems Manager |
| 6 | [aws-observability-dr](https://github.com/jasonroland-tech/aws-observability-dr) | Alarms, backups, restore testing and a cost review |
| 7 | [aws-security-automation](https://github.com/jasonroland-tech/aws-security-automation) | GuardDuty, Security Hub, auto remediation, DynamoDB audit log |
| 8 | [aws-cloud-migration](https://github.com/jasonroland-tech/aws-cloud-migration) | Rehost an Azure VM with MGN, then make it highly available |

Identity and access management labs: see the [identity lab series](https://github.com/jasonroland-tech/active-directory-lab#lakeview-health-identity-lab-series).
