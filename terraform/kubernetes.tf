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

# Create secret with MongoDB connection details
resource "kubernetes_secret" "app_env" {
  metadata {
    name      = "app-env"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
  }

  data = {
    NODE_ENV          = var.environment
    PORT              = tostring(var.app_port)
    MONGODB_URI       = local.mongodb_uri
    MONGODB_DB_NAME   = var.db_name
    MONGODB_USERNAME  = var.db_username
    MONGODB_PASSWORD  = random_password.mongodb_password.result
  }

  type = "Opaque"
}

# Local values for MongoDB URI construction
locals {
  mongodb_uri = replace(
    replace(
      data.mongodbatlas_cluster.cluster.connection_strings[0].standard_srv,
      "<password>",
      urlencode(random_password.mongodb_password.result)
    ),
    "mongodb.net/",
    "mongodb.net/${var.db_name}?"
  )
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
      "iam.gke.io/gcp-service-account" = google_service_account.app_sa.email
    }
  }
}

# GCP service account for Workload Identity
resource "google_service_account" "app_sa" {
  account_id   = "clubapp-${var.environment}-sa"
  display_name = "ClubApp ${title(var.environment)} Service Account"
  description  = "Service account for ClubApp ${var.environment} workloads"
}

# Bind Kubernetes service account to GCP service account
resource "google_service_account_iam_member" "workload_identity_binding" {
  service_account_id = google_service_account.app_sa.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.gcp_project_id}.svc.id.goog[${var.k8s_namespace}/clubapp-sa]"
}

# Grant necessary permissions to the service account
resource "google_project_iam_member" "app_sa_logging" {
  project = var.gcp_project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.app_sa.email}"
}

resource "google_project_iam_member" "app_sa_monitoring" {
  project = var.gcp_project_id
  role    = "roles/monitoring.metricWriter"
  member  = "serviceAccount:${google_service_account.app_sa.email}"
}
