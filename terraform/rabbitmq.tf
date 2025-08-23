# ClubApp Staging Infrastructure - RabbitMQ Resources
# Based on k8s/rabbitmq/* YAML files with Terraform-native resource management

# Generate random passwords for RabbitMQ
resource "random_password" "rabbitmq_password" {
  count   = var.rabbitmq_enabled ? 1 : 0
  length  = 24
  special = false
}

resource "random_password" "rabbitmq_erlang_cookie" {
  count   = var.rabbitmq_enabled ? 1 : 0
  length  = 32
  special = false
}

# Generate a random salt for RabbitMQ password hashing
resource "random_bytes" "rabbitmq_salt" {
  count  = var.rabbitmq_enabled ? 1 : 0
  length = 4
}

# Generate password hash using SHA256 + salt (RabbitMQ format)
locals {
  rabbitmq_password_raw = var.rabbitmq_enabled ? random_password.rabbitmq_password[0].result : ""
  # RabbitMQ SHA256 hash format: base64(sha256(salt + password))
  rabbitmq_password_hash = var.rabbitmq_enabled ? base64encode(sha256("${random_bytes.rabbitmq_salt[0].base64}${local.rabbitmq_password_raw}")) : ""
}

# RabbitMQ Basic Configuration ConfigMap
resource "kubernetes_config_map" "rabbitmq_config" {
  count = var.rabbitmq_enabled ? 1 : 0

  metadata {
    name      = "rabbitmq-config"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
    labels = {
      app         = "rabbitmq"
      version     = "v1.0.0"
      environment = var.environment
    }
  }

  data = {
    # Core RabbitMQ Settings
    RABBITMQ_HOST             = "rabbitmq"
    RABBITMQ_PORT             = "5672"
    RABBITMQ_MANAGEMENT_PORT  = "15672"
    RABBITMQ_VHOST           = "/"
    
    # Application-specific settings
    RABBITMQ_QUEUE_NAME      = var.rabbitmq_queue_name
    RABBITMQ_EXCHANGE_NAME   = var.rabbitmq_exchange_name
    
    # Performance optimizations (using config file instead of deprecated env vars)
    RABBITMQ_SERVER_ADDITIONAL_ERL_ARGS = "+K true +A30 +P 1048576"
    
    # Security settings
    RABBITMQ_LOG_LEVEL = "info"
    RABBITMQ_MANAGEMENT_LOAD_DEFINITIONS = "/etc/rabbitmq/conf.d/definitions.json"
  }
}

# RabbitMQ Advanced Configuration ConfigMap
resource "kubernetes_config_map" "rabbitmq_advanced_config" {
  count = var.rabbitmq_enabled ? 1 : 0

  metadata {
    name      = "rabbitmq-advanced-config"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
    labels = {
      app          = "rabbitmq"
      config-tier  = "advanced"
      environment  = var.environment
    }
  }

  data = {
    "rabbitmq.conf" = join("\n", [
      "# Memory and disk management",
      "vm_memory_high_watermark.relative = 0.6",
      "disk_free_limit.absolute = 1GB",
      "",
      "# Clustering (for future scalability)",
      "cluster_formation.peer_discovery_backend = k8s",
      "cluster_formation.k8s.host = kubernetes.default.svc.cluster.local",
      "cluster_formation.k8s.address_type = hostname",
      "cluster_formation.k8s.service_name = rabbitmq",
      "cluster_formation.k8s.hostname_suffix = .rabbitmq.${var.k8s_namespace}.svc.cluster.local",
      "",
      "# Networking",
      "listeners.tcp.default = 5672",
      "management.tcp.port = 15672",
      "",
      "# Security",
      "management.load_definitions = /etc/rabbitmq/conf.d/definitions.json",
      "",
      "# Logging",
      "log.console = true",
      "log.console.level = info",
      "log.file = false",
      "",
      "# Performance tuning",
      "channel_max = 2048",
      "connection_max = 1000",
      "heartbeat = 60",
      "",
      "# Plugin management",
      "management.rates_mode = basic"
    ])
    
    "definitions.json" = jsonencode({
      rabbit_version    = "3.13.7"
      rabbitmq_version = "3.13.7"
      users = [
        {
          name = var.rabbitmq_username
          password_hash = local.rabbitmq_password_hash
          hashing_algorithm = "rabbit_password_hashing_sha256"
          tags = ["administrator"]
          limits = {}
        }
      ]
      vhosts = [
        {
          name = "/"
        }
      ]
      permissions = [
        {
          user = var.rabbitmq_username
          vhost = "/"
          configure = ".*"
          write = ".*"
          read = ".*"
        }
      ]
      topic_permissions = []
      parameters        = []
      global_parameters = [
        {
          name  = "cluster_name"
          value = "${var.environment}-cluster"
        }
      ]
      policies = [
        {
          vhost     = "/"
          name      = "ha-policy"
          pattern   = ".*"
          apply-to  = "all"
          definition = {
            ha-mode      = "exactly"
            ha-params    = 1
            ha-sync-mode = "automatic"
            message-ttl  = 3600000
          }
          priority = 0
        }
      ]
      queues = [
        {
          name        = var.rabbitmq_queue_name
          vhost       = "/"
          durable     = true
          auto_delete = false
          arguments = {
            x-message-ttl = 3600000
            x-max-length  = 10000
            x-overflow    = "reject-publish"
          }
        }
      ]
      exchanges = [
        {
          name        = var.rabbitmq_exchange_name
          vhost       = "/"
          type        = "topic"
          durable     = true
          auto_delete = false
          internal    = false
          arguments   = {}
        }
      ]
      bindings = [
        {
          source           = var.rabbitmq_exchange_name
          vhost            = "/"
          destination      = var.rabbitmq_queue_name
          destination_type = "queue"
          routing_key      = "clubapp.#"
          arguments        = {}
        }
      ]
    })
  }
}

# RabbitMQ Admin Credentials Secret
resource "kubernetes_secret" "rabbitmq_admin" {
  count = var.rabbitmq_enabled ? 1 : 0

  metadata {
    name      = "rabbitmq-admin"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
    labels = {
      app         = "rabbitmq"
      environment = var.environment
    }
  }

  data = {
    username      = var.rabbitmq_username
    password      = random_password.rabbitmq_password[0].result
    erlang_cookie = random_password.rabbitmq_erlang_cookie[0].result
  }

  type = "Opaque"
}

# RabbitMQ Persistent Volume Claim
resource "kubernetes_persistent_volume_claim" "rabbitmq_data" {
  count = var.rabbitmq_enabled ? 1 : 0

  wait_until_bound = false  # Don't wait for binding since WaitForFirstConsumer requires a pod

  metadata {
    name      = "rabbitmq-data"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
    labels = {
      app         = "rabbitmq"
      component   = "storage"
      environment = var.environment
    }
    annotations = {
      "volume.beta.kubernetes.io/storage-provisioner" = "kubernetes.io/gce-pd"
    }
  }

  spec {
    access_modes       = ["ReadWriteOnce"]
    storage_class_name = var.rabbitmq_storage_class

    resources {
      requests = {
        storage = var.rabbitmq_storage_size
      }
    }
  }
}

# RabbitMQ Deployment
resource "kubernetes_deployment" "rabbitmq" {
  count = var.rabbitmq_enabled ? 1 : 0

  metadata {
    name      = "rabbitmq"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
    labels = {
      app         = "rabbitmq"
      version     = "v1.0.0"
      environment = var.environment
    }
    annotations = {
      "deployment.kubernetes.io/revision" = "1"
    }
  }

  spec {
    replicas = 1
    strategy {
      type = "Recreate"  # Ensures single instance for PVC
    }

    selector {
      match_labels = {
        app = "rabbitmq"
      }
    }

    template {
      metadata {
        labels = {
          app         = "rabbitmq"
          version     = "v1.0.0"
          environment = var.environment
        }
        annotations = {
          "prometheus.io/scrape" = "true"
          "prometheus.io/port"   = "15692"
          "prometheus.io/path"   = "/metrics"
        }
      }

      spec {
        container {
          name              = "rabbitmq"
          image             = "rabbitmq:${var.rabbitmq_image_tag}"
          image_pull_policy = "IfNotPresent"

          env_from {
            config_map_ref {
              name = kubernetes_config_map.rabbitmq_config[0].metadata[0].name
            }
          }

          env {
            name = "RABBITMQ_DEFAULT_USER"
            value_from {
              secret_key_ref {
                name = kubernetes_secret.rabbitmq_admin[0].metadata[0].name
                key  = "username"
              }
            }
          }

          env {
            name = "RABBITMQ_DEFAULT_PASS"
            value_from {
              secret_key_ref {
                name = kubernetes_secret.rabbitmq_admin[0].metadata[0].name
                key  = "password"
              }
            }
          }

          env {
            name = "RABBITMQ_ERLANG_COOKIE"
            value_from {
              secret_key_ref {
                name     = kubernetes_secret.rabbitmq_admin[0].metadata[0].name
                key      = "erlang_cookie"
                optional = true
              }
            }
          }

          env {
            name  = "RABBITMQ_PROMETHEUS_ENABLED"
            value = "true"
          }

          port {
            name           = "amqp"
            container_port = 5672
            protocol       = "TCP"
          }

          port {
            name           = "http"
            container_port = 15672
            protocol       = "TCP"
          }

          port {
            name           = "prometheus"
            container_port = 15692
            protocol       = "TCP"
          }

          volume_mount {
            name       = "data"
            mount_path = "/var/lib/rabbitmq"
          }

          volume_mount {
            name       = "config"
            mount_path = "/etc/rabbitmq/conf.d"
            read_only  = true
          }

          resources {
            requests = {
              cpu               = var.rabbitmq_cpu_request
              memory            = var.rabbitmq_memory_request
              ephemeral-storage = "1Gi"
            }
            limits = {
              cpu               = var.rabbitmq_cpu_limit
              memory            = var.rabbitmq_memory_limit
              ephemeral-storage = "2Gi"
            }
          }

          # Enhanced health checks
          startup_probe {
            exec {
              command = ["rabbitmq-diagnostics", "-q", "ping"]
            }
            initial_delay_seconds = 10
            period_seconds        = 5
            timeout_seconds       = 10
            failure_threshold     = 30
          }

          readiness_probe {
            exec {
              command = ["rabbitmq-diagnostics", "-q", "check_port_listener", "5672"]
            }
            initial_delay_seconds = 15
            period_seconds        = 10
            timeout_seconds       = 5
            failure_threshold     = 3
          }

          liveness_probe {
            exec {
              command = ["rabbitmq-diagnostics", "-q", "status"]
            }
            initial_delay_seconds = 60
            period_seconds        = 60
            timeout_seconds       = 15
            failure_threshold     = 3
          }
        }

        volume {
          name = "data"
          empty_dir {
            size_limit = "1Gi"
          }
        }

        volume {
          name = "config"
          config_map {
            name     = kubernetes_config_map.rabbitmq_advanced_config[0].metadata[0].name
            optional = true
          }
        }
      }
    }
  }

  depends_on = [
    kubernetes_persistent_volume_claim.rabbitmq_data,
    kubernetes_secret.rabbitmq_admin,
    kubernetes_config_map.rabbitmq_config,
    kubernetes_config_map.rabbitmq_advanced_config
  ]
}

# RabbitMQ Service
resource "kubernetes_service" "rabbitmq" {
  count = var.rabbitmq_enabled ? 1 : 0

  metadata {
    name      = "rabbitmq"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
    labels = {
      app          = "rabbitmq"
      version      = "v1.0.0"
      service-tier = "backend"
      environment  = var.environment
    }
    annotations = {
      "prometheus.io/scrape" = "true"
      "prometheus.io/port"   = "15692"
      "prometheus.io/path"   = "/metrics"
    }
  }

  spec {
    type = var.rabbitmq_service_type

    selector = {
      app = "rabbitmq"
    }

    port {
      name        = "amqp"
      port        = 5672
      target_port = 5672
      protocol    = "TCP"
    }

    port {
      name        = "management"
      port        = 15672
      target_port = 15672
      protocol    = "TCP"
    }

    port {
      name        = "prometheus"
      port        = 15692
      target_port = 15692
      protocol    = "TCP"
    }

    session_affinity = "None"
  }
}

# RabbitMQ NetworkPolicy (conditionally enabled)
resource "kubernetes_network_policy" "rabbitmq" {
  count = var.rabbitmq_enabled && var.rabbitmq_network_policy_enabled ? 1 : 0

  metadata {
    name      = "rabbitmq-network-policy"
    namespace = kubernetes_namespace.app_namespace.metadata[0].name
    labels = {
      app             = "rabbitmq"
      security-tier   = "backend"
      policy-version  = "v2.0.0"
      environment     = var.environment
    }
    annotations = {
      description = "Multi-service architecture NetworkPolicy for RabbitMQ"
      "security.kubernetes.io/policy-type" = "zero-trust"
    }
  }

  spec {
    pod_selector {
      match_labels = {
        app = "rabbitmq"
      }
    }

    policy_types = ["Ingress", "Egress"]

    # AMQP Access (Port 5672) - Message Producers/Consumers
    ingress {
      from {
        pod_selector {
          match_labels = {
            app = "clubapp-backend"
          }
        }
      }

      from {
        pod_selector {
          match_labels = {
            app = "websocket-service"
          }
        }
      }

      from {
        pod_selector {
          match_labels = {
            "rabbitmq-client" = "true"
          }
        }
      }

      from {
        pod_selector {
          match_labels = {
            component = "worker"
          }
        }
      }

      from {
        pod_selector {
          match_labels = {
            app = "api-gateway"
          }
        }
      }

      ports {
        protocol = "TCP"
        port     = "5672"
      }
    }

    # Monitoring Access (Port 15692) - Metrics Collection
    ingress {
      from {
        pod_selector {
          match_labels = {
            app = "prometheus"
          }
        }
      }

      from {
        pod_selector {
          match_labels = {
            app = "grafana"
          }
        }
      }

      from {
        namespace_selector {
          match_labels = {
            name = "monitoring"
          }
        }
      }

      ports {
        protocol = "TCP"
        port     = "15692"
      }
    }

    # Management UI Access (Port 15672) - Admin Only
    ingress {
      from {
        pod_selector {
          match_labels = {
            ops = "true"
          }
        }
      }

      from {
        pod_selector {
          match_labels = {
            role = "admin"
          }
        }
      }

      from {
        pod_selector {
          match_labels = {
            component = "bastion"
          }
        }
      }

      ports {
        protocol = "TCP"
        port     = "15672"
      }
    }

    # Health Checks - Kubernetes Probes
    ingress {
      from {}

      ports {
        protocol = "TCP"
        port     = "5672"
      }
    }

    # DNS Resolution - Required for all pods
    egress {
      to {
        namespace_selector {
          match_labels = {
            "kubernetes.io/metadata.name" = "kube-system"
          }
        }
      }

      to {
        pod_selector {
          match_labels = {
            "k8s-app" = "kube-dns"
          }
        }
      }

      to {
        pod_selector {
          match_labels = {
            app = "coredns"
          }
        }
      }

      ports {
        protocol = "UDP"
        port     = "53"
      }

      ports {
        protocol = "TCP"
        port     = "53"
      }
    }

    # RabbitMQ Clustering - Inter-node Communication
    egress {
      to {
        pod_selector {
          match_labels = {
            app = "rabbitmq"
          }
        }
      }

      ports {
        protocol = "TCP"
        port     = "5672"
      }

      ports {
        protocol = "TCP"
        port     = "25672"
      }

      ports {
        protocol = "TCP"
        port     = "4369"
      }
    }

    # External Services - HTTPS for external APIs
    egress {
      to {}

      ports {
        protocol = "TCP"
        port     = "443"
      }

      ports {
        protocol = "TCP"
        port     = "80"
      }
    }

    # Internal Service Communication
    egress {
      to {
        pod_selector {
          match_labels = {
            app = "redis"
          }
        }
      }

      ports {
        protocol = "TCP"
        port     = "6379"
      }
    }

    egress {
      to {
        pod_selector {
          match_labels = {
            app = "mongodb"
          }
        }
      }

      ports {
        protocol = "TCP"
        port     = "27017"
      }
    }

    # Logging and Monitoring Egress
    egress {
      to {
        pod_selector {
          match_labels = {
            app = "elasticsearch"
          }
        }
      }

      to {
        pod_selector {
          match_labels = {
            app = "fluentd"
          }
        }
      }

      ports {
        protocol = "TCP"
        port     = "9200"
      }
    }
  }
}

# Local values for RabbitMQ connection details
locals {
  rabbitmq_host = var.rabbitmq_enabled ? "rabbitmq.${var.k8s_namespace}.svc.cluster.local" : ""
  rabbitmq_uri = var.rabbitmq_enabled ? "amqp://${var.rabbitmq_username}:${urlencode(random_password.rabbitmq_password[0].result)}@${local.rabbitmq_host}:5672" : ""
  rabbitmq_management_url = var.rabbitmq_enabled ? "http://${local.rabbitmq_host}:15672" : ""
  rabbitmq_prometheus_url = var.rabbitmq_enabled ? "http://${local.rabbitmq_host}:15692/metrics" : ""
}
