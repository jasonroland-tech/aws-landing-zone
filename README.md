# AWS Landing Zone with Terraform

> **Loom walkthrough:** _link coming soon_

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
| Accounts created | Log Archive in Security, Dev in Workloads | _pending_ |
| Region guard | `describe-vpcs` in us-west-1 denied by SCP | _pending_ |
| Leave org | Denied by SCP | _pending_ |
| Audit trail | Denied call visible in CloudTrail, logs in the Log Archive bucket | _pending_ |
| Okta read only | Ava signs in to dev, can't read a secret | _pending_ |

## Security notes

- No access keys: Terraform runs with short term Identity Center credentials (`aws configure sso`).
- `terraform.tfvars` (emails, account IDs) and state files are ignored by Git.
- Production next steps: remote state per stack, delegated administrators for security services, and a separate audit account.

## Engineering standards

- **Every push:** format and validate checks, tests, and a Trivy scan for misconfigurations and committed secrets, published to the repo's Security tab.
- **Dependabot** (paused until this project is built) will open grouped monthly pull requests to keep GitHub Actions, Terraform providers, packages and base images current.
- **Changes go through pull requests** with a template (what and why, testing, risk and rollback, security impact) and a CODEOWNERS review.

## Run it

See [LAB-GUIDE.md](LAB-GUIDE.md). Next project: [aws-app-platform](https://github.com/jasonroland-tech/aws-app-platform) deploys into the dev account.

---

## Lakeview Health cloud engineering series

| # | Project | Focus |
| --- | --- | --- |
| 1 | **aws-landing-zone** (this repo) | Organizations, SCPs, org CloudTrail, Okta sign in |
| 2 | [aws-app-platform](https://github.com/jasonroland-tech/aws-app-platform) | VPC, ECS Fargate, ALB with WAF, Multi AZ RDS |
| 3 | [aws-cicd-oidc](https://github.com/jasonroland-tech/aws-cicd-oidc) | GitHub Actions to ECS with OIDC, no stored keys |
| 4 | [docker-kubernetes-lab](https://github.com/jasonroland-tech/docker-kubernetes-lab) | Docker, Kubernetes, Helm, then EKS |
| 5 | [aws-ssm-linux-ops](https://github.com/jasonroland-tech/aws-ssm-linux-ops) | Linux and Windows fleet ops with Systems Manager |
| 6 | [aws-observability-dr](https://github.com/jasonroland-tech/aws-observability-dr) | Alarms, dashboards, backups and restore testing |
| 7 | [aws-security-automation](https://github.com/jasonroland-tech/aws-security-automation) | GuardDuty, Security Hub, Config, auto remediation |
| 8 | [aws-cloud-migration](https://github.com/jasonroland-tech/aws-cloud-migration) | Rehost an Azure VM with Application Migration Service |

Identity and access management labs: see the [identity lab series](https://github.com/jasonroland-tech/active-directory-lab#lakeview-health-identity-lab-series).
