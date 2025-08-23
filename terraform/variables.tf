# ClubApp Staging Infrastructure - Variables

# GCP Configuration
variable "gcp_project_id" {
  description = "GCP Project ID"
  type        = string
  default     = "clubapp-staging-portal"
}

variable "gcp_region" {
  description = "GCP Region"
  type        = string
  default     = "us-central1"
}

variable "gcp_zone" {
  description = "GCP Zone"
  type        = string
  default     = "us-central1-a"
}

# GKE Configuration
variable "cluster_name" {
  description = "GKE Cluster Name"
  type        = string
  default     = "clubapp-staging-cluster"
}

variable "vpc_name" {
  description = "VPC Network Name"
  type        = string
  default     = "default"
}

variable "min_nodes" {
  description = "Minimum number of nodes in the cluster"
  type        = number
  default     = 1
}

variable "max_nodes" {
  description = "Maximum number of nodes in the cluster"
  type        = number
  default     = 2
}

variable "machine_type" {
  description = "Machine type for GKE nodes"
  type        = string
  default     = "e2-micro"
}

variable "disk_size_gb" {
  description = "Disk size for GKE nodes in GB"
  type        = number
  default     = 20
}

# Networking Configuration
variable "router_name" {
  description = "Cloud Router Name"
  type        = string
  default     = "clubapp-router"
}

variable "nat_name" {
  description = "Cloud NAT Name"
  type        = string
  default     = "clubapp-nat"
}

variable "nat_ip_name" {
  description = "NAT Static IP Name"
  type        = string
  default     = "clubapp-nat-ip"
}

# Kubernetes Configuration
variable "k8s_namespace" {
  description = "Kubernetes Namespace"
  type        = string
  default     = "clubapp-staging"
}

# MongoDB Atlas Configuration
variable "atlas_project_name" {
  description = "MongoDB Atlas Project Name"
  type        = string
  default     = "clubapp-staging"
}

variable "atlas_cluster_name" {
  description = "MongoDB Atlas Cluster Name"
  type        = string
  default     = "clubapp-atlas-staging"
}

variable "atlas_region" {
  description = "MongoDB Atlas Region"
  type        = string
  default     = "CENTRAL_US"
}

variable "atlas_public_key" {
  description = "MongoDB Atlas Public Key"
  type        = string
  sensitive   = true
}

variable "atlas_private_key" {
  description = "MongoDB Atlas Private Key"
  type        = string
  sensitive   = true
}

variable "atlas_org_id" {
  description = "MongoDB Atlas Organization ID"
  type        = string
}

variable "atlas_project_id" {
  description = "MongoDB Atlas Project ID (if using existing project)"
  type        = string
  default     = null
}

variable "db_name" {
  description = "Database Name"
  type        = string
  default     = "clubapp_staging"
}

variable "db_username" {
  description = "Database Username"
  type        = string
  default     = "clubapp-staging-user"
}

# Environment Configuration
variable "environment" {
  description = "Environment name"
  type        = string
  default     = "staging"
}

variable "app_port" {
  description = "Application Port"
  type        = number
  default     = 3000
}

# RabbitMQ Configuration
variable "rabbitmq_enabled" {
  description = "Enable RabbitMQ deployment"
  type        = bool
  default     = true
}

variable "rabbitmq_service_type" {
  description = "RabbitMQ service type (ClusterIP or LoadBalancer)"
  type        = string
  default     = "ClusterIP"
  validation {
    condition     = contains(["ClusterIP", "LoadBalancer"], var.rabbitmq_service_type)
    error_message = "RabbitMQ service type must be either 'ClusterIP' or 'LoadBalancer'."
  }
}

variable "rabbitmq_storage_size" {
  description = "RabbitMQ persistent storage size"
  type        = string
  default     = "10Gi"
}

variable "rabbitmq_storage_class" {
  description = "RabbitMQ storage class name"
  type        = string
  default     = "standard-rwo"
}

variable "rabbitmq_image_tag" {
  description = "RabbitMQ Docker image tag"
  type        = string
  default     = "3.13.7-management"
}

variable "rabbitmq_username" {
  description = "RabbitMQ admin username"
  type        = string
  default     = "rmq_admin"
}

variable "rabbitmq_cpu_request" {
  description = "RabbitMQ CPU request"
  type        = string
  default     = "100m"
}

variable "rabbitmq_cpu_limit" {
  description = "RabbitMQ CPU limit"
  type        = string
  default     = "1000m"
}

variable "rabbitmq_memory_request" {
  description = "RabbitMQ memory request"
  type        = string
  default     = "512Mi"
}

variable "rabbitmq_memory_limit" {
  description = "RabbitMQ memory limit"
  type        = string
  default     = "1Gi"
}

variable "rabbitmq_network_policy_enabled" {
  description = "Enable RabbitMQ NetworkPolicy rules (disable for LoadBalancer testing)"
  type        = bool
  default     = false
}

variable "rabbitmq_queue_name" {
  description = "Default RabbitMQ queue name"
  type        = string
  default     = "clubapp_queue"
}

variable "rabbitmq_exchange_name" {
  description = "Default RabbitMQ exchange name"
  type        = string
  default     = "clubapp_exchange"
}
