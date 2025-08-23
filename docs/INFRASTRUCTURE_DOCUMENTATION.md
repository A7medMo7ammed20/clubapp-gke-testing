# ClubApp Infrastructure Documentation

## Table of Contents
1. [Terraform Overview](#terraform-overview)
2. [Production Enhancements](#production-enhancements)
3. [Essential Commands Reference](#essential-commands-reference)
4. [Deployment Best Practices](#deployment-best-practices)
5. [Adding New Services](#adding-new-services)
6. [Troubleshooting Guide](#troubleshooting-guide)

---

## 1. Terraform Overview

### File Structure and Purposes

#### **main.tf**
- **Purpose**: Entry point and provider configurations
- **Actions**: 
  - Configures Google Cloud Provider with authentication
  - Sets up MongoDB Atlas provider
  - Defines required provider versions
  - Manages provider authentication and project settings

#### **variables.tf**
- **Purpose**: Defines all input variables and their defaults
- **Actions**:
  - GCP project configuration (project ID, region, zone)
  - GKE cluster settings (node counts, machine types, disk sizes)
  - MongoDB Atlas configuration (cluster names, regions, credentials)
  - RabbitMQ configuration (resources, authentication, storage)
  - Application environment variables

#### **terraform.tfvars**
- **Purpose**: Contains actual values for variables (environment-specific)
- **Actions**:
  - Overrides default variable values
  - Contains sensitive information (should be gitignored)
  - Environment-specific configuration

#### **gke.tf**
- **Purpose**: Google Kubernetes Engine cluster and networking setup
- **Actions**:
  - Creates VPC network and subnet
  - Sets up Cloud Router and Cloud NAT for egress traffic
  - Provisions GKE cluster with optimized configuration
  - Creates node pool with auto-scaling
  - Configures network security and IP allocation

#### **mongodb.tf**
- **Purpose**: MongoDB Atlas cluster and database configuration
- **Actions**:
  - Creates MongoDB Atlas cluster (M10 tier)
  - Provisions database user with specific permissions
  - Sets up IP access lists for GKE cluster access
  - Configures backup and scaling settings
  - Manages connection strings and credentials

#### **rabbitmq.tf**
- **Purpose**: RabbitMQ messaging service deployment
- **Actions**:
  - Generates secure passwords and hashes
  - Creates ConfigMaps for RabbitMQ configuration
  - Sets up persistent storage (PVC)
  - Deploys RabbitMQ with management interface
  - Configures service discovery and networking
  - Implements network policies for security

#### **kubernetes.tf**
- **Purpose**: Kubernetes resources and application configuration
- **Actions**:
  - Creates application namespace with security policies
  - Generates secrets for MongoDB and RabbitMQ credentials
  - Sets up service accounts with workload identity
  - Creates ConfigMaps for application configuration

#### **outputs.tf**
- **Purpose**: Exposes important resource information
- **Actions**:
  - Outputs connection strings and endpoints
  - Provides kubectl connection commands
  - Exposes service credentials (marked as sensitive)
  - Generates environment file content

### Step-by-Step Terraform Apply Process

#### **Phase 1: Planning (terraform plan)**
1. **Authentication**: Validates GCP and MongoDB Atlas credentials
2. **State Check**: Compares desired state with current infrastructure
3. **Dependency Resolution**: Creates resource dependency graph
4. **Change Detection**: Identifies resources to create, modify, or destroy
5. **Validation**: Checks configuration syntax and resource constraints

#### **Phase 2: Infrastructure Creation (terraform apply)**

**Step 1: Networking Infrastructure**
```
1. google_compute_address.nat_ip
2. google_compute_router.router
3. google_compute_router_nat.nat
```

**Step 2: GKE Cluster**
```
1. google_container_cluster.primary
2. google_container_node_pool.primary_nodes
```

**Step 3: MongoDB Atlas Resources**
```
1. random_password.mongodb_password
2. mongodbatlas_cluster.cluster
3. mongodbatlas_database_user.user
4. mongodbatlas_project_ip_access_list (multiple)
```

**Step 4: Kubernetes Resources**
```
1. kubernetes_namespace.app_namespace
2. kubernetes_secret.app_env
3. kubernetes_config_map.app_config
4. kubernetes_service_account.app_service_account
```

**Step 5: RabbitMQ Resources (if enabled)**
```
1. random_password.rabbitmq_password
2. random_password.rabbitmq_erlang_cookie
3. random_bytes.rabbitmq_salt
4. kubernetes_config_map.rabbitmq_config
5. kubernetes_config_map.rabbitmq_advanced_config
6. kubernetes_secret.rabbitmq_admin
7. kubernetes_persistent_volume_claim.rabbitmq_data
8. kubernetes_deployment.rabbitmq
9. kubernetes_service.rabbitmq
10. kubernetes_network_policy.rabbitmq (if enabled)
```

**Step 6: IAM Bindings**
```
1. google_service_account_iam_member.workload_identity_binding
```

#### **Phase 3: State Management**
- Updates `terraform.tfstate` with resource details
- Creates state backup (`terraform.tfstate.backup`)
- Records resource dependencies and metadata

---

## 2. Production Enhancements

### Infrastructure Scaling

#### **GKE Cluster Improvements**
```hcl
# Enhanced production configuration
machine_type = "e2-standard-4"        # More CPU/Memory
min_nodes    = 3                       # Higher availability
max_nodes    = 10                      # Better auto-scaling
disk_size_gb = 100                     # More storage

# Add preemptible nodes for cost optimization
preemptible = false                    # Stable nodes for production
```

#### **MongoDB Atlas Production Settings**
```hcl
# Upgrade to production tier
provider_instance_size_name = "M30"    # Production-ready size
backup_enabled = true                  # Automated backups
pit_enabled = true                     # Point-in-time recovery
cloud_backup = true                    # Cloud provider backups

# Multi-region setup
regions_config {
  region_name     = "US_CENTRAL"
  electable_nodes = 3
  priority        = 7
}
regions_config {
  region_name     = "US_EAST_1"
  electable_nodes = 2
  priority        = 6
}
```

#### **RabbitMQ Production Configuration**
```hcl
# Resource scaling
rabbitmq_cpu_request = "500m"
rabbitmq_cpu_limit = "2000m"
rabbitmq_memory_request = "1Gi"
rabbitmq_memory_limit = "4Gi"

# Storage improvements
rabbitmq_storage_class = "premium-rwo"  # SSD storage
rabbitmq_storage_size = "50Gi"          # More storage

# High availability
replicas = 3                           # Cluster setup
```

### Security Enhancements

#### **Network Security**
```yaml
# Enable network policies
rabbitmq_network_policy_enabled = true

# Private GKE cluster
private_cluster_config {
  enable_private_nodes    = true
  enable_private_endpoint = false
  master_ipv4_cidr_block = "10.13.0.0/28"
}

# Authorized networks for API server
master_authorized_networks_config {
  enabled = true
  cidr_blocks {
    cidr_block   = "10.0.0.0/8"
    display_name = "internal"
  }
}
```

#### **Secret Management**
```bash
# Use Google Secret Manager instead of Kubernetes secrets
gcloud secrets create mongodb-password --data-file=-
gcloud secrets create rabbitmq-password --data-file=-

# Enable Workload Identity for secure access
```

#### **Monitoring and Logging**
```hcl
# Enable GKE monitoring
monitoring_service = "monitoring.googleapis.com/kubernetes"
logging_service = "logging.googleapis.com/kubernetes"

# Add Prometheus/Grafana
resource "kubernetes_namespace" "monitoring" {
  metadata {
    name = "monitoring"
  }
}
```

### Database Production Setup

#### **MongoDB Atlas Advanced Configuration**
```json
{
  "advanced_configuration": {
    "minimum_enabled_tls_protocol": "TLS1_2",
    "no_table_scan": true,
    "oplog_size_mb": 4096,
    "sample_size_bi_connector": 500,
    "slow_operation_threshold_ms": 100
  }
}
```

#### **Connection Pool Management**
```javascript
// Application-level connection optimization
const mongoOptions = {
  maxPoolSize: 50,
  minPoolSize: 5,
  maxIdleTimeMS: 30000,
  serverSelectionTimeoutMS: 5000,
  socketTimeoutMS: 45000,
  bufferMaxEntries: 0,
  readPreference: 'secondaryPreferred'
};
```

---

## 3. Essential Commands Reference

### Terraform Commands

#### **Basic Operations**
```bash
# Initialize Terraform
terraform init

# Plan changes
terraform plan -var-file=terraform.tfvars

# Apply changes
terraform apply -var-file=terraform.tfvars

# Destroy infrastructure
terraform destroy -var-file=terraform.tfvars

# Format code
terraform fmt -recursive

# Validate configuration
terraform validate
```

#### **State Management**
```bash
# List resources in state
terraform state list

# Show resource details
terraform state show kubernetes_deployment.rabbitmq

# Import existing resource
terraform import google_container_cluster.primary projects/PROJECT_ID/locations/ZONE/clusters/CLUSTER_NAME

# Refresh state
terraform refresh -var-file=terraform.tfvars
```

#### **Targeted Operations**
```bash
# Apply specific resource
terraform apply -target=mongodbatlas_cluster.cluster

# Destroy specific resource
terraform destroy -target=kubernetes_deployment.rabbitmq

# Plan for specific resource
terraform plan -target=random_password.rabbitmq_password
```

### Kubernetes Commands

#### **Cluster Management**
```bash
# Connect to cluster
gcloud container clusters get-credentials clubapp-staging-cluster --zone us-central1-a --project clubapp-staging-portal

# Get cluster info
kubectl cluster-info
kubectl get nodes -o wide

# Manage namespaces
kubectl get namespaces
kubectl describe namespace clubapp-staging
```

#### **Pod and Deployment Management**
```bash
# View deployments
kubectl get deployments -n clubapp-staging
kubectl describe deployment rabbitmq -n clubapp-staging

# View pods
kubectl get pods -n clubapp-staging -o wide
kubectl logs -f deployment/rabbitmq -n clubapp-staging

# Scale deployments
kubectl scale deployment rabbitmq --replicas=3 -n clubapp-staging

# Update deployment
kubectl set image deployment/rabbitmq rabbitmq=rabbitmq:3.13.8-management -n clubapp-staging
```

#### **Service and Networking**
```bash
# View services
kubectl get services -n clubapp-staging
kubectl describe service rabbitmq -n clubapp-staging

# Port forwarding
kubectl port-forward svc/rabbitmq 15672:15672 -n clubapp-staging
kubectl port-forward svc/rabbitmq 5672:5672 -n clubapp-staging

# Check endpoints
kubectl get endpoints -n clubapp-staging
```

#### **Storage and Secrets**
```bash
# View persistent volumes
kubectl get pv
kubectl get pvc -n clubapp-staging

# Manage secrets
kubectl get secrets -n clubapp-staging
kubectl describe secret app-env -n clubapp-staging

# View secret values (base64 encoded)
kubectl get secret app-env -n clubapp-staging -o yaml
```

#### **Troubleshooting**
```bash
# Debug pods
kubectl get events -n clubapp-staging --sort-by='.lastTimestamp'
kubectl describe pod <pod-name> -n clubapp-staging
kubectl exec -it <pod-name> -n clubapp-staging -- /bin/bash

# Check resource usage
kubectl top nodes
kubectl top pods -n clubapp-staging

# Network debugging
kubectl run netshoot --rm -it --image=nicolaka/netshoot -- /bin/bash
```

### MongoDB Atlas Commands

#### **Atlas CLI Operations**
```bash
# Install Atlas CLI
curl -fLo atlas.deb https://fastdl.mongodb.org/mongocli/mongodb-atlas-cli_1.14.0_linux_x86_64.deb

# Login
atlas auth login

# List projects
atlas projects list

# Get cluster info
atlas clusters list --projectId <project-id>
atlas clusters describe <cluster-name> --projectId <project-id>

# Database users
atlas dbusers list --projectId <project-id>
atlas dbusers create atlasAdmin --username <username> --password <password> --projectId <project-id>

# View metrics
atlas metrics processes <hostname:port> --projectId <project-id>
```

#### **MongoDB Shell Commands**
```javascript
// Connect to Atlas
mongosh "mongodb+srv://username:password@cluster.mongodb.net/database"

// Database operations
use clubapp_staging
show collections
db.stats()

// User management
db.createUser({
  user: "appuser",
  pwd: "password",
  roles: [
    { role: "readWrite", db: "clubapp_staging" },
    { role: "dbAdmin", db: "clubapp_staging" }
  ]
})

// Index management
db.users.createIndex({ email: 1 }, { unique: true })
db.users.getIndexes()

// Performance monitoring
db.currentOp()
db.serverStatus()
```

### RabbitMQ Management Commands

#### **RabbitMQ CLI (Inside Container)**
```bash
# Execute commands in RabbitMQ pod
kubectl exec -it deployment/rabbitmq -n clubapp-staging -- rabbitmqctl status

# User management
kubectl exec -it deployment/rabbitmq -n clubapp-staging -- rabbitmqctl list_users
kubectl exec -it deployment/rabbitmq -n clubapp-staging -- rabbitmqctl add_user newuser password
kubectl exec -it deployment/rabbitmq -n clubapp-staging -- rabbitmqctl set_user_tags newuser administrator

# Queue management
kubectl exec -it deployment/rabbitmq -n clubapp-staging -- rabbitmqctl list_queues
kubectl exec -it deployment/rabbitmq -n clubapp-staging -- rabbitmqctl list_exchanges

# Permissions
kubectl exec -it deployment/rabbitmq -n clubapp-staging -- rabbitmqctl set_permissions -p / username ".*" ".*" ".*"
kubectl exec -it deployment/rabbitmq -n clubapp-staging -- rabbitmqctl list_permissions
```

#### **HTTP API Commands**
```bash
# Get overview (requires port-forward)
curl -u rmq_admin:password http://localhost:15672/api/overview

# List queues
curl -u rmq_admin:password http://localhost:15672/api/queues

# List exchanges
curl -u rmq_admin:password http://localhost:15672/api/exchanges

# Get cluster status
curl -u rmq_admin:password http://localhost:15672/api/nodes
```

---

## 4. Deployment Best Practices

### Pre-Deployment Checklist

#### **Infrastructure Validation**
- [ ] Run `terraform plan` and review all changes
- [ ] Validate variable files contain correct values
- [ ] Check resource quotas and limits
- [ ] Verify network configurations and firewall rules
- [ ] Ensure backup strategies are in place

#### **Security Validation**
- [ ] Rotate secrets and passwords
- [ ] Review IAM permissions and service accounts
- [ ] Enable network policies in production
- [ ] Configure HTTPS/TLS for all services
- [ ] Enable audit logging

#### **Application Readiness**
- [ ] Docker images are built and pushed
- [ ] Environment variables are configured
- [ ] Database migrations are prepared
- [ ] Health check endpoints are implemented
- [ ] Resource requests/limits are set appropriately

### Staging Deployment Process

#### **Step 1: Infrastructure Setup**
```bash
# 1. Initialize Terraform
terraform init -upgrade

# 2. Plan infrastructure
terraform plan -var-file=terraform.tfvars -out=tfplan

# 3. Apply infrastructure
terraform apply tfplan

# 4. Verify cluster connectivity
kubectl get nodes
kubectl get namespaces
```

#### **Step 2: Service Validation**
```bash
# 1. Check RabbitMQ status
kubectl get pods -n clubapp-staging -l app=rabbitmq
kubectl logs -f deployment/rabbitmq -n clubapp-staging

# 2. Test RabbitMQ connectivity
kubectl port-forward svc/rabbitmq 15672:15672 -n clubapp-staging &
curl -u rmq_admin:$(terraform output -raw rabbitmq_password) http://localhost:15672/api/overview

# 3. Verify MongoDB connectivity
kubectl run mongodb-test --rm -it --image=mongo:latest --restart=Never -- mongosh "$(terraform output -raw mongodb_uri)"
```

#### **Step 3: Application Deployment**
```bash
# 1. Deploy application
kubectl apply -f k8s/application/ -n clubapp-staging

# 2. Monitor deployment
kubectl rollout status deployment/clubapp -n clubapp-staging

# 3. Verify health
kubectl get pods -n clubapp-staging
kubectl port-forward svc/clubapp 3000:3000 -n clubapp-staging
```

### Production Deployment Process

#### **Step 1: Blue-Green Preparation**
```bash
# 1. Create production namespace
kubectl create namespace clubapp-production

# 2. Deploy to staging first
terraform apply -var environment=staging

# 3. Run full test suite
npm test
npm run test:integration
npm run test:e2e
```

#### **Step 2: Production Rollout**
```bash
# 1. Apply production infrastructure
terraform apply -var environment=production -var-file=production.tfvars

# 2. Database migration (if needed)
kubectl run migration-job --image=your-app:latest --rm -it --restart=Never -- npm run migrate

# 3. Deploy application
kubectl apply -f k8s/production/ -n clubapp-production

# 4. Health checks
kubectl wait --for=condition=available --timeout=300s deployment/clubapp -n clubapp-production
```

#### **Step 3: Traffic Switching**
```bash
# 1. Update DNS/Load balancer
# 2. Monitor metrics and logs
# 3. Verify user traffic
# 4. Rollback plan ready
```

### Post-Deployment Validation

#### **Health Checks**
```bash
# Application health
curl -f http://your-app/health

# Database connectivity
kubectl exec -it deployment/clubapp -n clubapp-staging -- npm run db:check

# Message queue health
kubectl exec -it deployment/rabbitmq -n clubapp-staging -- rabbitmq-diagnostics status
```

#### **Monitoring Setup**
```bash
# Enable monitoring
kubectl apply -f monitoring/

# Check metrics
kubectl port-forward svc/grafana 3000:3000 -n monitoring

# View logs
kubectl logs -f deployment/clubapp -n clubapp-staging
```

### Rollback Procedures

#### **Application Rollback**
```bash
# Quick rollback
kubectl rollout undo deployment/clubapp -n clubapp-staging

# Rollback to specific revision
kubectl rollout history deployment/clubapp -n clubapp-staging
kubectl rollout undo deployment/clubapp --to-revision=2 -n clubapp-staging
```

#### **Infrastructure Rollback**
```bash
# Terraform rollback
git checkout previous-working-commit
terraform plan -var-file=terraform.tfvars
terraform apply -var-file=terraform.tfvars

# Or use state backup
cp terraform.tfstate.backup terraform.tfstate
terraform refresh
```

---

## 5. Adding New Services

### Redis Cache Service

#### **Step 1: Add Variables**
```hcl
# variables.tf
variable "redis_enabled" {
  description = "Enable Redis deployment"
  type        = bool
  default     = false
}

variable "redis_memory_size" {
  description = "Redis memory size"
  type        = string
  default     = "1Gi"
}

variable "redis_storage_size" {
  description = "Redis storage size for persistence"
  type        = string
  default     = "5Gi"
}
```

#### **Step 2: Create Redis Configuration**
```hcl
# redis.tf
resource "kubernetes_config_map" "redis_config" {
  count = var.redis_enabled ? 1 : 0

  metadata {
    name      = "redis-config"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
  }

  data = {
    "redis.conf" = <<-EOT
      maxmemory 512mb
      maxmemory-policy allkeys-lru
      timeout 300
      tcp-keepalive 60
      save 900 1
      save 300 10
      save 60 10000
    EOT
  }
}

resource "kubernetes_deployment" "redis" {
  count = var.redis_enabled ? 1 : 0

  metadata {
    name      = "redis"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
  }

  spec {
    replicas = 1
    
    selector {
      match_labels = {
        app = "redis"
      }
    }

    template {
      metadata {
        labels = {
          app = "redis"
        }
      }

      spec {
        container {
          name  = "redis"
          image = "redis:7-alpine"
          
          command = ["redis-server", "/etc/redis/redis.conf"]
          
          port {
            container_port = 6379
          }

          volume_mount {
            name       = "config"
            mount_path = "/etc/redis"
          }

          volume_mount {
            name       = "data"
            mount_path = "/data"
          }
        }

        volume {
          name = "config"
          config_map {
            name = kubernetes_config_map.redis_config[0].metadata[0].name
          }
        }

        volume {
          name = "data"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim.redis_data[0].metadata[0].name
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "redis" {
  count = var.redis_enabled ? 1 : 0

  metadata {
    name      = "redis"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
  }

  spec {
    selector = {
      app = "redis"
    }

    port {
      port        = 6379
      target_port = 6379
    }
  }
}
```

#### **Step 3: Update Application Configuration**
```hcl
# kubernetes.tf - Add to app_env secret
data = merge(
  {
    NODE_ENV          = var.environment
    PORT              = tostring(var.app_port)
    MONGODB_URI       = local.mongodb_uri
    # ... existing vars
  },
  var.redis_enabled ? {
    REDIS_URL = "redis://redis.${var.k8s_namespace}.svc.cluster.local:6379"
  } : {},
  # ... rabbitmq vars
)
```

### WebSocket Server Service

#### **Step 1: Add WebSocket Deployment**
```hcl
# websocket.tf
resource "kubernetes_deployment" "websocket" {
  count = var.websocket_enabled ? 1 : 0

  metadata {
    name      = "websocket-server"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
  }

  spec {
    replicas = 2  # Multiple replicas for HA

    selector {
      match_labels = {
        app = "websocket-server"
      }
    }

    template {
      metadata {
        labels = {
          app = "websocket-server"
        }
      }

      spec {
        container {
          name  = "websocket-server"
          image = "your-websocket-server:latest"
          
          env_from {
            secret_ref {
              name = kubernetes_secret.app_env.metadata[0].name
            }
          }

          port {
            container_port = 8080
            name          = "websocket"
          }

          resources {
            requests = {
              cpu    = "100m"
              memory = "128Mi"
            }
            limits = {
              cpu    = "500m"
              memory = "512Mi"
            }
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "websocket" {
  count = var.websocket_enabled ? 1 : 0

  metadata {
    name      = "websocket-server"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
  }

  spec {
    selector = {
      app = "websocket-server"
    }

    port {
      port        = 8080
      target_port = 8080
      name        = "websocket"
    }

    session_affinity = "ClientIP"  # Important for WebSocket connections
  }
}
```

#### **Step 2: Add Load Balancer with Session Affinity**
```hcl
resource "kubernetes_ingress_v1" "websocket_ingress" {
  count = var.websocket_enabled ? 1 : 0

  metadata {
    name      = "websocket-ingress"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
    annotations = {
      "nginx.ingress.kubernetes.io/proxy-read-timeout"  = "3600"
      "nginx.ingress.kubernetes.io/proxy-send-timeout"  = "3600"
      "nginx.ingress.kubernetes.io/websocket-services" = "websocket-server"
    }
  }

  spec {
    rule {
      host = "ws.yourapp.com"
      http {
        path {
          path = "/"
          path_type = "Prefix"
          backend {
            service {
              name = kubernetes_service.websocket[0].metadata[0].name
              port {
                number = 8080
              }
            }
          }
        }
      }
    }
  }
}
```

### Monitoring Stack (Prometheus + Grafana)

#### **Step 1: Create Monitoring Namespace**
```hcl
# monitoring.tf
resource "kubernetes_namespace" "monitoring" {
  count = var.monitoring_enabled ? 1 : 0

  metadata {
    name = "monitoring"
    labels = {
      name = "monitoring"
    }
  }
}
```

#### **Step 2: Deploy Prometheus**
```hcl
resource "kubernetes_deployment" "prometheus" {
  count = var.monitoring_enabled ? 1 : 0

  metadata {
    name      = "prometheus"
    namespace = kubernetes_namespace.monitoring[0].metadata[0].name
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "prometheus"
      }
    }

    template {
      metadata {
        labels = {
          app = "prometheus"
        }
      }

      spec {
        container {
          name  = "prometheus"
          image = "prom/prometheus:latest"
          
          port {
            container_port = 9090
          }

          volume_mount {
            name       = "config"
            mount_path = "/etc/prometheus"
          }
        }

        volume {
          name = "config"
          config_map {
            name = kubernetes_config_map.prometheus_config[0].metadata[0].name
          }
        }
      }
    }
  }
}
```

### Considerations for New Services

#### **Resource Planning**
- **CPU/Memory**: Calculate based on expected load
- **Storage**: Determine persistence requirements
- **Network**: Plan for service communication
- **Scaling**: Consider horizontal vs vertical scaling

#### **Security Considerations**
- **Network Policies**: Restrict inter-service communication
- **RBAC**: Create service-specific roles
- **Secrets Management**: Use Kubernetes secrets or external secret managers
- **Image Security**: Scan images for vulnerabilities

#### **Monitoring and Logging**
- **Health Checks**: Implement liveness and readiness probes
- **Metrics**: Expose Prometheus metrics
- **Logging**: Structure logs for centralized collection
- **Alerting**: Set up alerts for critical metrics

#### **Testing Strategy**
- **Unit Tests**: Service-specific functionality
- **Integration Tests**: Service-to-service communication
- **Load Tests**: Performance under expected load
- **Chaos Testing**: Service resilience testing

---

## 6. Troubleshooting Guide

### Common Issues and Solutions

#### **Terraform Issues**

**Provider Authentication Errors**
```bash
# Error: could not configure MongoDB Atlas Provider
# Solution: Verify API keys and organization ID
export MONGODB_ATLAS_PUBLIC_KEY="your_public_key"
export MONGODB_ATLAS_PRIVATE_KEY="your_private_key"
terraform plan
```

**Resource Already Exists**
```bash
# Error: resource already exists
# Solution: Import existing resource
terraform import google_container_cluster.primary projects/PROJECT/locations/ZONE/clusters/CLUSTER
```

**State Lock Issues**
```bash
# Error: state locked
# Solution: Force unlock (use carefully)
terraform force-unlock LOCK_ID
```

#### **Kubernetes Issues**

**Pod Stuck in Pending**
```bash
# Check node resources
kubectl describe nodes
kubectl get events --sort-by='.lastTimestamp'

# Check resource requests vs available
kubectl describe pod <pod-name> -n clubapp-staging
```

**ImagePullBackOff**
```bash
# Check image name and availability
kubectl describe pod <pod-name> -n clubapp-staging

# Verify registry authentication
kubectl get secrets -n clubapp-staging
```

**CrashLoopBackOff**
```bash
# Check application logs
kubectl logs <pod-name> -n clubapp-staging --previous

# Debug with shell access
kubectl run debug --rm -it --image=busybox --restart=Never -- /bin/sh
```

#### **MongoDB Atlas Issues**

**Connection Timeouts**
```bash
# Check IP whitelist
atlas accessLists list --projectId <project-id>

# Verify network connectivity
kubectl run nettest --rm -it --image=nicolaka/netshoot -- nslookup cluster.mongodb.net
```

**Authentication Failed**
```bash
# Verify user credentials
atlas dbusers list --projectId <project-id>

# Test connection
mongosh "mongodb+srv://username:password@cluster.mongodb.net/test"
```

#### **RabbitMQ Issues**

**Permission Denied**
```bash
# Check volume permissions
kubectl exec -it deployment/rabbitmq -n clubapp-staging -- ls -la /var/lib/rabbitmq

# Fix with init container or fsGroup
```

**Management UI Not Accessible**
```bash
# Check service and port-forward
kubectl get svc rabbitmq -n clubapp-staging
kubectl port-forward svc/rabbitmq 15672:15672 -n clubapp-staging

# Verify management plugin is enabled
kubectl exec -it deployment/rabbitmq -n clubapp-staging -- rabbitmq-plugins list
```

### Performance Optimization

#### **Node Optimization**
```bash
# Monitor node resources
kubectl top nodes
kubectl describe node <node-name>

# Add more nodes if needed
gcloud container clusters resize clubapp-staging-cluster --num-nodes 3 --zone us-central1-a
```

#### **Pod Resource Tuning**
```yaml
# Optimize resource requests/limits
resources:
  requests:
    cpu: "250m"      # 0.25 CPU core
    memory: "512Mi"  # 512 MiB RAM
  limits:
    cpu: "1000m"     # 1 CPU core
    memory: "1Gi"    # 1 GiB RAM
```

#### **Database Performance**
```javascript
// MongoDB connection optimization
const options = {
  maxPoolSize: 50,
  minPoolSize: 5,
  serverSelectionTimeoutMS: 5000,
  socketTimeoutMS: 45000,
  bufferMaxEntries: 0
};

// Create indexes for frequent queries
db.users.createIndex({ email: 1 }, { unique: true });
db.posts.createIndex({ userId: 1, createdAt: -1 });
```

### Monitoring and Alerting

#### **Key Metrics to Monitor**
- **Cluster**: Node CPU, Memory, Disk usage
- **Pods**: Restart count, Resource utilization
- **Database**: Connection count, Query performance
- **RabbitMQ**: Queue depth, Message rates
- **Application**: Response time, Error rates

#### **Alert Configuration**
```yaml
# Example Prometheus alert rules
groups:
- name: kubernetes-alerts
  rules:
  - alert: PodCrashLooping
    expr: increase(kube_pod_container_status_restarts_total[1h]) > 5
    for: 0m
    labels:
      severity: warning
    annotations:
      summary: Pod {{ $labels.pod }} is crash looping
      
  - alert: NodeHighMemoryUsage
    expr: (node_memory_MemTotal_bytes - node_memory_MemAvailable_bytes) / node_memory_MemTotal_bytes > 0.8
    for: 2m
    labels:
      severity: warning
    annotations:
      summary: Node {{ $labels.instance }} high memory usage
```

---

This documentation provides a comprehensive guide for managing your ClubApp infrastructure. Keep it updated as your infrastructure evolves and new services are added.

For questions or improvements to this documentation, please refer to the team's knowledge base or create an infrastructure support ticket.
