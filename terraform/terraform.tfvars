# ClubApp Staging Infrastructure - Terraform Variables Example
# Copy this file to terraform.tfvars and fill in your values

# GCP Configuration
gcp_project_id = "clubapp-staging-portal"
gcp_region     = "us-central1"
gcp_zone       = "us-central1-a"

# GKE Configuration
cluster_name  = "clubapp-staging-cluster"
vpc_name      = "default"
min_nodes     = 1
max_nodes     = 2
machine_type  = "e2-standard-2"
disk_size_gb  = 20

# Networking Configuration
router_name  = "clubapp-router"
nat_name     = "clubapp-nat"
nat_ip_name  = "clubapp-nat-ip"

# Kubernetes Configuration
k8s_namespace = "clubapp-staging"

# MongoDB Atlas Configuration
atlas_project_name  = "clubapp-staging"
atlas_cluster_name  = "clubapp-atlas-staging"
atlas_region        = "CENTRAL_US"
atlas_public_key    = "oppxdgia"
atlas_private_key   = "9e461566-451c-46d4-8a1b-713f2bf30d23"
atlas_org_id        = "68a5bcde2589b529df2afdfd"

# Database Configuration
db_name     = "clubapp_staging"
db_username = "ahmed-hatem"

# Environment Configuration
environment = "staging"
app_port    = 3000