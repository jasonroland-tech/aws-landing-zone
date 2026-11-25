output "permission_sets" {
  value = {
    admin    = aws_ssoadmin_permission_set.dev_admin.name
    readonly = aws_ssoadmin_permission_set.dev_readonly.name
  }
}
