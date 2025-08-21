# ClubApp Staging Infrastructure - Outputs

# GKE Cluster Information
output "cluster_name" {
  description = "GKE cluster name"
  value       = google_container_cluster.primary.name
}

output "cluster_endpoint" {
  description = "GKE cluster endpoint"
  value       = google_container_cluster.primary.endpoint
  sensitive   = true
}

output "cluster_location" {
  description = "GKE cluster location"
  value       = google_container_cluster.primary.location
}

output "cluster_ca_certificate" {
  description = "GKE cluster CA certificate"
  value       = google_container_cluster.primary.master_auth[0].cluster_ca_certificate
  sensitive   = true
}

output "cluster_ipv4_cidr" {
  description = "GKE cluster IPv4 CIDR"
  value       = google_container_cluster.primary.cluster_ipv4_cidr
}

output "services_ipv4_cidr" {
  description = "GKE services IPv4 CIDR"
  value       = google_container_cluster.primary.services_ipv4_cidr
}

# Networking Information
output "nat_ip_address" {
  description = "NAT gateway external IP address"
  value       = google_compute_address.nat_ip.address
}

output "router_name" {
  description = "Cloud Router name"
  value       = google_compute_router.router.name
}

output "nat_name" {
  description = "Cloud NAT name"
  value       = google_compute_router_nat.nat.name
}

# MongoDB Atlas Information
output "atlas_project_id" {
  description = "MongoDB Atlas project ID"
  value       = mongodbatlas_project.project.id
}

output "atlas_cluster_name" {
  description = "MongoDB Atlas cluster name"
  value       = mongodbatlas_cluster.cluster.name
}

output "atlas_connection_string" {
  description = "MongoDB Atlas connection string"
  value       = data.mongodbatlas_cluster.cluster.connection_strings[0].standard_srv
  sensitive   = true
}

output "mongodb_uri" {
  description = "Complete MongoDB URI with credentials"
  value       = local.mongodb_uri
  sensitive   = true
}

output "mongodb_username" {
  description = "MongoDB database username"
  value       = var.db_username
}

output "mongodb_password" {
  description = "MongoDB database password"
  value       = random_password.mongodb_password.result
  sensitive   = true
}

# Kubernetes Information
output "kubernetes_namespace" {
  description = "Kubernetes namespace"
  value       = kubernetes_namespace.app_namespace.metadata[0].name
}

output "kubernetes_secret_name" {
  description = "Kubernetes secret name containing app environment variables"
  value       = kubernetes_secret.app_env.metadata[0].name
}

# kubectl command to connect to cluster
output "kubectl_connection_command" {
  description = "Command to configure kubectl for this cluster"
  value       = "gcloud container clusters get-credentials ${google_container_cluster.primary.name} --zone ${google_container_cluster.primary.location} --project ${var.gcp_project_id}"
}

# Environment file content
output "app_env_content" {
  description = "Content for .app.env.staging file"
  value = <<-EOT
NODE_ENV=${var.environment}
PORT=${var.app_port}
MONGODB_URI=${local.mongodb_uri}
MONGODB_DB_NAME=${var.db_name}
MONGODB_USERNAME=${var.db_username}
MONGODB_PASSWORD=${random_password.mongodb_password.result}
EOT
  sensitive = true
}
