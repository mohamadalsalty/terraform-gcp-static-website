# GCP Static Website Infrastructure

Terraform-managed infrastructure for hosting a static website (HTML & CSS) on Google Cloud Platform with a global HTTP(S) load balancer, Cloud CDN, and a premium-tier static IP.

## Architecture

```
                    ┌─────────────────┐
                    │   Cloud Armor   │ (optional)
                    │  Edge Policy    │
                    └────────┬────────┘
                             │
Internet ──► Premium IP ──► HTTP(S) Load Balancer ──► Cloud CDN ──► GCS Bucket
              (global)       │                         (edge cache)   (static site)
                             ├── HTTP  (port 80)
                             └── HTTPS (port 443, optional)
                                  │
                          Google-Managed SSL
                           (optional)

Cloud Monitoring ──► Uptime Check + Email Alerts (optional)
Cloud Logging    ──► GCS Access Logs (optional)
```

**Core resources (always created):**
- GCS bucket with static website configuration
- Global external HTTP(S) load balancer
- Backend bucket with Cloud CDN enabled
- Premium-tier global static IP address
- GCP API enablement (Compute, Storage, Monitoring, Logging)

**Optional resources (feature flags):**
- Google-managed SSL certificate + HTTPS proxy + port 443 forwarding
- HTTP-to-HTTPS redirect
- Cloud Armor edge security policy (IP-based rules)
- Cloud Monitoring uptime check + email alerting
- Cloud Logging via GCS access logs

## Prerequisites

- [Terraform](https://www.terraform.io/downloads) >= 1.0
- [Google Cloud SDK](https://cloud.google.com/sdk/docs/install) (authenticated)
- A GCP project with billing enabled

## Quick Start

1. **Clone and configure**
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your project_id and bucket_name
   ```

2. **Initialize and deploy**
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

3. **Access your site**
   ```bash
   # Get the load balancer IP
   terraform output load_balancer_ip
   # Visit http://<IP> in your browser
   ```

4. **Update static content**

   Edit files in `site/` and run `terraform apply` to upload changes.

## Variables

### Required

| Variable | Type | Description |
|----------|------|-------------|
| `project_id` | `string` | GCP project ID |
| `bucket_name` | `string` | GCS bucket name (must be globally unique) |

### Optional

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `region` | `string` | `us-central1` | GCP region |
| `bucket_location` | `string` | `US` | GCS bucket location |
| `cdn_default_ttl` | `number` | `3600` | CDN default TTL (seconds) |
| `cdn_max_ttl` | `number` | `86400` | CDN max TTL (seconds) |
| `cdn_client_ttl` | `number` | `3600` | CDN client TTL (seconds) |

### Feature Flags

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `enable_ssl` | `bool` | `false` | Provision managed SSL certificate + HTTPS |
| `domain` | `string` | `""` | Domain for SSL cert (required when `enable_ssl = true`) |
| `enable_http_redirect` | `bool` | `false` | Redirect HTTP to HTTPS (requires `enable_ssl`) |
| `enable_cloud_armor` | `bool` | `false` | Provision Cloud Armor edge security policy |
| `enable_monitoring` | `bool` | `false` | Provision uptime check + email alerting |
| `monitoring_notification_email` | `string` | `""` | Alert email (required when `enable_monitoring = true`) |
| `enable_logging` | `bool` | `false` | Enable GCS access logging |
| `logging_sample_rate` | `number` | `1.0` | Log sample rate (0.0 to 1.0) |

## Feature Flag Examples

**HTTP only (default):**
```hcl
project_id  = "my-project"
bucket_name = "my-static-site"
```

**Enable HTTPS with managed certificate:**
```hcl
project_id  = "my-project"
bucket_name = "my-static-site"
enable_ssl  = true
domain      = "example.com"
```

**HTTPS + HTTP redirect + Cloud Armor + monitoring:**
```hcl
project_id                    = "my-project"
bucket_name                   = "my-static-site"
enable_ssl                    = true
domain                        = "example.com"
enable_http_redirect          = true
enable_cloud_armor            = true
enable_monitoring             = true
monitoring_notification_email = "ops@example.com"
```

## Outputs

| Output | Description |
|--------|-------------|
| `load_balancer_ip` | Global static IP address (use for DNS A record) |
| `bucket_name` | GCS bucket name |
| `certificate_id` | Managed SSL certificate ID (or `"disabled"`) |
| `cloud_armor_policy` | Cloud Armor policy name (or `"disabled"`) |

## File Structure

```
.
├── apis.tf                    # GCP API enablement
├── main.tf                    # All infrastructure resources
├── outputs.tf                 # Terraform outputs
├── provider.tf                # Google provider configuration
├── variables.tf               # Variable definitions
├── terraform.tfvars           # Your variable values (gitignored)
├── terraform.tfvars.example   # Example variable values (committed)
├── site/                      # Static website content
│   ├── index.html
│   └── style.css
└── openspec/                  # Change management specs
```

## Cost Estimate

| Resource | Approximate Cost |
|----------|-----------------|
| Premium static IP | ~$7/month |
| Load balancer | ~$18/month |
| Cloud CDN | Egress-based ($0.02-0.08/GB) |
| GCS storage | ~$0.02/GB/month |
| Cloud Armor (optional) | ~$5/month + $0.75/million requests |
| Managed SSL certificate | Free |
| Uptime checks (optional) | Free (up to 100) |
| Cloud Logging (optional) | $0.50/GB ingested |

**Baseline cost (HTTP only): ~$25/month** with minimal traffic.

## DNS Setup

After deploying, point your domain to the load balancer IP:

```bash
terraform output load_balancer_ip
# Add an A record: example.com → <IP>
```

If using SSL, ensure DNS is configured **before** or immediately after enabling `enable_ssl = true`. The managed certificate takes 15-60 minutes to provision once DNS resolves to the load balancer IP.
