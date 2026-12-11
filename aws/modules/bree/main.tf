terraform {
  required_version = ">= 1.9"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.75"
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_partition" "current" {}

locals {
  account   = data.aws_caller_identity.current.account_id
  region    = data.aws_region.current.region
  partition = data.aws_partition.current.partition

  bucket          = var.snapshots.bucket != "" ? var.snapshots.bucket : aws_s3_bucket.snapshots[0].bucket
  snapshot_prefix = trim(var.snapshots.prefix, "/")
  snapshot_root   = local.snapshot_prefix == "" ? "" : "${local.snapshot_prefix}/"
  registry_prefix = "${var.name}/environments"
  registry_host   = "${local.account}.dkr.ecr.${local.region}.amazonaws.com"
}
