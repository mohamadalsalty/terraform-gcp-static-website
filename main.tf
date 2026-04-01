# -----------------------------------------------------------------------------
# Cloud Storage — Static Website Bucket
# -----------------------------------------------------------------------------

resource "google_storage_bucket" "static_site" {
  name                        = var.bucket_name
  location                    = var.bucket_location
  force_destroy               = true
  uniform_bucket_level_access = true

  website {
    main_page_suffix = "index.html"
    not_found_page   = "404.html"
  }

  dynamic "logging" {
    for_each = var.enable_logging ? [1] : []
    content {
      log_bucket        = google_storage_bucket.access_logs[0].name
      log_object_prefix = "access-logs"
    }
  }
}

resource "google_storage_bucket" "access_logs" {
  count                       = var.enable_logging ? 1 : 0
  name                        = "${var.bucket_name}-access-logs"
  location                    = var.bucket_location
  force_destroy               = true
  uniform_bucket_level_access = true

  lifecycle_rule {
    condition {
      age = 30
    }
    action {
      type = "Delete"
    }
  }
}

resource "google_storage_bucket_iam_member" "public_read" {
  bucket = google_storage_bucket.static_site.name
  role   = "roles/storage.objectViewer"
  member = "allUsers"
}

# -----------------------------------------------------------------------------
# Static Content — Upload HTML & CSS
# -----------------------------------------------------------------------------

resource "google_storage_bucket_object" "index_html" {
  name         = "index.html"
  bucket       = google_storage_bucket.static_site.name
  source       = "${path.module}/site/index.html"
  content_type = "text/html"
}

resource "google_storage_bucket_object" "style_css" {
  name         = "style.css"
  bucket       = google_storage_bucket.static_site.name
  source       = "${path.module}/site/style.css"
  content_type = "text/css"
}

# -----------------------------------------------------------------------------
# Global Static IP — Premium Tier
# -----------------------------------------------------------------------------

resource "google_compute_global_address" "default" {
  name         = "${var.bucket_name}-lb-ip"
  address_type = "EXTERNAL"
}

# -----------------------------------------------------------------------------
# Backend Bucket with Cloud CDN
# -----------------------------------------------------------------------------

resource "google_compute_backend_bucket" "static_site" {
  name                 = "${var.bucket_name}-backend"
  bucket_name          = google_storage_bucket.static_site.name
  enable_cdn           = true
  edge_security_policy = var.enable_cloud_armor ? google_compute_security_policy.default[0].self_link : null

  cdn_policy {
    cache_mode  = "CACHE_ALL_STATIC"
    default_ttl = var.cdn_default_ttl
    max_ttl     = var.cdn_max_ttl
    client_ttl  = var.cdn_client_ttl
  }
}

# -----------------------------------------------------------------------------
# HTTP(S) Load Balancer
# -----------------------------------------------------------------------------

resource "google_compute_url_map" "default" {
  name            = "${var.bucket_name}-url-map"
  default_service = google_compute_backend_bucket.static_site.self_link
}

resource "google_compute_target_http_proxy" "default" {
  name    = "${var.bucket_name}-http-proxy"
  url_map = var.enable_ssl && var.enable_http_redirect ? google_compute_url_map.redirect[0].self_link : google_compute_url_map.default.self_link
}

resource "google_compute_global_forwarding_rule" "default" {
  name       = "${var.bucket_name}-forwarding-rule"
  target     = google_compute_target_http_proxy.default.self_link
  ip_address = google_compute_global_address.default.address
  port_range = "80"
}

# -----------------------------------------------------------------------------
# Managed SSL Certificate (conditional)
# -----------------------------------------------------------------------------

resource "google_compute_managed_ssl_certificate" "default" {
  count = var.enable_ssl ? 1 : 0
  name  = "${var.bucket_name}-ssl-cert"

  managed {
    domains = [var.domain]
  }
}

# -----------------------------------------------------------------------------
# HTTPS Target Proxy (conditional)
# -----------------------------------------------------------------------------

resource "google_compute_target_https_proxy" "default" {
  count            = var.enable_ssl ? 1 : 0
  name             = "${var.bucket_name}-https-proxy"
  url_map          = google_compute_url_map.default.self_link
  ssl_certificates = [google_compute_managed_ssl_certificate.default[0].self_link]
}

# -----------------------------------------------------------------------------
# HTTPS Forwarding Rule — Port 443 (conditional)
# -----------------------------------------------------------------------------

resource "google_compute_global_forwarding_rule" "https" {
  count      = var.enable_ssl ? 1 : 0
  name       = "${var.bucket_name}-https-forwarding-rule"
  target     = google_compute_target_https_proxy.default[0].self_link
  ip_address = google_compute_global_address.default.address
  port_range = "443"
}

# -----------------------------------------------------------------------------
# HTTP-to-HTTPS Redirect URL Map (conditional)
# -----------------------------------------------------------------------------

# -----------------------------------------------------------------------------
# Cloud Monitoring (conditional)
# -----------------------------------------------------------------------------

resource "google_monitoring_notification_channel" "email" {
  count        = var.enable_monitoring ? 1 : 0
  display_name = "${var.bucket_name} Alert Email"
  type         = "email"

  labels = {
    email_address = var.monitoring_notification_email
  }
}

resource "google_monitoring_uptime_check_config" "default" {
  count        = var.enable_monitoring ? 1 : 0
  display_name = "${var.bucket_name} Uptime Check"
  timeout      = "10s"
  period       = "60s"

  http_check {
    path           = "/"
    port           = 80
    use_ssl        = false
    request_method = "GET"
  }

  monitored_resource {
    type = "uptime_url"
    labels = {
      project_id = var.project_id
      host       = google_compute_global_address.default.address
    }
  }
}

resource "google_monitoring_alert_policy" "uptime" {
  count        = var.enable_monitoring ? 1 : 0
  display_name = "${var.bucket_name} Uptime Alert"
  combiner     = "OR"

  conditions {
    display_name = "Uptime check failing"
    condition_threshold {
      filter          = "resource.type = \"uptime_url\" AND metric.type = \"monitoring.googleapis.com/uptime_check/check_passed\" AND metric.labels.check_id = \"${google_monitoring_uptime_check_config.default[0].uptime_check_id}\""
      comparison      = "COMPARISON_GT"
      threshold_value = 1
      duration        = "300s"

      aggregations {
        alignment_period     = "1200s"
        per_series_aligner   = "ALIGN_NEXT_OLDER"
        cross_series_reducer = "REDUCE_COUNT_FALSE"
        group_by_fields      = ["resource.label.project_id", "resource.label.host"]
      }

      trigger {
        count = 1
      }
    }
  }

  notification_channels = [google_monitoring_notification_channel.email[0].name]

  alert_strategy {
    auto_close = "1800s"
  }
}

# -----------------------------------------------------------------------------
# Cloud Armor Security Policy (conditional)
# -----------------------------------------------------------------------------

resource "google_compute_security_policy" "default" {
  count = var.enable_cloud_armor ? 1 : 0
  name  = "${var.bucket_name}-security-policy"
  type  = "CLOUD_ARMOR_EDGE"

  # Default rule — allow all traffic
  rule {
    action   = "allow"
    priority = "2147483647"
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
    description = "Default rule: allow all traffic"
  }

  # Example: deny a specific IP range (add real IPs to block)
  # Uncomment and modify to block specific IPs:
  # rule {
  #   action   = "deny(403)"
  #   priority = "1000"
  #   match {
  #     versioned_expr = "SRC_IPS_V1"
  #     config {
  #       src_ip_ranges = ["192.0.2.0/24"]
  #     }
  #   }
  #   description = "Block specific IP range"
  # }
}

resource "google_compute_url_map" "redirect" {
  count = var.enable_ssl && var.enable_http_redirect ? 1 : 0
  name  = "${var.bucket_name}-http-redirect"

  default_url_redirect {
    https_redirect         = true
    redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
    strip_query            = false
  }
}
