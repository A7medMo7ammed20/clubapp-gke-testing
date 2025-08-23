
# GCP Configuration
gcp_project_id = "clubapp-staging-portal"
gcp_region     = "us-central1"
gcp_zone       = "us-central1-a"

# GKE Configuration
cluster_name = "clubapp-staging-cluster"
vpc_name     = "default"
min_nodes    = 1
max_nodes    = 2
machine_type = "e2-medium" # Upgraded for better performance with RabbitMQ
disk_size_gb = 30          # Increased disk size

# Networking Configuration
router_name = "clubapp-router"
nat_name    = "clubapp-nat"
nat_ip_name = "clubapp-nat-ip"

# Kubernetes Configuration
k8s_namespace = "clubapp-staging"

# MongoDB Atlas Configuration
atlas_project_name = "clubapp-staging"
atlas_project_id   = "68a5d50ac03bce0f233880ef" # Get this from MongoDB Atlas UI
atlas_cluster_name = "clubapp-atlas-staging"
atlas_region       = "CENTRAL_US"
atlas_public_key   = "oppxdgia"
atlas_private_key  = "9e461566-451c-46d4-8a1b-713f2bf30d23"
atlas_org_id       = "68a5bcde2589b529df2afdfd"

# Database Configuration
db_name     = "clubapp_staging"
db_username = "ahmed-hatem"

# Environment Configuration
environment = "staging"
app_port    = 3000



# ===========================================
# RabbitMQ Configuration
# ===========================================

# Enable/Disable RabbitMQ deployment
rabbitmq_enabled = true

# Service Configuration
rabbitmq_service_type = "LoadBalancer" # Use "ClusterIP" for internal access (production)  "LoadBalancer" for external access (testing only)
# Storage Configuration
rabbitmq_storage_size  = "10Gi"
rabbitmq_storage_class = "standard-rwo" # Use "premium-rwo" for SSD performance

# Container Configuration
rabbitmq_image_tag = "3.13.7-management" # Pinned version for stability

# Authentication
rabbitmq_username = "rmq_admin"

# Resource Limits
rabbitmq_cpu_request    = "100m" # this is value for 
rabbitmq_cpu_limit      = "1000m"
rabbitmq_memory_request = "512Mi"
rabbitmq_memory_limit   = "1Gi"

# Security Configuration
rabbitmq_network_policy_enabled = false # Set to true for production, false for LoadBalancer testing

# Application Configuration
rabbitmq_queue_name    = "clubapp_queue"
rabbitmq_exchange_name = "clubapp_exchange"

# ===========================================
# Usage Examples:
# ===========================================

# For development with external access (LoadBalancer):
# rabbitmq_service_type = "LoadBalancer"
# rabbitmq_network_policy_enabled = false

# For production with internal access only:
# rabbitmq_service_type = "ClusterIP"
# rabbitmq_network_policy_enabled = true

# For high-performance setup:
# machine_type = "e2-standard-4"
# rabbitmq_storage_class = "premium-rwo"
# rabbitmq_memory_request = "1Gi"
# rabbitmq_memory_limit = "2Gi"

# To disable RabbitMQ entirely:
# rabbitmq_enabled = false
