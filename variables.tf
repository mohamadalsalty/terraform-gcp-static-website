variable "project_id" {
  description = "The GCP project ID"
  type        = string
}

variable "region" {
  description = "The GCP region for regional resources"
  type        = string
  default     = "us-central1"
}

variable "bucket_name" {
  description = "The name of the GCS bucket for static website hosting (must be globally unique)"
  type        = string
}

variable "bucket_location" {
  description = "The location of the GCS bucket"
  type        = string
  default     = "US"
}

variable "cdn_default_ttl" {
  description = "Default TTL for CDN cached content in seconds"
  type        = number
  default     = 3600
}

variable "cdn_max_ttl" {
  description = "Maximum TTL for CDN cached content in seconds"
  type        = number
  default     = 86400
}

variable "cdn_client_ttl" {
  description = "Client TTL for CDN cached content in seconds"
  type        = number
  default     = 3600
}

variable "enable_ssl" {
  description = "Whether to provision a Google-managed SSL certificate and HTTPS resources"
  type        = bool
  default     = false
}

variable "domain" {
  description = "The domain name for the managed SSL certificate (required when enable_ssl = true)"
  type        = string
  default     = ""

  validation {
    condition     = var.enable_ssl == false || var.domain != ""
    error_message = "The domain variable must be set when enable_ssl is true."
  }
}

variable "enable_http_redirect" {
  description = "Whether to redirect HTTP to HTTPS when SSL is enabled"
  type        = bool
  default     = false
}

variable "enable_cloud_armor" {
  description = "Whether to provision a Cloud Armor security policy with WAF rules"
  type        = bool
  default     = false
}

variable "enable_monitoring" {
  description = "Whether to provision Cloud Monitoring uptime check and alerting"
  type        = bool
  default     = false
}

variable "monitoring_notification_email" {
  description = "Email address for monitoring alert notifications (required when enable_monitoring = true)"
  type        = string
  default     = ""

  validation {
    condition     = var.enable_monitoring == false || var.monitoring_notification_email != ""
    error_message = "The monitoring_notification_email variable must be set when enable_monitoring is true."
  }
}

variable "enable_logging" {
  description = "Whether to enable request logging on the backend bucket"
  type        = bool
  default     = false
}

variable "logging_sample_rate" {
  description = "Sample rate for backend bucket request logging (0.0 to 1.0)"
  type        = number
  default     = 1.0

  validation {
    condition     = var.logging_sample_rate >= 0 && var.logging_sample_rate <= 1
    error_message = "The logging_sample_rate must be between 0.0 and 1.0."
  }
}
