# ClubApp Staging Infrastructure - MongoDB Atlas Resources

# Create MongoDB Atlas project
resource "mongodbatlas_project" "project" {
  name   = var.atlas_project_name
  org_id = var.atlas_org_id

  is_collect_database_specifics_statistics_enabled = true
  is_data_explorer_enabled                         = true
  is_extended_storage_sizes_enabled                = true
  is_performance_advisor_enabled                   = true
  is_realtime_performance_panel_enabled            = true
  is_schema_advisor_enabled                        = true
}

# Generate random password for MongoDB user
resource "random_password" "mongodb_password" {
  length  = 24
  special = false
}

# Create MongoDB Atlas cluster
resource "mongodbatlas_cluster" "cluster" {
  project_id   = mongodbatlas_project.project.id
  name         = var.atlas_cluster_name
  cluster_type = "REPLICASET"

  # Provider settings
  provider_name               = "GCP"
  provider_region_name        = var.atlas_region
  provider_instance_size_name = "M10"

  # Storage settings
  provider_disk_type_name = "P6"
  disk_size_gb           = 20

  # Backup settings
  backup_enabled                 = true
  pit_enabled                   = true
  # cloud_backup conflicts with backup_enabled, using backup_enabled instead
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

# Create database user
resource "mongodbatlas_database_user" "user" {
  username           = var.db_username
  password           = random_password.mongodb_password.result
  project_id         = mongodbatlas_project.project.id
  auth_database_name = "admin"

  roles {
    role_name     = "readWriteAnyDatabase"
    database_name = "admin"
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
  project_id = mongodbatlas_project.project.id
  name       = mongodbatlas_cluster.cluster.name
  depends_on = [mongodbatlas_cluster.cluster]
}

# Create IP access list entries for GKE cluster
resource "mongodbatlas_project_ip_access_list" "nat_ip" {
  project_id = mongodbatlas_project.project.id
  ip_address = google_compute_address.nat_ip.address
  comment    = "GKE NAT IP (staging)"
}

# Access list for GKE cluster CIDR (will be populated after cluster creation)
resource "mongodbatlas_project_ip_access_list" "cluster_cidr" {
  project_id = mongodbatlas_project.project.id
  cidr_block = google_container_cluster.primary.cluster_ipv4_cidr
  comment    = "GKE Cluster CIDR (staging)"
}

# Access list for GKE services CIDR
resource "mongodbatlas_project_ip_access_list" "services_cidr" {
  project_id = mongodbatlas_project.project.id
  cidr_block = google_container_cluster.primary.services_ipv4_cidr
  comment    = "GKE Services CIDR (staging)"
}
