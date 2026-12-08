##############################################################################
# Inputs. Everything that differs between staging and production is here; the
# two tfvars files in env/ are the whole of the difference, which is the point.
##############################################################################

variable "environment" {
  description = "staging or prod. Drives naming, retention and deletion protection."
  type        = string
  validation {
    condition     = contains(["staging", "prod"], var.environment)
    error_message = "environment must be \"staging\" or \"prod\"."
  }
}

variable "region" {
  description = "AWS region. eu-west-1 by default: RCCG's data is Nigerian, and an EU region gives an NDPR/GDPR-sensible default until a Lagos region is chosen."
  type        = string
  default     = "eu-west-1"
}

variable "vpc_cidr" {
  type    = string
  default = "10.42.0.0/16"
}

# ---------------------------------------------------------------- database

variable "db_engine_version" {
  type        = string
  description = "Pin the major+minor so a surprise minor upgrade cannot change planner behaviour during a pilot."
  default     = "16.4"
}

variable "db_instance_class" {
  type    = string
  default = "db.t4g.medium"
}

variable "db_allocated_gb" {
  type    = number
  default = 50
}

variable "db_max_allocated_gb" {
  type        = number
  description = "Storage autoscaling ceiling. 1M converts with members and history is a few GB; 500 GB is headroom, not a plan."
  default     = 500
}

variable "db_backup_retention_days" {
  type        = number
  description = "PITR window. 30 days satisfies NDPR expectations for an incident investigation; staging uses 7."
  default     = 30
}

variable "db_multi_az" {
  type        = bool
  description = "A single-AZ primary is unavailable for the length of a restore — including Sunday morning."
  default     = true
}

# ---------------------------------------------------------------- cache

variable "redis_node_type" {
  type    = string
  default = "cache.t4g.micro"
}

variable "redis_replicas" {
  type    = number
  description = "0 for staging (no failover), 1 for prod."
  default = 0
}

# ---------------------------------------------------------------- api

variable "api_image" {
  type        = string
  description = "Full image URI including an immutable tag (the git SHA). Never `latest`."
}

variable "api_cpu" {
  type    = number
  default = 512
}

variable "api_memory" {
  type    = number
  default = 1024
}

variable "api_min_tasks" {
  type        = number
  description = "Two, always: one task means a deploy or a crash is an outage."
  default     = 2
}

variable "api_max_tasks" {
  type    = number
  default = 10
}

variable "api_target_requests_per_task" {
  type        = number
  description = "Requests per task per minute before scaling out. Tuned from the Phase 5.2 load test: 100 VUs across 8 tasks held p95 at ~1.2 s."
  default     = 600
}

# ---------------------------------------------------------------- tls / dns

variable "api_domain" {
  type        = string
  description = "e.g. api.goye.ng. The clients are built with --dart-define=GOYE_API_URL=https://<this>."
}

variable "route53_zone_id" {
  type        = string
  description = "Zone that owns api_domain. Empty = the zone lives elsewhere; the plan prints the CNAME to add by hand."
  default     = ""
}

# ---------------------------------------------------------------- integrations

variable "sentry_dsn" {
  type        = string
  description = "Empty disables reporting. A malformed DSN is refused at boot (Phase 5.3)."
  default     = ""
  sensitive   = true
}

variable "release" {
  type        = string
  description = "Tag deployed, e.g. v0.5. Groups crash events per release."
  default     = "dev"
}

variable "cors_origins" {
  type        = string
  description = "Comma-separated web origins. Native clients send none. `*` is refused in production."
  default     = ""
}

variable "sms_provider" {
  type    = string
  default = "termii"
}

variable "whatsapp_provider" {
  type    = string
  default = "meta"
}

variable "push_provider" {
  type    = string
  default = "fcm"
}

variable "email_provider" {
  type    = string
  default = "smtp"
}

variable "smtp_from" {
  type    = string
  default = "no-reply@goye.ng"
}

# ---------------------------------------------------------------- operations

variable "log_retention_days" {
  type        = number
  description = "CloudWatch and ALB log retention. 90 days covers a pilot and a review."
  default     = 90
}

variable "alert_emails" {
  type        = list(string)
  description = "Where alarms go. Nothing is on call until someone is named here."
  default     = []
}

variable "alert_5xx_threshold" {
  type        = number
  description = "5xx responses per minute, summed over two minutes, before paging."
  default     = 10
}

variable "alert_p95_seconds" {
  type        = number
  description = "The Phase 5.2 budget, as an alarm rather than a document."
  default     = 2.0
}

variable "alert_db_free_storage_bytes" {
  type    = number
  default = 5368709120 # 5 GiB
}

variable "alert_db_connections" {
  type        = number
  description = "db.t4g.medium allows ~410; 300 leaves room for a deploy overlap."
  default     = 300
}
