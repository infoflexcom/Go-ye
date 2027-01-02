# Remote state for production. A separate key from staging, so a mistake in one
# cannot reach the other's state — the failure mode that matters.
bucket         = "goye-terraform-state"
key            = "goye/prod/terraform.tfstate"
region         = "eu-west-1"
dynamodb_table = "goye-terraform-locks"
encrypt        = true
