##############################################################################
# Outputs an operator or the deploy pipeline needs.
##############################################################################

output "api_url" {
  description = "What the clients are built against (--dart-define=GOYE_API_URL)."
  value       = "https://${var.api_domain}"
}

output "alb_dns_name" {
  description = "Use this before DNS is live, or if the zone lives elsewhere."
  value       = aws_lb.api.dns_name
}

output "database_endpoint" {
  value     = aws_db_instance.main.address
  sensitive = false
}

output "database_name" {
  value = aws_db_instance.main.db_name
}

output "media_bucket" {
  value = aws_s3_bucket.media.bucket
}

output "media_cdn_domain" {
  value = aws_cloudfront_distribution.media.domain_name
}

output "ecs_cluster" {
  value = aws_ecs_cluster.main.name
}

output "ecs_service" {
  value = aws_ecs_service.api.name
}

output "ecr_repository_url" {
  value = aws_ecr_repository.api.repository_url
}

output "alerts_topic_arn" {
  value = aws_sns_topic.alerts.arn
}

output "ssm_prefix" {
  description = "Where the secrets live, for the deploy script."
  value       = "/${local.name}"
}

output "acm_validation_records" {
  description = "Only populated when route53_zone_id is empty: add these by hand."
  value = var.route53_zone_id == "" ? [
    for d in aws_acm_certificate.api.domain_validation_options : {
      name  = d.resource_record_name
      type  = d.resource_record_type
      value = d.resource_record_value
    }
  ] : []
}
