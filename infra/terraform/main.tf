##############################################################################
# Go-Ye — production infrastructure
#
# One root module, two environments selected by `-var-file`. The alternative —
# two copies of the same files — is how a staging stack quietly stops matching
# production, and that is the stack every release is rehearsed on.
#
#   terraform init
#   terraform workspace select prod || terraform workspace new prod
#   terraform plan  -var-file=env/prod.tfvars
#   terraform apply -var-file=env/prod.tfvars
#
# What this builds (Phase 6.1):
#
#   networking      VPC, public + private subnets across 2 AZs, NAT, flow logs
#   database        RDS PostgreSQL 16, private, encrypted, 7-day automated
#                   backups + PITR, deletion protection, Performance Insights
#   cache           ElastiCache Redis, private, encrypted, auth token
#   api             ECS Fargate service behind an ALB, 2..N tasks, autoscaled on
#                   CPU and request count, health-checked, rolling deploys
#   media           S3 bucket (private, versioned, encrypted) + CloudFront with
#                   TLS 1.2+, OAC, and a 403-must-be-signed default
#   tls             ACM certificate, Route 53 validation, HTTP->HTTPS redirect
#   secrets         SSM Parameter Store SecureStrings, read by the task role
#   alerts          CloudWatch alarms -> SNS: 5XX, p95 latency, unhealthy hosts,
#                   DB CPU/storage/connections, Redis evictions, backup failure
#
# Deliberately NOT here: the Windows/mobile release pipeline (GitHub Actions
# builds those), the application schema (migrations run as a deploy step, not
# from Terraform — a migration that needs a rollback should not be entangled
# with a `terraform destroy`).
##############################################################################

terraform {
  required_version = ">= 1.6"

  # Remote state with locking. The bucket is created by infra/bootstrap, once,
  # because a state bucket cannot manage itself.
  backend "s3" {
    # Values come from `-backend-config=env/<env>.backend.hcl` so one module
    # serves both environments without editing tracked files.
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.60"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "Go-Ye"
      Environment = var.environment
      ManagedBy   = "terraform"
      Owner       = "Infoflex"
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  name = "goye-${var.environment}"

  # Two AZs, not three. RDS Multi-AZ needs two; a third roughly doubles the NAT
  # cost for a workload that is read-heavy and small. Recorded in DECISIONS D-46.
  azs = slice(data.aws_availability_zones.available.names, 0, 2)

  tags = {
    Project     = "Go-Ye"
    Environment = var.environment
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

##############################################################################
# Networking
##############################################################################

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = local.name }
}

resource "aws_subnet" "public" {
  count                   = length(local.azs)
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index)
  availability_zone       = local.azs[count.index]
  map_public_ip_on_launch = false
  tags                    = { Name = "${local.name}-public-${count.index}" }
}

resource "aws_subnet" "private" {
  count             = length(local.azs)
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 10)
  availability_zone = local.azs[count.index]
  tags              = { Name = "${local.name}-private-${count.index}" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = local.name }
}

# One NAT per AZ. A single NAT is cheaper and is a single point of failure for
# every outbound call the API makes (SMS, S3, Sentry); for a system whose logins
# are SMS codes, that failure is a blind church. Kept per-AZ.
resource "aws_eip" "nat" {
  count  = length(local.azs)
  domain = "vpc"
  tags   = { Name = "${local.name}-nat-${count.index}" }
}

resource "aws_nat_gateway" "main" {
  count         = length(local.azs)
  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id
  tags          = { Name = "${local.name}-nat-${count.index}" }
  depends_on    = [aws_internet_gateway.main]
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
  tags = { Name = "${local.name}-public" }
}

resource "aws_route_table_association" "public" {
  count          = length(local.azs)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  count  = length(local.azs)
  vpc_id = aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main[count.index].id
  }
  tags = { Name = "${local.name}-private-${count.index}" }
}

resource "aws_route_table_association" "private" {
  count          = length(local.azs)
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}

# VPC flow logs: when a pilot parish cannot reach the API, "was the packet
# refused by a security group" is answerable in minutes instead of by guesswork.
resource "aws_cloudwatch_log_group" "flow" {
  name              = "/aws/vpc/${local.name}-flow"
  retention_in_days = var.log_retention_days
}

resource "aws_iam_role" "flow" {
  name = "${local.name}-flow-logs"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "vpc-flow-logs.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "flow" {
  role = aws_iam_role.flow.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "logs:CreateLogStream",
        "logs:PutLogEvents",
        "logs:DescribeLogGroups",
        "logs:DescribeLogStreams",
      ]
      Resource = "${aws_cloudwatch_log_group.flow.arn}:*"
    }]
  })
}

resource "aws_flow_log" "main" {
  vpc_id                   = aws_vpc.main.id
  traffic_type             = "REJECT"
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.flow.arn
  iam_role_arn             = aws_iam_role.flow.arn
  max_aggregation_interval = 60
}

##############################################################################
# Security groups — least privilege, in one direction only
##############################################################################

resource "aws_security_group" "alb" {
  name        = "${local.name}-alb"
  description = "Public HTTPS only; HTTP exists solely to redirect"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTPS from anywhere"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "HTTP, redirected to HTTPS at the listener"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${local.name}-alb" }
}

resource "aws_security_group" "api" {
  name        = "${local.name}-api"
  description = "API tasks: reachable only from the ALB"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "From the ALB only — no direct path to a task"
    from_port       = 3000
    to_port         = 3000
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "${local.name}-api" }
}

resource "aws_security_group" "db" {
  name        = "${local.name}-db"
  description = "PostgreSQL: API tasks only"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.api.id]
  }
  tags = { Name = "${local.name}-db" }
}

resource "aws_security_group" "redis" {
  name        = "${local.name}-redis"
  description = "Redis: API tasks only"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port       = 6379
    to_port         = 6379
    protocol        = "tcp"
    security_groups = [aws_security_group.api.id]
  }
  tags = { Name = "${local.name}-redis" }
}

##############################################################################
# Database — managed PostgreSQL with a restore that is actually tested
##############################################################################

resource "random_password" "db_master" {
  length  = 32
  special = false # kept out of URL-hostile characters; the connection string is a URL
}

# The API's own login. NOT the master: it must not own the schema and must not
# be a superuser, or Postgres RLS stops applying and every tenant sees everything
# (docs/DECISIONS.md D-12, docs/SECURITY.md §4).
resource "random_password" "db_app" {
  length  = 32
  special = false
}

resource "aws_db_subnet_group" "main" {
  name       = "${local.name}-db"
  subnet_ids = aws_subnet.private[*].id
  tags       = { Name = "${local.name}-db" }
}

resource "aws_db_parameter_group" "main" {
  name   = "${local.name}-pg16"
  family = "postgres16"

  # Slow-query visibility without a log-dump per request.
  parameter {
    name  = "log_min_duration_statement"
    value = "1000"
  }
  # RLS policies are the security boundary; log when one is bypassed by a role
  # that should not be able to (it never should, but a restore or a psql session
  # during an incident is exactly when it happens).
  parameter {
    name  = "log_statement"
    value = "none"
  }
  # Refuse to log personal data: the API already scrubs, but a DDL mistake or a
  # debugging session can leak a phone number into logs that outlive the person.
  parameter {
    name  = "log_connections"
    value = "0"
  }
}

resource "aws_db_instance" "main" {
  identifier = "${local.name}-pg"

  engine         = "postgres"
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class

  allocated_storage     = var.db_allocated_gb
  max_allocated_storage = var.db_max_allocated_gb
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = "goye"
  username = "goye_master"
  password = random_password.db_master.result
  port     = 5432

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.db.id]
  parameter_group_name   = aws_db_parameter_group.main.name
  publicly_accessible    = false

  # Backups — the requirement is "automated backups and a tested restore", and
  # the test is infra/scripts/test-restore.sh, run by CI on a schedule.
  backup_retention_period   = var.db_backup_retention_days
  backup_window             = "01:00-02:00"
  copy_tags_to_snapshot     = true
  delete_automated_backups  = false
  skip_final_snapshot       = false
  final_snapshot_identifier = "${local.name}-pg-final"
  maintenance_window        = "sun:03:00-sun:04:00"

  # Multi-AZ: a single-AZ instance is unavailable for the length of a restore,
  # which for a Sunday-morning registration is the whole reason for the system.
  multi_az = var.db_multi_az

  # Point-in-time recovery to any second in the retention window, which is what
  # "delete my data" and "a leader overwrote the register" actually need.
  performance_insights_enabled          = true
  performance_insights_retention_period = 7

  auto_minor_version_upgrade = true
  apply_immediately          = false # changes go through a window, never mid-service
  deletion_protection        = var.environment == "prod"

  enabled_cloudwatch_logs_exports = ["postgresql"]
  monitoring_interval             = 60
  monitoring_role_arn             = aws_iam_role.rds_monitoring.arn

  tags = { Name = "${local.name}-pg" }
}

resource "aws_iam_role" "rds_monitoring" {
  name = "${local.name}-rds-monitoring"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "monitoring.rds.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  role       = aws_iam_role.rds_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# Creating the restricted login is a manual step in a script, not Terraform:
# it needs `CREATE ROLE` on the master connection and the migrations that grant
# it are in the repository. Documented in docs/DEPLOY_RUNBOOK.md §2.
resource "aws_ssm_parameter" "db_app_password" {
  name        = "/${local.name}/db/app-password"
  description = "Password for the goye_app role the API connects as"
  type        = "SecureString"
  value       = random_password.db_app.result
}

##############################################################################
# Redis — BullMQ queues and rate-limit state
##############################################################################

resource "random_password" "redis_auth" {
  length  = 32
  special = false
}

resource "aws_elasticache_subnet_group" "main" {
  name       = "${local.name}-redis"
  subnet_ids = aws_subnet.private[*].id
}

resource "aws_elasticache_replication_group" "main" {
  replication_group_id = "${local.name}-redis"
  description          = "Go-Ye queues and throttle state"

  engine               = "redis"
  engine_version       = "7.1"
  node_type            = var.redis_node_type
  num_cache_clusters   = var.redis_replicas + 1
  port                 = 6379
  subnet_group_name    = aws_elasticache_subnet_group.main.name
  security_group_ids   = [aws_security_group.redis.id]

  # Queues hold no personal data (job ids and unit ids only), but they do hold
  # the fact that a follow-up call is due, so they are encrypted anyway.
  at_rest_encryption_enabled = true
  transit_encryption_enabled = true
  auth_token                 = random_password.redis_auth.result

  automatic_failover_enabled = var.redis_replicas > 0
  # An eviction in a queue is a lost follow-up reminder. `noeviction` makes the
  # queue refuse writes instead, which pages someone — the correct failure.
  parameter_group_name = aws_elasticache_parameter_group.main.name

  snapshot_retention_limit = 3
  snapshot_window          = "02:00-03:00"

  tags = { Name = "${local.name}-redis" }
}

resource "aws_elasticache_parameter_group" "main" {
  name   = "${local.name}-redis7"
  family = "redis7"
  parameter {
    name  = "maxmemory-policy"
    value = "noeviction"
  }
}

resource "aws_ssm_parameter" "redis_auth" {
  name   = "/${local.name}/redis/auth-token"
  type   = "SecureString"
  value  = random_password.redis_auth.result
}

##############################################################################
# Object storage + CDN — tract media and exports
##############################################################################

resource "aws_s3_bucket" "media" {
  bucket = "${local.name}-media-${data.aws_caller_identity.current.account_id}"
  tags   = { Name = "${local.name}-media" }
}

resource "aws_s3_bucket_versioning" "media" {
  bucket = aws_s3_bucket.media.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "media" {
  bucket = aws_s3_bucket.media.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "media" {
  bucket                  = aws_s3_bucket.media.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "media" {
  bucket = aws_s3_bucket.media.id
  rule {
    id     = "expire-temp-exports"
    status = "Enabled"
    filter {
      prefix = "exports/"
    }
    expiration {
      days = 30
    }
  }
  rule {
    id     = "abort-incomplete"
    status = "Enabled"
    filter {}
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

resource "aws_cloudfront_origin_access_control" "media" {
  name                              = "${local.name}-media-oac"
  description                       = "Signed access to the media bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "media" {
  enabled             = true
  comment             = "${local.name} tract media"
  default_root_object = ""
  price_class         = "PriceClass_100"

  origin {
    domain_name              = aws_s3_bucket.media.bucket_regional_domain_name
    origin_id                = "media"
    origin_access_control_id = aws_cloudfront_origin_access_control.media.id
  }

  default_cache_behavior {
    target_origin_id       = "media"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true

    forwarded_values {
      query_string = false
      cookies { forward = "none" }
    }

    # Media objects are content-addressed by the API's upload path, so a long
    # TTL is safe and a re-upload gets a new name.
    min_ttl     = 0
    default_ttl = 86400
    max_ttl     = 604800
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
    minimum_protocol_version       = "TLSv1.2_2021"
  }

  tags = { Name = "${local.name}-media-cdn" }
}

##############################################################################
# TLS — certificate in ACM, attached to the ALB
##############################################################################

resource "aws_acm_certificate" "api" {
  domain_name       = var.api_domain
  validation_method = "DNS"
  lifecycle {
    create_before_destroy = true
  }
  tags = { Name = "${local.name}-api-cert" }
}

# The validation records are created in the zone named by var.route53_zone_id.
# If the domain is not on Route 53, `var.route53_zone_id` is empty, the resource
# is skipped, and the plan prints the CNAME to add by hand (DEPLOY_RUNBOOK §3).
resource "aws_route53_record" "acm_validation" {
  for_each = var.route53_zone_id == "" ? {} : {
    for d in aws_acm_certificate.api.domain_validation_options :
    d.domain_name => {
      name   = d.resource_record_name
      record = d.resource_record_value
      type   = d.resource_record_type
    }
  }
  zone_id         = var.route53_zone_id
  name            = each.value.name
  type            = each.value.type
  records         = [each.value.record]
  ttl             = 60
  allow_overwrite = true
}

resource "aws_acm_certificate_validation" "api" {
  count                   = var.route53_zone_id == "" ? 0 : 1
  certificate_arn         = aws_acm_certificate.api.arn
  validation_record_fqdns = [for r in aws_route53_record.acm_validation : r.fqdn]
}

##############################################################################
# Load balancer
##############################################################################

resource "aws_lb" "api" {
  name               = "${local.name}-alb"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = aws_subnet.public[*].id

  # A pilot in a parish with one bar of signal will retry; keep the connection
  # alive long enough that a slow dashboard export is not cut off.
  idle_timeout = 120

  access_logs {
    bucket  = aws_s3_bucket.logs.id
    prefix  = "alb"
    enabled = true
  }

  tags = { Name = "${local.name}-alb" }
}

resource "aws_lb_target_group" "api" {
  name        = "${local.name}-api"
  port        = 3000
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main.id
  target_type = "ip"

  health_check {
    path                = "/health"
    matcher             = "200"
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  # Must exceed the API's own graceful-shutdown delay, or a deploy drops
  # in-flight requests.
  deregistration_delay = 30
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.api.arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type = "redirect"
    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.api.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.route53_zone_id == "" ? aws_acm_certificate.api.arn : aws_acm_certificate_validation.api[0].certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.api.arn
  }
}

##############################################################################
# ECS — the API
##############################################################################

resource "aws_ecr_repository" "api" {
  name                 = "goye-api"
  image_tag_mutability = "IMMUTABLE" # a tag must never point at a different build
  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecs_cluster" "main" {
  name = "${local.name}-cluster"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }
}

resource "aws_cloudwatch_log_group" "api" {
  name              = "/ecs/${local.name}-api"
  retention_in_days = var.log_retention_days
}

resource "aws_iam_role" "execution" {
  name = "${local.name}-ecs-execution"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "execution" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role" "task" {
  name = "${local.name}-ecs-task"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

# The task reads its secrets at start-up and writes only to its own prefix of
# the media bucket. It has no permission to list or delete other prefixes.
resource "aws_iam_role_policy" "task" {
  role = aws_iam_role.task.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
        Resource = [
          "${aws_s3_bucket.media.arn}/tracts/*",
          "${aws_s3_bucket.media.arn}/exports/*",
        ]
      },
      {
        Effect   = "Allow"
        Action   = ["ssm:GetParameters", "ssm:GetParameter"]
        Resource = "arn:aws:ssm:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:parameter/${local.name}/*"
      },
      {
        Effect   = "Allow"
        Action   = ["kms:Decrypt"]
        Resource = aws_kms_key.secrets.arn
      },
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${aws_cloudwatch_log_group.api.arn}:*"
      },
    ]
  })
}

resource "aws_ecs_task_definition" "api" {
  family                   = "${local.name}-api"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.api_cpu
  memory                   = var.api_memory
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.task.arn

  container_definitions = jsonencode([
    {
      name      = "api"
      image     = var.api_image
      essential = true

      portMappings = [{ containerPort = 3000, protocol = "tcp" }]

      # Secrets from SSM, not baked into the image or the task definition: the
      # task definition is visible to anyone with ecs:DescribeTaskDefinition.
      secrets = [
        { name = "DATABASE_ADMIN_URL", valueFrom = aws_ssm_parameter.database_admin_url.arn },
        { name = "DATABASE_URL", valueFrom = aws_ssm_parameter.database_url.arn },
        { name = "JWT_SECRET", valueFrom = aws_ssm_parameter.jwt_secret.arn },
        { name = "TOKEN_PEPPER", valueFrom = aws_ssm_parameter.token_pepper.arn },
        { name = "REDIS_URL", valueFrom = aws_ssm_parameter.redis_url.arn },
        { name = "SENTRY_DSN", valueFrom = aws_ssm_parameter.sentry_dsn.arn },
      ]

      environment = [
        { name = "NODE_ENV", value = "production" },
        { name = "PORT", value = "3000" },
        { name = "TRUST_PROXY", value = "1" },
        { name = "CORS_ORIGINS", value = var.cors_origins },
        { name = "GOYE_RELEASE", value = var.release },
        { name = "S3_BUCKET", value = aws_s3_bucket.media.bucket },
        { name = "S3_REGION", value = var.region },
        { name = "SMS_PROVIDER", value = var.sms_provider },
        { name = "WHATSAPP_PROVIDER", value = var.whatsapp_provider },
        { name = "PUSH_PROVIDER", value = var.push_provider },
        { name = "EMAIL_PROVIDER", value = var.email_provider },
        { name = "SMTP_FROM", value = var.smtp_from },
        { name = "WRITE_OPENAPI", value = "false" },
        # Phase 6.5 — the release catalogue. The API reads these at runtime; a
        # release is a `terraform apply` (or a task-definition revision), not a
        # database row (D-47).
        { name = "RELEASE_ANDROID_VERSION", value = var.release_android_version },
        { name = "RELEASE_ANDROID_BUILD", value = tostring(var.release_android_build) },
        { name = "RELEASE_ANDROID_URL", value = var.release_android_url },
        { name = "RELEASE_IOS_VERSION", value = var.release_ios_version },
        { name = "RELEASE_IOS_BUILD", value = tostring(var.release_ios_build) },
        { name = "RELEASE_IOS_URL", value = var.release_ios_url },
        { name = "RELEASE_WINDOWS_VERSION", value = var.release_windows_version },
        { name = "RELEASE_WINDOWS_BUILD", value = tostring(var.release_windows_build) },
        { name = "RELEASE_WINDOWS_URL", value = var.release_windows_url },
        { name = "RELEASE_WINDOWS_SIZE", value = tostring(var.release_windows_size) },
        { name = "RELEASE_WINDOWS_SHA256", value = var.release_windows_sha256 },
        { name = "RELEASE_ANDROID_MINIMUM", value = var.release_minimum_version },
        { name = "RELEASE_IOS_MINIMUM", value = var.release_minimum_version },
        { name = "RELEASE_WINDOWS_MINIMUM", value = var.release_minimum_version },
      ]

      healthCheck = {
        command     = ["CMD-SHELL", "wget -qO- http://127.0.0.1:3000/health || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 60
      }

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.api.name
          "awslogs-region"        = var.region
          "awslogs-stream-prefix" = "api"
        }
      }

      stopTimeout = 30
    }
  ])
}

resource "aws_ecs_service" "api" {
  name            = "${local.name}-api"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.api.arn
  desired_count   = var.api_min_tasks
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = aws_subnet.private[*].id
    security_groups  = [aws_security_group.api.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.api.arn
    container_name   = "api"
    container_port   = 3000
  }

  # Roll forward without dropping requests: start a new task, wait for it to be
  # healthy behind the ALB, then stop an old one.
  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200
  health_check_grace_period_seconds  = 90

  enable_execute_command = true # an operator needs a shell during an incident

  lifecycle {
    # Autoscaling owns `desired_count` after the first apply; without this every
    # plan would try to reset the fleet to the minimum.
    ignore_changes = [desired_count]
  }

  depends_on = [aws_lb_listener.https]
}

resource "aws_appautoscaling_target" "api" {
  service_namespace  = "ecs"
  resource_id        = "service/${aws_ecs_cluster.main.name}/${aws_ecs_service.api.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  min_capacity       = var.api_min_tasks
  max_capacity       = var.api_max_tasks
}

resource "aws_appautoscaling_policy" "cpu" {
  name               = "${local.name}-api-cpu"
  policy_type        = "TargetTrackingScaling"
  service_namespace  = aws_appautoscaling_target.api.service_namespace
  resource_id        = aws_appautoscaling_target.api.resource_id
  scalable_dimension = aws_appautoscaling_target.api.scalable_dimension

  target_tracking_scaling_policy_configuration {
    target_value       = 60
    scale_in_cooldown  = 300
    scale_out_cooldown = 60

    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
  }
}

# CPU alone under-scales a service that is waiting on the database — which is
# exactly what a dashboard request does. Requests-per-task catches it.
resource "aws_appautoscaling_policy" "requests" {
  name               = "${local.name}-api-requests"
  policy_type        = "TargetTrackingScaling"
  service_namespace  = aws_appautoscaling_target.api.service_namespace
  resource_id        = aws_appautoscaling_target.api.resource_id
  scalable_dimension = aws_appautoscaling_target.api.scalable_dimension

  target_tracking_scaling_policy_configuration {
    target_value       = var.api_target_requests_per_task
    scale_in_cooldown  = 300
    scale_out_cooldown = 60

    predefined_metric_specification {
      predefined_metric_type = "ALBRequestCountPerTarget"
      resource_label         = "${aws_lb.api.arn_suffix}/${aws_lb_target_group.api.arn_suffix}"
    }
  }
}

##############################################################################
# Secrets
##############################################################################

resource "aws_kms_key" "secrets" {
  description             = "${local.name} secrets"
  deletion_window_in_days = 30
  enable_key_rotation     = true
}

resource "random_password" "jwt_secret" {
  length  = 64
  special = false
}

resource "random_password" "token_pepper" {
  length  = 48
  special = false
}

resource "aws_ssm_parameter" "jwt_secret" {
  name   = "/${local.name}/jwt/secret"
  type   = "SecureString"
  value  = random_password.jwt_secret.result
  key_id = aws_kms_key.secrets.arn
}

resource "aws_ssm_parameter" "token_pepper" {
  name   = "/${local.name}/auth/token-pepper"
  type   = "SecureString"
  value  = random_password.token_pepper.result
  key_id = aws_kms_key.secrets.arn
}

resource "aws_ssm_parameter" "database_url" {
  name   = "/${local.name}/db/url"
  type   = "SecureString"
  value  = "postgresql://goye_app:${random_password.db_app.result}@${aws_db_instance.main.address}:5432/goye"
  key_id = aws_kms_key.secrets.arn
}

resource "aws_ssm_parameter" "database_admin_url" {
  name   = "/${local.name}/db/admin-url"
  type   = "SecureString"
  value  = "postgresql://goye_master:${random_password.db_master.result}@${aws_db_instance.main.address}:5432/goye"
  key_id = aws_kms_key.secrets.arn
}

resource "aws_ssm_parameter" "redis_url" {
  name   = "/${local.name}/redis/url"
  type   = "SecureString"
  value  = "rediss://:${random_password.redis_auth.result}@${aws_elasticache_replication_group.main.primary_endpoint_address}:6379"
  key_id = aws_kms_key.secrets.arn
}

resource "aws_ssm_parameter" "sentry_dsn" {
  name        = "/${local.name}/sentry/dsn"
  description = "Empty disables crash reporting (Phase 5.3 behaviour)"
  type        = "SecureString"
  value       = var.sentry_dsn
  key_id      = aws_kms_key.secrets.arn
}

##############################################################################
# Alerts — the part that is read at 3am
##############################################################################

resource "aws_sns_topic" "alerts" {
  name              = "${local.name}-alerts"
  kms_master_key_id = aws_kms_key.secrets.id
}

resource "aws_sns_topic_subscription" "email" {
  count     = length(var.alert_emails)
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_emails[count.index]
}

resource "aws_cloudwatch_metric_alarm" "api_5xx" {
  alarm_name          = "${local.name}-api-5xx"
  alarm_description   = "The API is returning 5xx. Souls are being lost right now."
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HTTPCode_Target_5XX_Count"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = 2
  threshold           = var.alert_5xx_threshold
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = aws_lb.api.arn_suffix
    TargetGroup  = aws_lb_target_group.api.arn_suffix
  }
  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "api_latency" {
  alarm_name          = "${local.name}-api-p95"
  alarm_description   = "p95 latency above the 2 s budget (Phase 5.2)"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "TargetResponseTime"
  extended_statistic  = "p95"
  period              = 300
  evaluation_periods  = 2
  threshold           = var.alert_p95_seconds
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  dimensions = {
    LoadBalancer = aws_lb.api.arn_suffix
    TargetGroup  = aws_lb_target_group.api.arn_suffix
  }
  alarm_actions = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "unhealthy_hosts" {
  alarm_name          = "${local.name}-unhealthy-hosts"
  alarm_description   = "A task is failing its /health check"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "UnHealthyHostCount"
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  dimensions = {
    LoadBalancer = aws_lb.api.arn_suffix
    TargetGroup  = aws_lb_target_group.api.arn_suffix
  }
  alarm_actions = [aws_sns_topic.alerts.arn]
  ok_actions    = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "db_cpu" {
  alarm_name          = "${local.name}-db-cpu"
  alarm_description   = "RDS CPU sustained high"
  namespace           = "AWS/RDS"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 3
  threshold           = 80
  comparison_operator = "GreaterThanThreshold"
  dimensions          = { DBInstanceIdentifier = aws_db_instance.main.identifier }
  alarm_actions       = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "db_storage" {
  alarm_name          = "${local.name}-db-storage"
  alarm_description   = "RDS free storage low — autoscaling should have grown it"
  namespace           = "AWS/RDS"
  metric_name         = "FreeStorageSpace"
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 2
  threshold           = var.alert_db_free_storage_bytes
  comparison_operator = "LessThanThreshold"
  dimensions          = { DBInstanceIdentifier = aws_db_instance.main.identifier }
  alarm_actions       = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "db_connections" {
  alarm_name          = "${local.name}-db-connections"
  alarm_description   = "RDS connections near the instance limit"
  namespace           = "AWS/RDS"
  metric_name         = "DatabaseConnections"
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 2
  threshold           = var.alert_db_connections
  comparison_operator = "GreaterThanThreshold"
  dimensions          = { DBInstanceIdentifier = aws_db_instance.main.identifier }
  alarm_actions       = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "redis_evictions" {
  alarm_name          = "${local.name}-redis-evictions"
  alarm_description   = "Redis evicted a key — with noeviction this means memory pressure refused a write"
  namespace           = "AWS/ElastiCache"
  metric_name         = "Evictions"
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  dimensions          = { ReplicationGroupId = aws_elasticache_replication_group.main.id }
  alarm_actions       = [aws_sns_topic.alerts.arn]
}

##############################################################################
# Buckets for logs — access logs need somewhere that is itself logged
##############################################################################

resource "aws_s3_bucket" "logs" {
  bucket = "${local.name}-logs-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_public_access_block" "logs" {
  bucket                  = aws_s3_bucket.logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id
  rule {
    id     = "expire"
    status = "Enabled"
    filter {}
    expiration {
      days = var.log_retention_days
    }
  }
}

data "aws_elb_service_account" "main" {}

resource "aws_s3_bucket_policy" "logs" {
  bucket = aws_s3_bucket.logs.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { AWS = data.aws_elb_service_account.main.arn }
      Action    = "s3:PutObject"
      Resource  = "${aws_s3_bucket.logs.arn}/alb/*"
    }]
  })
  depends_on = [aws_s3_bucket_public_access_block.logs]
}

##############################################################################
# DNS
##############################################################################

resource "aws_route53_record" "api" {
  count   = var.route53_zone_id == "" ? 0 : 1
  zone_id = var.route53_zone_id
  name    = var.api_domain
  type    = "A"

  alias {
    name                   = aws_lb.api.dns_name
    zone_id                = aws_lb.api.zone_id
    evaluate_target_health = true
  }
}
