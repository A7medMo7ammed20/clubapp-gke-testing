terraform {
  required_version = ">= 1.0" # ok (>= 1.5 recommended)

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 4.84"   # works, but very old; upgrade to "~> 6.0" if you can
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.23"
    }
    mongodbatlas = {
      source  = "mongodb/mongodbatlas"
      version = "~> 1.12"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.4"
    }
  }
}

provider "google" {
  project     = var.gcp_project_id
  region      = var.gcp_region
  credentials = file("terraform-sa-key.json")
}

# ⚠️ Provider configs should avoid resource-derived values during planning.
# If you keep this in the same apply, use [] index syntax for safer resource references.
provider "kubernetes" {
  host                   = "https://${google_container_cluster.primary.endpoint}"
  token                  = data.google_client_config.default.access_token
  cluster_ca_certificate = base64decode(
    google_container_cluster.primary.master_auth[0].cluster_ca_certificate
  )
}

provider "mongodbatlas" {
  public_key  = var.atlas_public_key
  private_key = var.atlas_private_key
}

data "google_client_config" "default" {}
