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
  value       = data.mongodbatlas_project.project.id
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

output "mongodb_database_name" {
  description = "MongoDB database name"
  value       = var.db_name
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
${var.rabbitmq_enabled ? "RABBITMQ_URI=${local.rabbitmq_uri}" : ""}
${var.rabbitmq_enabled ? "RABBITMQ_HOST=${local.rabbitmq_host}" : ""}
${var.rabbitmq_enabled ? "RABBITMQ_PORT=5672" : ""}
${var.rabbitmq_enabled ? "RABBITMQ_MANAGEMENT_PORT=15672" : ""}
${var.rabbitmq_enabled ? "RABBITMQ_USERNAME=${var.rabbitmq_username}" : ""}
${var.rabbitmq_enabled ? "RABBITMQ_PASSWORD=${random_password.rabbitmq_password[0].result}" : ""}
${var.rabbitmq_enabled ? "RABBITMQ_QUEUE_NAME=${var.rabbitmq_queue_name}" : ""}
${var.rabbitmq_enabled ? "RABBITMQ_EXCHANGE_NAME=${var.rabbitmq_exchange_name}" : ""}
EOT
  sensitive = true
}

# RabbitMQ Information
output "rabbitmq_enabled" {
  description = "Whether RabbitMQ is enabled"
  value       = var.rabbitmq_enabled
}

output "rabbitmq_service_name" {
  description = "RabbitMQ service name"
  value       = var.rabbitmq_enabled ? "rabbitmq" : null
}

output "rabbitmq_service_type" {
  description = "RabbitMQ service type"
  value       = var.rabbitmq_enabled ? var.rabbitmq_service_type : null
}

output "rabbitmq_host" {
  description = "RabbitMQ internal hostname"
  value       = local.rabbitmq_host
  sensitive   = false
}

output "rabbitmq_uri" {
  description = "RabbitMQ connection URI with credentials"
  value       = local.rabbitmq_uri
  sensitive   = true
}

output "rabbitmq_username" {
  description = "RabbitMQ admin username"
  value       = var.rabbitmq_enabled ? var.rabbitmq_username : null
}

output "rabbitmq_password" {
  description = "RabbitMQ admin password"
  value       = var.rabbitmq_enabled ? random_password.rabbitmq_password[0].result : null
  sensitive   = true
}

output "rabbitmq_management_url" {
  description = "RabbitMQ management UI URL (internal)"
  value       = local.rabbitmq_management_url
  sensitive   = false
}

output "rabbitmq_prometheus_url" {
  description = "RabbitMQ Prometheus metrics URL (internal)"
  value       = local.rabbitmq_prometheus_url
  sensitive   = false
}

output "rabbitmq_queue_name" {
  description = "Default RabbitMQ queue name"
  value       = var.rabbitmq_enabled ? var.rabbitmq_queue_name : null
}

output "rabbitmq_exchange_name" {
  description = "Default RabbitMQ exchange name"
  value       = var.rabbitmq_enabled ? var.rabbitmq_exchange_name : null
}

# RabbitMQ Port Forward Commands
output "rabbitmq_port_forward_management" {
  description = "kubectl command to access RabbitMQ management UI"
  value       = var.rabbitmq_enabled ? "kubectl -n ${var.k8s_namespace} port-forward svc/rabbitmq 15672:15672" : null
}

output "rabbitmq_port_forward_amqp" {
  description = "kubectl command to access RabbitMQ AMQP port"
  value       = var.rabbitmq_enabled ? "kubectl -n ${var.k8s_namespace} port-forward svc/rabbitmq 5672:5672" : null
}
