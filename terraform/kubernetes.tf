# ClubApp Staging Infrastructure - Kubernetes Resources

# Create namespace
resource "kubernetes_namespace" "app_namespace" {
  metadata {
    name = var.k8s_namespace
    labels = {
      "pod-security.kubernetes.io/enforce" = "baseline"
      "pod-security.kubernetes.io/audit"   = "restricted"
      environment                          = var.environment
      app                                  = "clubapp"
    }
  }

  depends_on = [google_container_node_pool.primary_nodes]
}

# Create secret with MongoDB and RabbitMQ connection details
resource "kubernetes_secret" "app_env" {
  metadata {
    name      = "app-env"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
  }

  data = merge(
    {
      NODE_ENV          = var.environment
      PORT              = tostring(var.app_port)
      MONGODB_URI       = local.mongodb_uri
      MONGODB_DB_NAME   = var.db_name
      MONGODB_USERNAME  = var.db_username
      MONGODB_PASSWORD  = random_password.mongodb_password.result
    },
    var.rabbitmq_enabled ? {
      RABBITMQ_URI              = local.rabbitmq_uri
      RABBITMQ_HOST             = local.rabbitmq_host
      RABBITMQ_PORT             = "5672"
      RABBITMQ_MANAGEMENT_PORT  = "15672"
      RABBITMQ_USERNAME         = var.rabbitmq_username
      RABBITMQ_PASSWORD         = random_password.rabbitmq_password[0].result
      RABBITMQ_QUEUE_NAME       = var.rabbitmq_queue_name
      RABBITMQ_EXCHANGE_NAME    = var.rabbitmq_exchange_name
      RABBITMQ_VHOST           = "/"
    } : {}
  )

  type = "Opaque"

  depends_on = [
    random_password.mongodb_password
  ]
}

# Local values for MongoDB URI construction
locals {
  # Construct MongoDB URI with proper database name and connection parameters
  mongodb_uri = replace(
    replace(
      data.mongodbatlas_cluster.cluster.connection_strings[0].standard_srv,
      "<password>",
      urlencode(random_password.mongodb_password.result)
    ),
    "mongodb.net",
    "mongodb.net/${var.db_name}"
  )
  
  # Alternative construction for better control (commented for reference)
  # mongodb_uri = "mongodb+srv://${urlencode(var.db_username)}:${urlencode(random_password.mongodb_password.result)}@${replace(data.mongodbatlas_cluster.cluster.connection_strings[0].standard_srv, "mongodb+srv://", "")}${var.db_name}?retryWrites=true&w=majority"
}

# Create a config map for non-sensitive configuration
resource "kubernetes_config_map" "app_config" {
  metadata {
    name      = "app-config"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
    labels = {
      app         = "clubapp"
      environment = var.environment
    }
  }

  data = {
    APP_NAME    = "clubapp"
    ENVIRONMENT = var.environment
    LOG_LEVEL   = "info"
  }
}

# Service account for the application
resource "kubernetes_service_account" "app_service_account" {
  metadata {
    name      = "clubapp-sa"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
    labels = {
      app         = "clubapp"
      environment = var.environment
    }
    annotations = {
      "iam.gke.io/gcp-service-account" = local.app_sa_email
    }
  }
}

# Use hardcoded service account details (created manually)
# This is more secure as Terraform doesn't need read access to service accounts
locals {
  app_sa_email = "clubapp-staging-sa@clubapp-staging-portal.iam.gserviceaccount.com"
  app_sa_name  = "projects/clubapp-staging-portal/serviceAccounts/clubapp-staging-sa@clubapp-staging-portal.iam.gserviceaccount.com"
}

# Bind Kubernetes service account to GCP service account
resource "google_service_account_iam_member" "workload_identity_binding" {
  service_account_id = local.app_sa_name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.gcp_project_id}.svc.id.goog[${var.k8s_namespace}/clubapp-sa]"
}

# Note: Service account and IAM permissions were granted manually
# No need to manage them with Terraform to maintain strict control
