# Service control policies set the maximum permissions for every account under an OU.
# Even an admin in the dev account can't do what these deny. They never apply to the management account.
locals {
  scps = {
    "deny-leave-organization" = file("${path.module}/policies/deny-leave-organization.json")
    "protect-cloudtrail"      = file("${path.module}/policies/protect-cloudtrail.json")
    "deny-root-user"          = file("${path.module}/policies/deny-root-user.json")
    "region-guard"            = templatefile("${path.module}/policies/region-guard.json.tftpl", { allowed_regions = var.allowed_regions })
  }

  target_ous = {
    security  = aws_organizations_organizational_unit.security.id
    workloads = aws_organizations_organizational_unit.workloads.id
  }

  # Every SCP attached to every OU
  attachments = {
    for pair in setproduct(keys(local.scps), keys(local.target_ous)) :
    "${pair[0]}:${pair[1]}" => { policy = pair[0], ou = pair[1] }
  }
}

resource "aws_organizations_policy" "scp" {
  for_each = local.scps

  name        = each.key
  description = "Lakeview guardrail: ${each.key}"
  type        = "SERVICE_CONTROL_POLICY"
  content     = each.value
}

resource "aws_organizations_policy_attachment" "scp" {
  for_each = local.attachments

  policy_id = aws_organizations_policy.scp[each.value.policy].id
  target_id = local.target_ous[each.value.ou]
}
