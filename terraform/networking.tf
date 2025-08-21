# ClubApp Staging Infrastructure - Networking Resources

# Reserve a static external IP for NAT
resource "google_compute_address" "nat_ip" {
  name   = var.nat_ip_name
  region = var.gcp_region
}

# Create Cloud Router
resource "google_compute_router" "router" {
  name    = var.router_name
  region  = var.gcp_region
  network = data.google_compute_network.default.id

  bgp {
    asn = 64514
  }
}

# Create Cloud NAT
resource "google_compute_router_nat" "nat" {
  name                               = var.nat_name
  router                             = google_compute_router.router.name
  region                             = var.gcp_region
  nat_ip_allocate_option             = "MANUAL_ONLY"
  nat_ips                           = [google_compute_address.nat_ip.self_link]
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

# Firewall rules for GKE
resource "google_compute_firewall" "gke_webhooks" {
  name    = "${var.cluster_name}-webhooks"
  network = data.google_compute_network.default.name

  allow {
    protocol = "tcp"
    ports    = ["8443", "9443", "15017"]
  }

  source_ranges = ["10.0.0.0/8"]
  target_tags   = ["gke-node"]
}

resource "google_compute_firewall" "gke_health_checks" {
  name    = "${var.cluster_name}-health-checks"
  network = data.google_compute_network.default.name

  allow {
    protocol = "tcp"
    ports    = ["80", "443", "8080", "8443"]
  }

  source_ranges = ["130.211.0.0/22", "35.191.0.0/16"]
  target_tags   = ["gke-node"]
}
