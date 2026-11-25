data "aws_ssoadmin_instances" "this" {}

locals {
  instance_arn      = tolist(data.aws_ssoadmin_instances.this.arns)[0]
  identity_store_id = tolist(data.aws_ssoadmin_instances.this.identity_store_ids)[0]
}

# Groups come from Okta (SCIM). Terraform looks them up by name; it never creates people.
data "aws_identitystore_group" "dev_admins" {
  identity_store_id = local.identity_store_id
  alternate_identifier {
    unique_attribute {
      attribute_path  = "DisplayName"
      attribute_value = var.okta_groups.dev_admins
    }
  }
}

data "aws_identitystore_group" "dev_readonly" {
  identity_store_id = local.identity_store_id
  alternate_identifier {
    unique_attribute {
      attribute_path  = "DisplayName"
      attribute_value = var.okta_groups.dev_readonly
    }
  }
}

# ---------- Permission sets: role templates Identity Center turns into IAM roles in each account ----------
resource "aws_ssoadmin_permission_set" "dev_admin" {
  name             = "Lakeview-Dev-Admin"
  description      = "Full admin in dev only. Short sessions."
  instance_arn     = local.instance_arn
  session_duration = "PT1H"
}

resource "aws_ssoadmin_managed_policy_attachment" "dev_admin" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.dev_admin.arn
  managed_policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

resource "aws_ssoadmin_permission_set" "dev_readonly" {
  name             = "Lakeview-Dev-ReadOnly"
  description      = "Read only, for support and auditors."
  instance_arn     = local.instance_arn
  session_duration = "PT4H"
}

resource "aws_ssoadmin_managed_policy_attachment" "dev_readonly" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.dev_readonly.arn
  managed_policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# Read only still shouldn't read secrets or data in S3.
resource "aws_ssoadmin_permission_set_inline_policy" "dev_readonly" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.dev_readonly.arn
  inline_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid      = "NoSecretsOrObjectData"
      Effect   = "Deny"
      Action   = ["secretsmanager:GetSecretValue", "s3:GetObject", "ssm:GetParameter*", "kms:Decrypt"]
      Resource = "*"
    }]
  })
}

# ---------- Assignments: group + permission set + account ----------
resource "aws_ssoadmin_account_assignment" "dev_admins" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.dev_admin.arn
  principal_type     = "GROUP"
  principal_id       = data.aws_identitystore_group.dev_admins.group_id
  target_type        = "AWS_ACCOUNT"
  target_id          = var.dev_account_id
}

resource "aws_ssoadmin_account_assignment" "dev_readonly" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.dev_readonly.arn
  principal_type     = "GROUP"
  principal_id       = data.aws_identitystore_group.dev_readonly.group_id
  target_type        = "AWS_ACCOUNT"
  target_id          = var.dev_account_id
}
