##############################################################################
# Run ONCE, by hand, before the main stack.
#
# Terraform cannot manage the bucket that holds its own state — that is a
# chicken-and-egg the backend cannot resolve. This tiny stack creates the state
# bucket and the lock table, and nothing else.
#
#   cd infra/bootstrap
#   AWS_PROFILE=… terraform init
#   terraform apply
#
# It uses LOCAL state, committed nowhere. That is fine: this stack creates a
# bucket and a DynamoDB table and will never change again. Keep the resulting
# `terraform.tfstate` somewhere safe with the rest of the operational documents
# (docs/DEPLOY_RUNBOOK.md §1) — losing it costs nothing, because the resources are
# named and can be imported, but losing the *main* stack's state would be serious.
##############################################################################

terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.60" }
  }
}

variable "region" {
  default = "eu-west-1"
}

variable "bucket_name" {
  description = "Must match infra/terraform/env/*.backend.hcl"
  default     = "goye-terraform-state"
}

variable "lock_table" {
  default = "goye-terraform-locks"
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = "Go-Ye", ManagedBy = "terraform", Purpose = "state" }
  }
}

resource "aws_s3_bucket" "state" {
  bucket = var.bucket_name
  # State is the one file whose accidental deletion is unrecoverable: it is the
  # only record of what Terraform created. Refuse to destroy it without a human.
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id
  # Every apply writes a new version. Rolling back a catastrophic apply means
  # rolling back state, and that needs history.
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    id     = "keep-noncurrent"
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

resource "aws_dynamodb_table" "locks" {
  name         = var.lock_table
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }

  point_in_time_recovery {
    enabled = true
  }
}

output "state_bucket" {
  value = aws_s3_bucket.state.bucket
}

output "lock_table" {
  value = aws_dynamodb_table.locks.name
}
