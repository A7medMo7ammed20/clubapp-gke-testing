# RabbitMQ Terraform Deployment Guide

This guide explains how to use Terraform to deploy RabbitMQ alongside your ClubApp staging infrastructure.

## Overview

The Terraform configuration now supports deploying RabbitMQ with the following features:

- **Production-ready deployment** with persistent storage
- **Configurable service types** (ClusterIP for internal access, LoadBalancer for external access)
- **Security-focused** with NetworkPolicy support and proper RBAC
- **Resource management** with configurable CPU/memory limits
- **Monitoring integration** with Prometheus metrics endpoint
- **Auto-generated secure credentials** with Terraform random providers
- **Pre-configured queues and exchanges** for ClubApp

## Files Added/Modified

### New Files
- `terraform/rabbitmq.tf` - Complete RabbitMQ deployment resources
- `terraform/terraform.tfvars.example` - Example configuration file

### Modified Files  
- `terraform/variables.tf` - Added RabbitMQ configuration variables
- `terraform/outputs.tf` - Added RabbitMQ connection details and management commands
- `terraform/kubernetes.tf` - Updated app-env secret with RabbitMQ credentials

## Quick Start

### 1. Configure Variables

Copy and customize the example variables file:
```bash
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` to enable RabbitMQ:
```hcl
# Enable RabbitMQ
rabbitmq_enabled = true
rabbitmq_service_type = "ClusterIP"  # or "LoadBalancer" for external access
```

### 2. Deploy Infrastructure

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

### 3. Access RabbitMQ

After deployment, Terraform outputs provide connection details:
```bash
# View all outputs
terraform output

# Get specific RabbitMQ information
terraform output rabbitmq_uri
terraform output rabbitmq_management_url
```

## Configuration Options

### Service Types

#### ClusterIP (Recommended for Production)
```hcl
rabbitmq_service_type = "ClusterIP"
rabbitmq_network_policy_enabled = true
```
- Internal access only
- Secure with NetworkPolicy rules
- Access via port-forwarding: `kubectl -n clubapp-staging port-forward svc/rabbitmq 15672:15672`

#### LoadBalancer (Testing Only)
```hcl
rabbitmq_service_type = "LoadBalancer"
rabbitmq_network_policy_enabled = false
```
- External access with public IP
- **⚠️ WARNING: Only use for testing! Exposes RabbitMQ to the internet**
- Access via external IP (provided in GCP Console)

### Resource Configuration

#### Development/Testing
```hcl
machine_type = "e2-medium" 
rabbitmq_cpu_request = "100m"
rabbitmq_cpu_limit = "500m"
rabbitmq_memory_request = "512Mi"
rabbitmq_memory_limit = "1Gi"
rabbitmq_storage_size = "10Gi"
rabbitmq_storage_class = "standard-rwo"
```

#### Production
```hcl
machine_type = "e2-standard-4"
rabbitmq_cpu_request = "200m"
rabbitmq_cpu_limit = "2000m"
rabbitmq_memory_request = "1Gi"
rabbitmq_memory_limit = "4Gi"
rabbitmq_storage_size = "50Gi"
rabbitmq_storage_class = "premium-rwo"  # SSD storage
```

## RabbitMQ Variables Reference

### Core Configuration
| Variable | Default | Description |
|----------|---------|-------------|
| `rabbitmq_enabled` | `true` | Enable/disable RabbitMQ deployment |
| `rabbitmq_service_type` | `"ClusterIP"` | Service type (`ClusterIP` or `LoadBalancer`) |
| `rabbitmq_username` | `"rmq_admin"` | Admin username (password auto-generated) |

### Storage & Performance
| Variable | Default | Description |
|----------|---------|-------------|
| `rabbitmq_storage_size` | `"10Gi"` | Persistent volume size |
| `rabbitmq_storage_class` | `"standard-rwo"` | Storage class (`standard-rwo`, `premium-rwo`) |
| `rabbitmq_image_tag` | `"3.13.7-management"` | Docker image tag |

### Resource Limits
| Variable | Default | Description |
|----------|---------|-------------|
| `rabbitmq_cpu_request` | `"100m"` | CPU request |
| `rabbitmq_cpu_limit` | `"1000m"` | CPU limit |
| `rabbitmq_memory_request` | `"512Mi"` | Memory request |
| `rabbitmq_memory_limit` | `"1Gi"` | Memory limit |

### Security & Networking
| Variable | Default | Description |
|----------|---------|-------------|
| `rabbitmq_network_policy_enabled` | `false` | Enable NetworkPolicy rules |

### Application Settings
| Variable | Default | Description |
|----------|---------|-------------|
| `rabbitmq_queue_name` | `"clubapp_queue"` | Default queue name |
| `rabbitmq_exchange_name` | `"clubapp_exchange"` | Default exchange name |

## Terraform Outputs

After deployment, the following outputs are available:

### Connection Information
- `rabbitmq_uri` - Complete AMQP URI with credentials
- `rabbitmq_host` - Internal hostname  
- `rabbitmq_username` - Admin username
- `rabbitmq_password` - Admin password (sensitive)

### Service Information  
- `rabbitmq_service_name` - Kubernetes service name
- `rabbitmq_service_type` - Service type used
- `rabbitmq_management_url` - Management UI URL
- `rabbitmq_prometheus_url` - Metrics endpoint URL

### Management Commands
- `rabbitmq_port_forward_management` - kubectl command for UI access
- `rabbitmq_port_forward_amqp` - kubectl command for AMQP access

## Application Integration

The main application automatically receives RabbitMQ credentials through the `app-env` Kubernetes secret:

```bash
# Environment variables available to your app:
RABBITMQ_URI=amqp://rmq_admin:password@rabbitmq.clubapp-staging.svc.cluster.local:5672
RABBITMQ_HOST=rabbitmq.clubapp-staging.svc.cluster.local
RABBITMQ_PORT=5672
RABBITMQ_MANAGEMENT_PORT=15672
RABBITMQ_USERNAME=rmq_admin
RABBITMQ_PASSWORD=<auto-generated>
RABBITMQ_QUEUE_NAME=clubapp_queue
RABBITMQ_EXCHANGE_NAME=clubapp_exchange
RABBITMQ_VHOST=/
```

## Management & Monitoring

### Access Management UI

#### With ClusterIP (Secure)
```bash
kubectl -n clubapp-staging port-forward svc/rabbitmq 15672:15672
# Open http://localhost:15672 in your browser
```

#### With LoadBalancer (Testing Only)
```bash
# Get external IP
kubectl -n clubapp-staging get svc rabbitmq
# Open http://EXTERNAL-IP:15672 in your browser
```

### View Logs
```bash
kubectl -n clubapp-staging logs -l app=rabbitmq -f
```

### Check Status
```bash
kubectl -n clubapp-staging get pods -l app=rabbitmq
kubectl -n clubapp-staging describe deployment rabbitmq
```

### Prometheus Metrics
Metrics are available at:
- Internal: `http://rabbitmq.clubapp-staging.svc.cluster.local:15692/metrics`
- Port-forward: `kubectl -n clubapp-staging port-forward svc/rabbitmq 15692:15692`

## Security Best Practices

### Production Deployment
```hcl
rabbitmq_service_type = "ClusterIP"
rabbitmq_network_policy_enabled = true
rabbitmq_storage_class = "premium-rwo"
```

### Testing/Development
```hcl
rabbitmq_service_type = "LoadBalancer"  # ⚠️ External access for testing only
rabbitmq_network_policy_enabled = false
```

## Troubleshooting

### Common Issues

#### 1. RabbitMQ Pod Not Starting
```bash
kubectl -n clubapp-staging describe pod -l app=rabbitmq
kubectl -n clubapp-staging logs -l app=rabbitmq
```
**Common causes:**
- Insufficient resources (increase CPU/memory limits)
- Storage issues (check PVC status)
- Image pull issues

#### 2. Connection Refused
```bash
kubectl -n clubapp-staging get svc rabbitmq
kubectl -n clubapp-staging get endpoints rabbitmq
```
**Common causes:**  
- Service not ready (check pod status)
- NetworkPolicy blocking access (disable for testing)
- Wrong hostname/port in application

#### 3. Authentication Failures
```bash
kubectl -n clubapp-staging get secret rabbitmq-admin -o yaml
```
**Common causes:**
- Incorrect credentials in app-env secret
- Password mismatch between secrets

### Reset RabbitMQ
```bash
kubectl -n clubapp-staging delete deployment rabbitmq
kubectl -n clubapp-staging delete pvc rabbitmq-data  # ⚠️ Deletes all data
terraform apply  # Recreate with fresh data
```

## Migration from PowerShell Scripts

If you're migrating from `scripts/rabbitmq.ps1` to Terraform:

1. **Set `rabbitmq_enabled = true`** in terraform.tfvars
2. **Remove existing RabbitMQ resources**: `kubectl -n clubapp-staging delete deployment,service,pvc,secret,configmap -l app=rabbitmq`
3. **Apply Terraform**: `terraform apply`
4. **Update application secrets**: The app-env secret is automatically updated with new credentials

## Advanced Configuration

### Custom RabbitMQ Configuration
Modify the `rabbitmq.conf` section in `terraform/rabbitmq.tf`:
```hcl
data = {
  "rabbitmq.conf" = <<-EOT
    vm_memory_high_watermark.relative = 0.7
    disk_free_limit.absolute = 2GB
    # Add your custom settings here
  EOT
}
```

### Custom Queue/Exchange Definitions
Modify the `definitions.json` in the `rabbitmq_advanced_config` resource to add additional queues, exchanges, or bindings.

## Summary

This Terraform configuration provides a production-ready RabbitMQ deployment that integrates seamlessly with your existing ClubApp infrastructure. It supports both secure internal access for production and external access for testing, with comprehensive monitoring and management capabilities.

For questions or issues, refer to the troubleshooting section or review the Terraform state and Kubernetes resources.
