output "load_balancer_ip" {
  description = "The external IP address of the load balancer"
  value       = google_compute_global_address.default.address
}

output "bucket_name" {
  description = "The name of the GCS bucket hosting the static website"
  value       = google_storage_bucket.static_site.name
}

output "certificate_id" {
  description = "The ID of the managed SSL certificate (check GCP console for provisioning status)"
  value       = var.enable_ssl ? google_compute_managed_ssl_certificate.default[0].id : "disabled"
}

output "cloud_armor_policy" {
  description = "The name of the Cloud Armor security policy"
  value       = var.enable_cloud_armor ? google_compute_security_policy.default[0].name : "disabled"
}
