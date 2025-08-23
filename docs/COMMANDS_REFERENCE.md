# Atlas, kubectl, and Terraform Commands Reference

This document provides comprehensive commands and examples for MongoDB Atlas, kubectl (Kubernetes), and Terraform.

## Table of Contents
- [MongoDB Atlas CLI](#mongodb-atlas-cli)
- [kubectl Commands](#kubectl-commands)
- [Terraform Commands](#terraform-commands)

---

## MongoDB Atlas CLI

### Installation
```bash
# Windows (using Chocolatey)
choco install mongodb-atlas-cli

# Windows (using Scoop)
scoop install atlas

# macOS
brew install mongodb-atlas-cli

# Linux
curl -fLo atlas https://github.com/mongodb/mongodb-atlas-cli/releases/latest/download/atlas-linux-x86_64
chmod +x atlas
sudo mv atlas /usr/local/bin/
```

### Authentication
```bash
# Login to Atlas
atlas auth login

# Configure API keys
atlas config set public_api_key <your-public-key>
atlas config set private_api_key <your-private-key>
atlas config set org_id <your-org-id>

# List current configuration
atlas config list
```

### Project Management
```bash
# List all projects
atlas projects list

# Create a new project
atlas projects create "My New Project"

# Set default project
atlas config set project_id <project-id>

# Describe a project
atlas projects describe <project-id>

# Delete a project
atlas projects delete <project-id>
```

### Cluster Management
```bash
# List all clusters in current project
atlas clusters list

# Create a new cluster
atlas clusters create myCluster \
  --provider AWS \
  --region US_EAST_1 \
  --tier M10 \
  --diskSizeGB 10 \
  --backup

# Describe a cluster
atlas clusters describe myCluster

# Update a cluster (scale up)
atlas clusters update myCluster --tier M20

# Pause a cluster
atlas clusters pause myCluster

# Start a paused cluster
atlas clusters start myCluster

# Delete a cluster
atlas clusters delete myCluster --force
```

### Database Users
```bash
# List database users
atlas dbusers list

# Create a database user
atlas dbusers create \
  --username myuser \
  --password mypassword \
  --role readWriteAnyDatabase

# Create user with specific database access
atlas dbusers create \
  --username appuser \
  --password securepassword \
  --role readWrite \
  --scope myapp

# Update user password
atlas dbusers update appuser --password newpassword

# Delete a database user
atlas dbusers delete myuser --force
```

### Network Access (IP Whitelist)
```bash
# List IP access list entries
atlas accessLists list

# Add IP address to whitelist
atlas accessLists create \
  --type ipAddress \
  --entry "192.168.1.1" \
  --comment "Office IP"

# Add CIDR block
atlas accessLists create \
  --type cidrBlock \
  --entry "10.0.0.0/8" \
  --comment "Private network"

# Allow access from anywhere (not recommended for production)
atlas accessLists create \
  --type ipAddress \
  --entry "0.0.0.0/0" \
  --comment "Allow all"

# Delete IP access list entry
atlas accessLists delete "192.168.1.1"
```

### Backup and Restore
```bash
# List backup snapshots
atlas backups snapshots list myCluster

# Create an on-demand backup
atlas backups snapshots create myCluster \
  --desc "Before migration backup"

# List backup restores
atlas backups restores list myCluster

# Restore from snapshot
atlas backups restores start myCluster \
  --snapshotId <snapshot-id> \
  --targetClusterName myRestoredCluster
```

### Monitoring and Logs
```bash
# Get cluster metrics
atlas metrics clusters myCluster

# Get database metrics
atlas metrics databases myCluster myDatabase

# Download logs
atlas logs download myCluster mongodb.log

# Stream logs (real-time)
atlas logs stream myCluster
```

---

## kubectl Commands

### Cluster Management
```bash
# Get cluster info
kubectl cluster-info

# Get cluster nodes
kubectl get nodes
kubectl get nodes -o wide

# Describe a node
kubectl describe node <node-name>

# Get cluster version
kubectl version

# Get cluster contexts
kubectl config get-contexts

# Switch context
kubectl config use-context <context-name>

# Set current namespace
kubectl config set-context --current --namespace=<namespace>
```

### Namespace Management
```bash
# List namespaces
kubectl get namespaces
kubectl get ns

# Create namespace
kubectl create namespace my-app

# Create namespace from YAML
kubectl apply -f - <<EOF
apiVersion: v1
kind: Namespace
metadata:
  name: my-app
  labels:
    name: my-app
EOF

# Delete namespace
kubectl delete namespace my-app

# Set default namespace for current context
kubectl config set-context --current --namespace=my-app
```

### Pod Management
```bash
# List pods
kubectl get pods
kubectl get pods -o wide
kubectl get pods --all-namespaces
kubectl get pods -n <namespace>

# Create a simple pod
kubectl run nginx --image=nginx --port=80

# Create pod from YAML
kubectl apply -f pod.yaml

# Describe a pod
kubectl describe pod <pod-name>

# Get pod logs
kubectl logs <pod-name>
kubectl logs <pod-name> -f  # Follow logs
kubectl logs <pod-name> -c <container-name>  # Specific container

# Execute commands in pod
kubectl exec -it <pod-name> -- /bin/bash
kubectl exec -it <pod-name> -c <container-name> -- /bin/sh

# Port forward
kubectl port-forward <pod-name> 8080:80

# Delete pod
kubectl delete pod <pod-name>
```

### Deployment Management
```bash
# Create deployment
kubectl create deployment nginx --image=nginx

# Create deployment with replicas
kubectl create deployment my-app --image=my-app:latest --replicas=3

# Apply deployment from YAML
kubectl apply -f deployment.yaml

# List deployments
kubectl get deployments
kubectl get deploy

# Describe deployment
kubectl describe deployment <deployment-name>

# Scale deployment
kubectl scale deployment <deployment-name> --replicas=5

# Update deployment image
kubectl set image deployment/<deployment-name> container-name=new-image:tag

# Rollback deployment
kubectl rollout undo deployment/<deployment-name>
kubectl rollout undo deployment/<deployment-name> --to-revision=2

# Check rollout status
kubectl rollout status deployment/<deployment-name>

# Get rollout history
kubectl rollout history deployment/<deployment-name>

# Delete deployment
kubectl delete deployment <deployment-name>
```

### Service Management
```bash
# List services
kubectl get services
kubectl get svc

# Create service (ClusterIP)
kubectl expose deployment <deployment-name> --port=80 --target-port=8080

# Create service (NodePort)
kubectl expose deployment <deployment-name> --type=NodePort --port=80

# Create service (LoadBalancer)
kubectl expose deployment <deployment-name> --type=LoadBalancer --port=80

# Create service from YAML
kubectl apply -f service.yaml

# Describe service
kubectl describe service <service-name>

# Delete service
kubectl delete service <service-name>
```

### ConfigMap and Secret Management
```bash
# Create ConfigMap from literals
kubectl create configmap my-config \
  --from-literal=database_url=mongodb://localhost:27017 \
  --from-literal=api_key=abc123

# Create ConfigMap from file
kubectl create configmap my-config --from-file=config.properties

# Create ConfigMap from directory
kubectl create configmap my-config --from-file=config/

# List ConfigMaps
kubectl get configmaps
kubectl get cm

# Describe ConfigMap
kubectl describe configmap my-config

# Create Secret from literals
kubectl create secret generic my-secret \
  --from-literal=username=admin \
  --from-literal=password=secretpassword

# Create Secret from file
kubectl create secret generic my-secret --from-file=secret.txt

# Create TLS Secret
kubectl create secret tls my-tls-secret \
  --cert=path/to/cert.crt \
  --key=path/to/cert.key

# List secrets
kubectl get secrets

# Describe secret (won't show values)
kubectl describe secret my-secret

# Get secret values (base64 encoded)
kubectl get secret my-secret -o yaml

# Delete ConfigMap/Secret
kubectl delete configmap my-config
kubectl delete secret my-secret
```

### Ingress Management
```bash
# List ingresses
kubectl get ingress
kubectl get ing

# Create ingress from YAML
kubectl apply -f ingress.yaml

# Describe ingress
kubectl describe ingress <ingress-name>

# Delete ingress
kubectl delete ingress <ingress-name>
```

### Persistent Volume Management
```bash
# List persistent volumes
kubectl get pv

# List persistent volume claims
kubectl get pvc

# Create PVC from YAML
kubectl apply -f pvc.yaml

# Describe PVC
kubectl describe pvc <pvc-name>

# Delete PVC
kubectl delete pvc <pvc-name>
```

### Resource Management and Troubleshooting
```bash
# Get resource usage
kubectl top nodes
kubectl top pods

# Get events
kubectl get events
kubectl get events --sort-by='.metadata.creationTimestamp'

# Describe any resource
kubectl describe <resource-type> <resource-name>

# Get resource in YAML/JSON format
kubectl get pod <pod-name> -o yaml
kubectl get deployment <deployment-name> -o json

# Apply/Update resources
kubectl apply -f resource.yaml
kubectl apply -f directory/
kubectl apply -k kustomization/

# Delete resources
kubectl delete -f resource.yaml
kubectl delete pod,service <name>

# Force delete (use with caution)
kubectl delete pod <pod-name> --force --grace-period=0
```

### YAML Examples

#### Deployment Example
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx-deployment
  labels:
    app: nginx
spec:
  replicas: 3
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
    spec:
      containers:
      - name: nginx
        image: nginx:1.21
        ports:
        - containerPort: 80
        env:
        - name: ENV_VAR
          value: "production"
        resources:
          requests:
            memory: "64Mi"
            cpu: "250m"
          limits:
            memory: "128Mi"
            cpu: "500m"
```

#### Service Example
```yaml
apiVersion: v1
kind: Service
metadata:
  name: nginx-service
spec:
  selector:
    app: nginx
  ports:
    - protocol: TCP
      port: 80
      targetPort: 80
  type: LoadBalancer
```

---

## Terraform Commands

### Initialization and Setup
```bash
# Initialize Terraform (run in directory with .tf files)
terraform init

# Initialize with backend reconfiguration
terraform init -reconfigure

# Initialize and upgrade providers
terraform init -upgrade

# Initialize with specific backend config
terraform init -backend-config="bucket=my-terraform-state"

# Download specific provider version
terraform init -plugin-dir=./plugins
```

### Planning and Validation
```bash
# Validate Terraform configuration
terraform validate

# Format Terraform files
terraform fmt
terraform fmt -recursive

# Create execution plan
terraform plan

# Create plan and save to file
terraform plan -out=tfplan

# Create plan for specific target
terraform plan -target=resource_type.resource_name

# Create destroy plan
terraform plan -destroy

# Show human-readable plan
terraform show tfplan
```

### Apply and Destroy
```bash
# Apply changes
terraform apply

# Apply without confirmation prompt
terraform apply -auto-approve

# Apply specific plan file
terraform apply tfplan

# Apply with variable override
terraform apply -var="instance_type=t3.large"

# Apply with variable file
terraform apply -var-file="production.tfvars"

# Apply targeting specific resource
terraform apply -target=resource_type.resource_name

# Destroy infrastructure
terraform destroy

# Destroy without confirmation
terraform destroy -auto-approve

# Destroy specific resource
terraform destroy -target=resource_type.resource_name
```

### State Management
```bash
# List resources in state
terraform state list

# Show specific resource from state
terraform state show resource_type.resource_name

# Remove resource from state (without destroying)
terraform state rm resource_type.resource_name

# Import existing resource into state
terraform import resource_type.resource_name existing_resource_id

# Move resource in state
terraform state mv old_name new_name

# Pull remote state to local
terraform state pull

# Push local state to remote
terraform state push terraform.tfstate

# Replace provider in state (for provider migrations)
terraform state replace-provider old-provider new-provider
```

### Workspace Management
```bash
# List workspaces
terraform workspace list

# Show current workspace
terraform workspace show

# Create new workspace
terraform workspace new development

# Switch to workspace
terraform workspace select production

# Delete workspace
terraform workspace delete staging
```

### Output and Variables
```bash
# Show output values
terraform output

# Show specific output
terraform output instance_ip

# Show output in JSON format
terraform output -json

# Set variable via command line
terraform apply -var="region=us-west-2"

# Use variable file
terraform apply -var-file="vars.tfvars"

# Use multiple variable files
terraform apply -var-file="common.tfvars" -var-file="production.tfvars"
```

### Configuration Examples

#### Basic Provider Configuration
```hcl
terraform {
  required_version = ">= 1.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 4.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone
}
```

#### Variables Example
```hcl
variable "project_id" {
  description = "The GCP project ID"
  type        = string
}

variable "region" {
  description = "The GCP region"
  type        = string
  default     = "us-central1"
}

variable "instance_types" {
  description = "Allowed instance types"
  type        = list(string)
  default     = ["e2-medium", "e2-standard-2"]
}

variable "labels" {
  description = "Labels to apply to resources"
  type        = map(string)
  default = {
    environment = "development"
    project     = "my-app"
  }
}
```

#### Outputs Example
```hcl
output "cluster_endpoint" {
  description = "Kubernetes cluster endpoint"
  value       = google_container_cluster.primary.endpoint
  sensitive   = true
}

output "cluster_name" {
  description = "Kubernetes cluster name"
  value       = google_container_cluster.primary.name
}

output "instance_ips" {
  description = "Instance IP addresses"
  value = {
    for instance in google_compute_instance.vm : 
    instance.name => instance.network_interface[0].network_ip
  }
}
```

#### GKE Cluster Example
```hcl
resource "google_container_cluster" "primary" {
  name               = "${var.project_id}-gke"
  location           = var.region
  initial_node_count = 1

  # We can't create a cluster with no node pool defined, but we want to only use
  # separately managed node pools. So we create the smallest possible default
  # node pool and immediately delete it.
  remove_default_node_pool = true

  master_auth {
    client_certificate_config {
      issue_client_certificate = false
    }
  }

  network    = google_compute_network.vpc.name
  subnetwork = google_compute_subnetwork.subnet.name

  networking_mode = "VPC_NATIVE"
  ip_allocation_policy {
    cluster_secondary_range_name  = "k8s-pod-range"
    services_secondary_range_name = "k8s-service-range"
  }
}

resource "google_container_node_pool" "primary_nodes" {
  name       = "${google_container_cluster.primary.name}-node-pool"
  location   = var.region
  cluster    = google_container_cluster.primary.name
  node_count = var.gke_num_nodes

  node_config {
    oauth_scopes = [
      "https://www.googleapis.com/auth/logging.write",
      "https://www.googleapis.com/auth/monitoring",
    ]

    labels = {
      env = var.project_id
    }

    machine_type = "e2-medium"
    disk_size_gb = 20
    disk_type    = "pd-standard"

    metadata = {
      disable-legacy-endpoints = "true"
    }
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }
}
```

### Backend Configuration Examples

#### GCS Backend
```hcl
terraform {
  backend "gcs" {
    bucket = "my-terraform-state-bucket"
    prefix = "terraform/state"
  }
}
```

#### S3 Backend
```hcl
terraform {
  backend "s3" {
    bucket = "my-terraform-state"
    key    = "path/to/terraform.tfstate"
    region = "us-west-2"
  }
}
```

### Debugging and Logging
```bash
# Enable detailed logging
export TF_LOG=DEBUG
terraform plan

# Log to specific file
export TF_LOG=INFO
export TF_LOG_PATH=./terraform.log
terraform apply

# Available log levels: TRACE, DEBUG, INFO, WARN, ERROR

# Disable logging
unset TF_LOG
unset TF_LOG_PATH
```

### Common Terraform Commands Workflow
```bash
# 1. Initialize project
terraform init

# 2. Validate configuration
terraform validate

# 3. Format files
terraform fmt -recursive

# 4. Create plan
terraform plan -out=tfplan

# 5. Apply plan
terraform apply tfplan

# 6. Check outputs
terraform output

# 7. Make changes and repeat 4-6

# 8. When done, destroy resources
terraform destroy
```

### tfvars File Example
```hcl
# production.tfvars
project_id = "my-production-project"
region     = "us-central1"
zone       = "us-central1-a"

gke_num_nodes = 3
gke_machine_type = "e2-standard-2"

labels = {
  environment = "production"
  team        = "platform"
  cost-center = "engineering"
}

allowed_ip_ranges = [
  "10.0.0.0/8",
  "172.16.0.0/12"
]
```

---

## Integration Examples

### Using All Three Together

#### 1. Terraform to create GKE cluster and MongoDB Atlas cluster
```hcl
# Create GKE cluster
resource "google_container_cluster" "app_cluster" {
  name     = "app-cluster"
  location = var.region
  # ... configuration
}

# Create Atlas cluster
resource "mongodbatlas_cluster" "app_database" {
  project_id   = var.atlas_project_id
  name         = "app-database"
  cluster_type = "REPLICASET"
  
  provider_settings {
    provider_name     = "GCP"
    region_name       = "CENTRAL_US"
    instance_size_name = "M10"
  }
}
```

#### 2. kubectl to deploy application
```bash
# Get GKE credentials
gcloud container clusters get-credentials app-cluster --region=us-central1

# Deploy application
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: my-app
spec:
  replicas: 3
  selector:
    matchLabels:
      app: my-app
  template:
    metadata:
      labels:
        app: my-app
    spec:
      containers:
      - name: app
        image: my-app:latest
        env:
        - name: MONGODB_URI
          valueFrom:
            secretKeyRef:
              name: mongodb-secret
              key: connection-string
EOF
```

#### 3. Atlas CLI to manage database
```bash
# Create database user for the application
atlas dbusers create \
  --username app-user \
  --password $(openssl rand -base64 32) \
  --role readWrite \
  --scope my-app-db

# Add GKE cluster IPs to whitelist
kubectl get nodes -o jsonpath='{.items[*].status.addresses[?(@.type=="ExternalIP")].address}' | \
  tr ' ' '\n' | \
  xargs -I {} atlas accessLists create --type ipAddress --entry {} --comment "GKE node"
```

This comprehensive reference should serve you well for future work with these tools. Save this file and refer to it whenever you need to perform operations with Atlas, kubectl, or Terraform.
