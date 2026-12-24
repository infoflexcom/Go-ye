# Remote state for staging. Created by infra/bootstrap (once).
bucket         = "goye-terraform-state"
key            = "goye/staging/terraform.tfstate"
region         = "eu-west-1"
dynamodb_table = "goye-terraform-locks"
encrypt        = true
