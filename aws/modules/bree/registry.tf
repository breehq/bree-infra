resource "aws_ecr_repository_creation_template" "environments" {
  prefix               = local.registry_prefix
  description          = "Environment images built by ${var.name}"
  applied_for          = ["CREATE_ON_PUSH"]
  image_tag_mutability = "IMMUTABLE"
  resource_tags        = var.tags

  encryption_configuration {
    encryption_type = "AES256"
  }

  lifecycle_policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Expire untagged images"
      selection = {
        tagStatus   = "untagged"
        countType   = "sinceImagePushed"
        countUnit   = "days"
        countNumber = var.registry.untagged_expiry_days
      }
      action = { type = "expire" }
    }]
  })
}
