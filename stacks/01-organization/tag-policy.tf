# Tag policy: every team uses the same tag keys and allowed values, so cost reports and
# security tooling can group resources. Starts in report mode (compliance report in
# Organizations > Tag policies) like most companies do before enforcing.
resource "aws_organizations_policy" "tags" {
  name        = "lakeview-required-tags"
  description = "Standard tag keys and values"
  type        = "TAG_POLICY"
  content = jsonencode({
    tags = {
      Environment = {
        tag_key   = { "@@assign" = "Environment" }
        tag_value = { "@@assign" = ["dev", "staging", "prod", "management"] }
      }
      Owner = {
        tag_key = { "@@assign" = "Owner" }
      }
      Project = {
        tag_key = { "@@assign" = "Project" }
      }
      DataClass = {
        tag_key   = { "@@assign" = "DataClass" }
        tag_value = { "@@assign" = ["phi", "internal", "public"] }
      }
    }
  })
}

resource "aws_organizations_policy_attachment" "tags" {
  for_each  = local.target_ous
  policy_id = aws_organizations_policy.tags.id
  target_id = each.value
}
