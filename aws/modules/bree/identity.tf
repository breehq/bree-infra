data "aws_iam_policy_document" "pod_identity_trust" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

locals {
  bucket_arn     = "arn:${local.partition}:s3:::${local.bucket}"
  repository_arn = "arn:${local.partition}:ecr:${local.region}:${local.account}:repository/${local.registry_prefix}/*"

  # Snapshots are written under <prefix>/atespaces/ (Substrate's layout).
  roles = {
    ate-api-server = {
      namespace       = var.namespaces.substrate
      service_account = "ate-api-server"
      policy          = data.aws_iam_policy_document.ate_api_server.json
    }
    atelet = {
      namespace       = var.namespaces.substrate
      service_account = "atelet"
      policy          = data.aws_iam_policy_document.atelet.json
    }
    bree-builder = {
      namespace       = var.namespaces.bree
      service_account = "bree-builder"
      policy          = data.aws_iam_policy_document.builder.json
    }
  }
}

data "aws_iam_policy_document" "ate_api_server" {
  statement {
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject", "s3:AbortMultipartUpload"]
    resources = ["${local.bucket_arn}/${local.snapshot_root}atespaces/*"]
  }
  statement {
    actions   = ["s3:ListBucket"]
    resources = [local.bucket_arn]
    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${local.snapshot_root}atespaces/*"]
    }
  }
}

data "aws_iam_policy_document" "atelet" {
  statement {
    actions   = ["s3:GetObject", "s3:PutObject", "s3:AbortMultipartUpload"]
    resources = ["${local.bucket_arn}/${local.snapshot_root}atespaces/*"]
  }
  statement {
    actions   = ["s3:ListBucket"]
    resources = [local.bucket_arn]
    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${local.snapshot_root}atespaces/*"]
    }
  }
  statement {
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }
  statement {
    actions   = ["ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer", "ecr:BatchCheckLayerAvailability"]
    resources = [local.repository_arn]
  }
}

data "aws_iam_policy_document" "builder" {
  statement {
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }
  statement {
    actions   = ["sts:AssumeRole"]
    resources = ["arn:${local.partition}:iam::${local.account}:role/${var.name}-executors"]
  }
  statement {
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:CreateRepository",
      "ecr:DescribeImages",
      "ecr:DescribeRepositories",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:TagResource",
      "ecr:UploadLayerPart",
    ]
    resources = [local.repository_arn]
  }
}

resource "aws_iam_role" "workload" {
  for_each           = local.roles
  name               = "${var.name}-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_trust.json
  tags               = var.tags
}

resource "aws_iam_role_policy" "workload" {
  for_each = local.roles
  name     = each.key
  role     = aws_iam_role.workload[each.key].id
  policy   = each.value.policy
}

resource "aws_eks_pod_identity_association" "workload" {
  for_each        = local.roles
  cluster_name    = var.cluster_name
  namespace       = each.value.namespace
  service_account = each.value.service_account
  role_arn        = aws_iam_role.workload[each.key].arn
  tags            = var.tags
}

# The builder assumes this role with a session policy limited to one
# organization's repositories, and hands executors only that session's login.
data "aws_iam_policy_document" "executors_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "AWS"
      identifiers = [aws_iam_role.workload["bree-builder"].arn]
    }
  }
}

data "aws_iam_policy_document" "executors" {
  statement {
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }
  statement {
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:CreateRepository",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = ["arn:${local.partition}:ecr:${local.region}:${local.account}:repository/${local.registry_prefix}/orgs/*"]
  }
}

resource "aws_iam_role" "executors" {
  name                 = "${var.name}-executors"
  assume_role_policy   = data.aws_iam_policy_document.executors_trust.json
  max_session_duration = 3600
  tags                 = var.tags
}

resource "aws_iam_role_policy" "executors" {
  name   = "executors"
  role   = aws_iam_role.executors.id
  policy = data.aws_iam_policy_document.executors.json
}
