# Production. `api_image` and the secrets are supplied by the deploy pipeline,
# never committed:
#
#   terraform apply -var-file=env/prod.tfvars \
#     -var="api_image=…:$(git rev-parse --short HEAD)" \
#     -var="sentry_dsn=$SENTRY_DSN"

environment = "prod"
region      = "eu-west-1"

db_instance_class        = "db.t4g.medium"
db_allocated_gb          = 50
db_max_allocated_gb      = 500
db_backup_retention_days = 30
db_multi_az              = true

redis_node_type = "cache.t4g.small"
redis_replicas  = 1

api_cpu       = 512
api_memory    = 1024
api_min_tasks = 2
api_max_tasks = 10

api_domain = "api.goye.ng"

cors_origins = "https://goye.ng,https://admin.goye.ng"

log_retention_days = 90

alert_emails = ["ops@infoflex.example"]

release = "v0.5"
