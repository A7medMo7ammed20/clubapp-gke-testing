# ClubApp — Staging Starter (MongoDB Atlas + GKE + NestJS)

This pack gives you:
- PowerShell & Bash scripts to create Atlas (M10, autoscaling), network access, DB user, and K8s resources.
- Kubernetes manifests (Deployment, Service, HPA, NetworkPolicy, Namespace labels).
- NestJS config to read `.app.env.staging` with validation.
- Comprehensive docs with CLI and GCP Console UI steps for each stage.

## Table of Contents
- [Quick Start (CLI)](#quick-start-cli)
- [Prerequisites](#prerequisites)
- [Environment Setup](#environment-setup)
- [GKE Cluster Creation](#gke-cluster-creation)
- [Cloud NAT Configuration](#cloud-nat-configuration)
- [Authentication Plugin Setup](#authentication-plugin-setup)
- [Verification](#verification)
- [Troubleshooting](#troubleshooting)

## Quick Start (CLI)

1) Install CLIs & login:
```bash
gcloud auth login
gcloud auth application-default login
atlas auth login
```

2) Copy env templates:
```bash
cp .env.staging.example .env.staging
cp .app.env.staging.example .app.env.staging
# Edit .env.staging (project/cluster names). Leave Mongo vars blank in .app.env.staging
```

3) Run one script:
### Windows
```powershell
pwsh -File scripts/staging.ps1
```
### macOS/Linux
```bash
chmod +x scripts/staging.sh
./scripts/staging.sh
```

4) Verify:
```bash
kubectl -n clubapp-staging get pods,svc,hpa
```

Your Nest app reads env from `.app.env.staging` locally and from Secret `app-env` in Kubernetes.

---

# Complete GKE Cluster Creation and NAT Configuration Guide

This comprehensive guide provides step-by-step instructions for creating Google Kubernetes Engine (GKE) clusters and configuring Cloud NAT using PowerShell, Bash, and the Google Cloud Console UI.

## Prerequisites

### Required Tools
- Google Cloud SDK (gcloud CLI)
- kubectl
- gke-gcloud-auth-plugin

### Required Permissions
- `container.clusters.create`
- `compute.networks.create`
- `compute.routers.create`
- `compute.addresses.create`

### Project Setup
1. Enable required APIs:
   - Kubernetes Engine API
   - Compute Engine API
   - Cloud Resource Manager API

## Environment Setup

### PowerShell Setup
```powershell
# Set project variables
$env:GCP_PROJECT_ID = "your-project-id"
$env:GKE_CLUSTER_NAME = "your-cluster-name"
$env:GKE_ZONE = "us-central1-a"
$env:GKE_REGION = "us-central1"
$env:NETWORK_NAME = "gke-network"
$env:SUBNET_NAME = "gke-subnet"
$env:ROUTER_NAME = "gke-router"
$env:NAT_NAME = "gke-nat"

# Set default project
gcloud config set project $env:GCP_PROJECT_ID
gcloud config set compute/zone $env:GKE_ZONE
gcloud config set compute/region $env:GKE_REGION
```

### Bash Setup
```bash
# Set project variables
export GCP_PROJECT_ID="your-project-id"
export GKE_CLUSTER_NAME="your-cluster-name"
export GKE_ZONE="us-central1-a"
export GKE_REGION="us-central1"
export NETWORK_NAME="gke-network"
export SUBNET_NAME="gke-subnet"
export ROUTER_NAME="gke-router"
export NAT_NAME="gke-nat"

# Set default project
gcloud config set project $GCP_PROJECT_ID
gcloud config set compute/zone $GKE_ZONE
gcloud config set compute/region $GKE_REGION
```

## GKE Cluster Creation

### Method 1: PowerShell Commands

#### Option A: Standard Cluster
```powershell
# Create VPC network
gcloud compute networks create $env:NETWORK_NAME --subnet-mode=custom

# Create subnet
gcloud compute networks subnets create $env:SUBNET_NAME `
    --network=$env:NETWORK_NAME `
    --range=10.0.0.0/24 `
    --region=$env:GKE_REGION `
    --secondary-range=pods=10.1.0.0/16,services=10.2.0.0/16

# Create GKE Standard cluster
gcloud container clusters create $env:GKE_CLUSTER_NAME `
    --zone=$env:GKE_ZONE `
    --num-nodes=3 `
    --enable-autoscaling `
    --min-nodes=1 `
    --max-nodes=5 `
    --machine-type=e2-standard-2 `
    --disk-size=50GB `
    --disk-type=pd-standard `
    --network=$env:NETWORK_NAME `
    --subnetwork=$env:SUBNET_NAME `
    --cluster-secondary-range-name=pods `
    --services-secondary-range-name=services `
    --enable-ip-alias `
    --enable-network-policy `
    --release-channel=regular `
    --enable-shielded-nodes `
    --enable-autorepair `
    --enable-autoupgrade
```

#### Option B: Autopilot Cluster (Recommended)
```powershell
# Create GKE Autopilot cluster
gcloud container clusters create-auto $env:GKE_CLUSTER_NAME `
    --region=$env:GKE_REGION `
    --network=$env:NETWORK_NAME `
    --subnetwork=$env:SUBNET_NAME `
    --cluster-secondary-range-name=pods `
    --services-secondary-range-name=services `
    --release-channel=regular `
    --enable-shielded-nodes
```

### Method 2: Bash Commands

#### Option A: Standard Cluster
```bash
# Create VPC network
gcloud compute networks create $NETWORK_NAME --subnet-mode=custom

# Create subnet
gcloud compute networks subnets create $SUBNET_NAME \
    --network=$NETWORK_NAME \
    --range=10.0.0.0/24 \
    --region=$GKE_REGION \
    --secondary-range=pods=10.1.0.0/16,services=10.2.0.0/16

# Create GKE Standard cluster
gcloud container clusters create $GKE_CLUSTER_NAME \
    --zone=$GKE_ZONE \
    --num-nodes=3 \
    --enable-autoscaling \
    --min-nodes=1 \
    --max-nodes=5 \
    --machine-type=e2-standard-2 \
    --disk-size=50GB \
    --disk-type=pd-standard \
    --network=$NETWORK_NAME \
    --subnetwork=$SUBNET_NAME \
    --cluster-secondary-range-name=pods \
    --services-secondary-range-name=services \
    --enable-ip-alias \
    --enable-network-policy \
    --release-channel=regular \
    --enable-shielded-nodes \
    --enable-autorepair \
    --enable-autoupgrade
```

#### Option B: Autopilot Cluster (Recommended)
```bash
# Create GKE Autopilot cluster
gcloud container clusters create-auto $GKE_CLUSTER_NAME \
    --region=$GKE_REGION \
    --network=$NETWORK_NAME \
    --subnetwork=$SUBNET_NAME \
    --cluster-secondary-range-name=pods \
    --services-secondary-range-name=services \
    --release-channel=regular \
    --enable-shielded-nodes
```

### Method 3: Google Cloud Console UI

1. **Navigate to GKE**:
   - Go to [Google Cloud Console](https://console.cloud.google.com)
   - Navigate to **Kubernetes Engine** > **Clusters**

2. **Create Cluster**:
   - Click **CREATE**
   - Choose **GKE Standard** or **GKE Autopilot**

3. **Configure Cluster** (Standard mode):
   - **Cluster basics**:
     - Name: `your-cluster-name`
     - Location type: **Zonal** or **Regional**
     - Zone/Region: `us-central1-a` or `us-central1`
   
   - **Node Pools**:
     - Machine type: `e2-standard-2`
     - Number of nodes: `3`
     - Enable autoscaling: ✓
     - Minimum nodes: `1`
     - Maximum nodes: `5`
   
   - **Networking**:
     - Network: Create new or select existing
     - Node subnet: Create new or select existing
     - Enable VPC-native networking: ✓
   
   - **Security**:
     - Enable Shielded GKE Nodes: ✓
     - Enable Workload Identity: ✓

4. **Create the cluster**:
   - Review settings
   - Click **CREATE**

## Cloud NAT Configuration

### Method 1: PowerShell Commands

```powershell
# Create Cloud Router
gcloud compute routers create $env:ROUTER_NAME `
    --network=$env:NETWORK_NAME `
    --region=$env:GKE_REGION

# Create Cloud NAT
gcloud compute routers nats create $env:NAT_NAME `
    --router=$env:ROUTER_NAME `
    --region=$env:GKE_REGION `
    --nat-all-subnet-ip-ranges `
    --auto-allocate-static-ips

# Optional: Create static IP for NAT
$env:NAT_IP_NAME = "gke-nat-ip"
gcloud compute addresses create $env:NAT_IP_NAME `
    --region=$env:GKE_REGION

# Update NAT to use static IP
gcloud compute routers nats update $env:NAT_NAME `
    --router=$env:ROUTER_NAME `
    --region=$env:GKE_REGION `
    --nat-external-ip-pool=$env:NAT_IP_NAME
```

### Method 2: Bash Commands

```bash
# Create Cloud Router
gcloud compute routers create $ROUTER_NAME \
    --network=$NETWORK_NAME \
    --region=$GKE_REGION

# Create Cloud NAT
gcloud compute routers nats create $NAT_NAME \
    --router=$ROUTER_NAME \
    --region=$GKE_REGION \
    --nat-all-subnet-ip-ranges \
    --auto-allocate-static-ips

# Optional: Create static IP for NAT
NAT_IP_NAME="gke-nat-ip"
gcloud compute addresses create $NAT_IP_NAME \
    --region=$GKE_REGION

# Update NAT to use static IP
gcloud compute routers nats update $NAT_NAME \
    --router=$ROUTER_NAME \
    --region=$GKE_REGION \
    --nat-external-ip-pool=$NAT_IP_NAME
```

### Method 3: Google Cloud Console UI

1. **Navigate to Cloud NAT**:
   - Go to **VPC network** > **Cloud NAT**

2. **Create Cloud NAT Gateway**:
   - Click **CREATE CLOUD NAT GATEWAY**
   - Gateway name: `gke-nat`
   - VPC network: Select your network
   - Region: Select your region

3. **Configure Router**:
   - Cloud Router: **Create new router**
   - Router name: `gke-router`

4. **Configure NAT Mapping**:
   - Source: **Primary and secondary ranges for all subnets**
   - Cloud NAT IP addresses: **Automatic**

5. **Create the NAT Gateway**:
   - Click **CREATE**

## Authentication Plugin Setup

### Install gke-gcloud-auth-plugin

#### PowerShell
```powershell
# Install the plugin
gcloud components install gke-gcloud-auth-plugin

# Verify installation
gke-gcloud-auth-plugin --version

# Set environment variable
$env:USE_GKE_GCLOUD_AUTH_PLUGIN = "True"

# Make it permanent (add to PowerShell profile)
Add-Content $PROFILE '$env:USE_GKE_GCLOUD_AUTH_PLUGIN = "True"'
```

#### Bash
```bash
# Install the plugin
gcloud components install gke-gcloud-auth-plugin

# Verify installation
gke-gcloud-auth-plugin --version

# Set environment variable
export USE_GKE_GCLOUD_AUTH_PLUGIN=True

# Make it permanent (add to bashrc/bash_profile)
echo 'export USE_GKE_GCLOUD_AUTH_PLUGIN=True' >> ~/.bashrc
source ~/.bashrc
```

### Configure kubectl

#### PowerShell
```powershell
# Get cluster credentials
gcloud container clusters get-credentials $env:GKE_CLUSTER_NAME `
    --zone=$env:GKE_ZONE `
    --project=$env:GCP_PROJECT_ID

# For regional clusters, use:
# gcloud container clusters get-credentials $env:GKE_CLUSTER_NAME `
#     --region=$env:GKE_REGION `
#     --project=$env:GCP_PROJECT_ID
```

#### Bash
```bash
# Get cluster credentials
gcloud container clusters get-credentials $GKE_CLUSTER_NAME \
    --zone=$GKE_ZONE \
    --project=$GCP_PROJECT_ID

# For regional clusters, use:
# gcloud container clusters get-credentials $GKE_CLUSTER_NAME \
#     --region=$GKE_REGION \
#     --project=$GCP_PROJECT_ID
```

## Verification

### Verify Cluster Access
```bash
# Check cluster status
gcloud container clusters describe $GKE_CLUSTER_NAME --zone=$GKE_ZONE

# Test kubectl access
kubectl get nodes
kubectl get namespaces
kubectl cluster-info
```

### Verify NAT Configuration
```bash
# Check NAT gateway status
gcloud compute routers nats describe $NAT_NAME \
    --router=$ROUTER_NAME \
    --region=$GKE_REGION

# Check router status
gcloud compute routers describe $ROUTER_NAME --region=$GKE_REGION
```

### Test Internet Connectivity from Pods
```bash
# Create a test pod
kubectl run test-pod --image=busybox --rm -it --restart=Never -- /bin/sh

# Inside the pod, test internet connectivity
nslookup google.com
wget -qO- ifconfig.me  # Should show your NAT IP
exit
```

## Troubleshooting

### Common Issues

#### 1. Quota Exceeded
```
ERROR: insufficient project quota to satisfy request
```
**Solution**: Check and increase quotas in [GCP Console](https://console.cloud.google.com/iam-admin/quotas)

#### 2. Authentication Plugin Missing
```
CRITICAL: ACTION REQUIRED: gke-gcloud-auth-plugin was not found
```
**Solution**: Install the plugin using the commands above

#### 3. Network Already Exists
```
ERROR: The resource 'projects/PROJECT/global/networks/NETWORK' already exists
```
**Solution**: Use existing network or choose a different name

#### 4. Insufficient Permissions
```
ERROR: Required permissions are missing
```
**Solution**: Ensure you have the required IAM roles:
- `roles/container.admin`
- `roles/compute.admin`
- `roles/iam.serviceAccountUser`

### Useful Commands

#### PowerShell
```powershell
# List all clusters
gcloud container clusters list

# Delete cluster
gcloud container clusters delete $env:GKE_CLUSTER_NAME --zone=$env:GKE_ZONE

# Get cluster credentials
gcloud container clusters get-credentials $env:GKE_CLUSTER_NAME --zone=$env:GKE_ZONE

# Check current context
kubectl config current-context

# Switch context
kubectl config use-context CONTEXT_NAME
```

#### Bash
```bash
# List all clusters
gcloud container clusters list

# Delete cluster
gcloud container clusters delete $GKE_CLUSTER_NAME --zone=$GKE_ZONE

# Get cluster credentials
gcloud container clusters get-credentials $GKE_CLUSTER_NAME --zone=$GKE_ZONE

# Check current context
kubectl config current-context

# Switch context
kubectl config use-context CONTEXT_NAME
```

## Best Practices

1. **Use Autopilot clusters** for simplified management
2. **Enable Workload Identity** for secure pod-to-GCP service authentication
3. **Use regional clusters** for high availability
4. **Enable network policies** for enhanced security
5. **Set up monitoring** with Cloud Monitoring and Logging
6. **Use least privilege** IAM roles
7. **Regularly update** clusters to the latest versions
8. **Implement resource quotas** to prevent resource exhaustion
9. **Use namespaces** to organize workloads
10. **Set up backup strategies** for critical data

## Resources

- [GKE Documentation](https://cloud.google.com/kubernetes-engine/docs)
- [kubectl Reference](https://kubernetes.io/docs/reference/kubectl/)
- [Cloud NAT Documentation](https://cloud.google.com/nat/docs)
- [GCP IAM Roles](https://cloud.google.com/iam/docs/understanding-roles)
- [Kubernetes Best Practices](https://kubernetes.io/docs/concepts/configuration/overview/)

---

**Note**: Replace placeholder values (like `your-project-id`, `your-cluster-name`) with your actual values before running the commands.
