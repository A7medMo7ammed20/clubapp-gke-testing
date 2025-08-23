# ClubApp Staging Infrastructure - MongoDB Atlas Resources

# Reference existing MongoDB Atlas project by ID (to bypass name lookup)
data "mongodbatlas_project" "project" {
  project_id = var.atlas_project_id  # You'll need to add this variable
}

# Generate random password for MongoDB user
resource "random_password" "mongodb_password" {
  length  = 24
  special = false
}

# Create MongoDB Atlas cluster
resource "mongodbatlas_cluster" "cluster" {
  project_id   = data.mongodbatlas_project.project.id
  name         = var.atlas_cluster_name
  cluster_type = "REPLICASET"

  # Provider settings
  provider_name               = "GCP"
  provider_region_name        = var.atlas_region
  provider_instance_size_name = "M10"

  # Storage settings
  disk_size_gb           = 20

  # Backup settings - use cloud_backup for new clusters
  cloud_backup                  = true
  pit_enabled                   = true
  auto_scaling_disk_gb_enabled  = true
  auto_scaling_compute_enabled  = false

  # MongoDB version
  mongo_db_major_version = "8.0"

  # Replication specs
  replication_specs {
    num_shards = 1
    regions_config {
      region_name     = var.atlas_region
      electable_nodes = 3
      priority        = 7
      read_only_nodes = 0
    }
  }

  # Advanced configuration
  advanced_configuration {
    javascript_enabled                   = true
    minimum_enabled_tls_protocol        = "TLS1_2"
    no_table_scan                       = false
    oplog_size_mb                       = 2048
    sample_size_bi_connector            = 5000
    sample_refresh_interval_bi_connector = 300
  }

  # Lifecycle management
  lifecycle {
    ignore_changes = [
      disk_size_gb,
      provider_instance_size_name
    ]
  }
}

# Create database user with specific database access
resource "mongodbatlas_database_user" "user" {
  username           = var.db_username
  password           = random_password.mongodb_password.result
  project_id         = data.mongodbatlas_project.project.id
  auth_database_name = "admin"

  # Grant access to the specific database
  roles {
    role_name     = "readWrite"
    database_name = var.db_name
  }
  
  # Also grant admin access for management operations
  roles {
    role_name     = "dbAdmin"
    database_name = var.db_name
  }

  labels {
    key   = "environment"
    value = var.environment
  }

  scopes {
    name = mongodbatlas_cluster.cluster.name
    type = "CLUSTER"
  }
}

# Get cluster connection strings
data "mongodbatlas_cluster" "cluster" {
  project_id = data.mongodbatlas_project.project.id
  name       = mongodbatlas_cluster.cluster.name
  depends_on = [mongodbatlas_cluster.cluster]
}

# Create IP access list entries for GKE cluster
resource "mongodbatlas_project_ip_access_list" "nat_ip" {
  project_id = data.mongodbatlas_project.project.id
  ip_address = google_compute_address.nat_ip.address
  comment    = "GKE NAT IP (staging)"
}

# Access list for GKE cluster CIDR (will be populated after cluster creation)
resource "mongodbatlas_project_ip_access_list" "cluster_cidr" {
  project_id = data.mongodbatlas_project.project.id
  cidr_block = google_container_cluster.primary.cluster_ipv4_cidr
  comment    = "GKE Cluster CIDR (staging)"
}

# Access list for GKE services CIDR
resource "mongodbatlas_project_ip_access_list" "services_cidr" {
  project_id = data.mongodbatlas_project.project.id
  cidr_block = google_container_cluster.primary.services_ipv4_cidr
  comment    = "GKE Services CIDR (staging)"
}
