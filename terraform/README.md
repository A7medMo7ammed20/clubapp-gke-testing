# ClubApp Staging Infrastructure - Terraform

This directory contains Terraform configurations to manage the ClubApp staging infrastructure on Google Cloud Platform (GCP) and MongoDB Atlas.

## Overview

The Terraform configuration creates and manages:

- **GKE Cluster**: A zonal Kubernetes cluster with autoscaling
- **Networking**: VPC, Cloud Router, Cloud NAT with static IP
- **MongoDB Atlas**: Project, cluster, database user, and access lists
- **Kubernetes Resources**: Namespace, secrets, service accounts
- **IAM**: Service accounts and role bindings for Workload Identity

## Prerequisites

### Required Tools

1. **Terraform** (>= 1.0)
   ```bash
   # Install via Chocolatey (Windows)
   choco install terraform
   
   # Or download from https://terraform.io/downloads
   ```

2. **Google Cloud SDK**
   ```bash
   # Install via Chocolatey (Windows)
   choco install gcloudsdk
   
   # Or download from https://cloud.google.com/sdk/docs/install
   ```

3. **MongoDB Atlas CLI** (optional but recommended)
   ```bash
   # Install via Chocolatey (Windows)
   choco install mongodb-atlas-cli
   
   # Or download from https://docs.atlas.mongodb.com/atlas-cli/
   ```

4. **kubectl**
   ```bash
   # Install via Google Cloud SDK
   gcloud components install kubectl
   ```

### Authentication

1. **Google Cloud Authentication**
   ```bash
   gcloud auth login
   gcloud config set project your-project-id
   ```

2. **MongoDB Atlas API Keys**
   - Create API keys in Atlas: Organization Settings → API Keys
   - Note down the Public Key, Private Key, and Organization ID

## Configuration

1. **Copy the example variables file:**
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

2. **Edit `terraform.tfvars` with your values:**
   ```hcl
   # GCP Configuration
   gcp_project_id = "your-gcp-project-id"
   gcp_region     = "us-central1"
   gcp_zone       = "us-central1-a"
   
   # MongoDB Atlas Configuration
   atlas_public_key  = "your-atlas-public-key"
   atlas_private_key = "your-atlas-private-key"
   atlas_org_id      = "your-atlas-org-id"
   
   # Other configurations...
   ```

## Usage

### Using PowerShell Scripts (Recommended)

The repository includes PowerShell scripts that handle the complete workflow:

#### Apply Infrastructure
```powershell
# Plan only (review changes)
.\scripts\terraform-plan.ps1

# Apply with confirmation
.\scripts\terraform-apply.ps1

# Apply without confirmation
.\scripts\terraform-apply.ps1 -AutoApprove
```

#### Destroy Infrastructure
```powershell
# Plan destruction (review what will be destroyed)
.\scripts\terraform-plan.ps1 -Destroy

# Destroy with confirmation
.\scripts\terraform-destroy.ps1

# Destroy without confirmation (dangerous!)
.\scripts\terraform-destroy.ps1 -AutoApprove
```

### Using Terraform Directly

If you prefer using Terraform commands directly:

```bash
# Initialize
terraform init

# Plan
terraform plan -var-file="terraform.tfvars"

# Apply
terraform apply -var-file="terraform.tfvars"

# Destroy
terraform destroy -var-file="terraform.tfvars"
```

## File Structure

```
terraform/
├── main.tf              # Provider configurations
├── variables.tf         # Variable definitions
├── terraform.tfvars.example  # Example variables
├── gke.tf              # GKE cluster and node pools
├── networking.tf       # VPC, Router, NAT, Firewall rules
├── mongodb.tf          # MongoDB Atlas resources
├── kubernetes.tf       # Kubernetes resources (namespace, secrets)
├── outputs.tf          # Output values
└── README.md          # This file
```

## Outputs

After successful deployment, Terraform will output important information:

- **Cluster connection command**: Command to configure kubectl
- **MongoDB connection string**: For application configuration
- **NAT IP address**: For firewall/access list configuration
- **Namespace information**: For Kubernetes deployments

## Post-Deployment

1. **Configure kubectl:**
   ```bash
   # Use the output command or:
   gcloud container clusters get-credentials clubapp-staging-cluster --zone us-central1-a
   ```

2. **Verify cluster access:**
   ```bash
   kubectl get nodes
   kubectl get namespaces
   ```

3. **Deploy your application:**
   ```bash
   kubectl apply -f ../k8s/
   ```

4. **Check application status:**
   ```bash
   kubectl get all -n clubapp-staging
   ```

## Important Notes

### Security Considerations

- **Terraform State**: Contains sensitive information. Store securely and consider using remote state.
- **Variables File**: Contains API keys and passwords. Never commit to version control.
- **MongoDB Atlas**: Database user password is auto-generated and stored in Terraform state.

### Cost Management

- **GKE Cluster**: Uses e2-micro instances to minimize costs
- **MongoDB Atlas**: Uses M10 tier (not free tier) with 20GB storage
- **Cloud NAT**: Charges for data processing and static IP

### Networking

- **VPC-Native**: Cluster uses VPC-native networking for better integration
- **Private Nodes**: Nodes don't have external IPs, use Cloud NAT for egress
- **Firewall Rules**: Minimal rules for GKE webhook and health check access

## Troubleshooting

### Common Issues

1. **Authentication Errors**
   ```bash
   gcloud auth login
   gcloud config set project your-project-id
   ```

2. **API Not Enabled**
   ```bash
   gcloud services enable container.googleapis.com
   gcloud services enable compute.googleapis.com
   ```

3. **Quota Exceeded**
   - Check GCP quotas in the Console
   - Request quota increases if needed

4. **MongoDB Atlas Issues**
   - Verify API keys have correct permissions
   - Check organization ID is correct
   - Ensure billing is set up in Atlas

### Cleanup

If you encounter issues and need to clean up manually:

1. **GCP Resources:**
   - Delete GKE cluster in Console
   - Delete Cloud NAT and Router
   - Release static IP addresses

2. **MongoDB Atlas:**
   - Delete cluster in Atlas Console
   - Remove project if desired

3. **Terraform State:**
   ```bash
   terraform state list
   terraform state rm <resource_name>  # Remove problematic resources
   ```

## Migration from PowerShell Scripts

If you're migrating from the existing PowerShell scripts:

1. **Backup existing resources** (if any)
2. **Import existing resources** into Terraform state (if desired)
3. **Run terraform plan** to see what will be created/changed
4. **Apply gradually** or destroy and recreate

The Terraform configuration is designed to create the same infrastructure as the PowerShell scripts but with better state management and reproducibility.
