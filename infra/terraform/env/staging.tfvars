# Staging: cheaper, smaller, no failover, short retention. It runs the same code
# and the same schema as production — that is the only reason it exists.

environment = "staging"
region      = "eu-west-1"

db_instance_class         = "db.t4g.micro"
db_allocated_gb           = 20
db_max_allocated_gb       = 100
db_backup_retention_days  = 7
db_multi_az               = false

redis_node_type = "cache.t4g.micro"
redis_replicas  = 0

api_cpu                = 256
api_memory             = 512
api_min_tasks          = 1
api_max_tasks          = 2

api_domain = "api.staging.goye.ng"

cors_origins = "https://staging.goye.ng"

log_retention_days = 14

# Nothing pages anyone from staging; alarms exist so the wiring is rehearsed.
alert_emails = []

release = "staging"
