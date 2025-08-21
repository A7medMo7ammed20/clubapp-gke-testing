# ClubApp Staging Infrastructure - Terraform Destroy Script
# This script destroys the Terraform-managed infrastructure

param(
    [switch]$AutoApprove,
    [switch]$Plan,
    [string]$VarFile = "terraform.tfvars"
)

$ErrorActionPreference = "Stop"

# Change to terraform directory
$terraformDir = Join-Path $PSScriptRoot ".." "terraform"
Set-Location $terraformDir

Write-Host "💥 ClubApp Staging Infrastructure - Terraform Destroy" -ForegroundColor Red
Write-Host "===================================================" -ForegroundColor Red

# Warning message
Write-Host ""
Write-Warning "⚠️  WARNING: This will PERMANENTLY DESTROY all infrastructure!"
Write-Warning "⚠️  This includes:"
Write-Warning "   - GKE Cluster and all workloads"
Write-Warning "   - MongoDB Atlas cluster and all data"
Write-Warning "   - Cloud NAT and networking resources"
Write-Warning "   - All associated resources"
Write-Host ""

if (-not $AutoApprove -and -not $Plan) {
    $confirmation = Read-Host "Are you absolutely sure you want to continue? Type 'DESTROY' to confirm"
    if ($confirmation -ne "DESTROY") {
        Write-Host "❌ Destruction cancelled." -ForegroundColor Yellow
        exit 0
    }
}

# Check if terraform.tfvars exists
$varFilePath = Join-Path $terraformDir $VarFile
if (!(Test-Path $varFilePath)) {
    Write-Error "❌ Variable file '$VarFile' not found. Please copy terraform.tfvars.example to terraform.tfvars and configure your values."
    exit 1
}

# Verify required tools
Write-Host "🔍 Checking required tools..." -ForegroundColor Yellow

try {
    $terraformVersion = & terraform version
    Write-Host "✅ Terraform found: $($terraformVersion[0])" -ForegroundColor Green
} catch {
    Write-Error "❌ Terraform not found. Please install Terraform first."
    exit 1
}

# Check if Terraform state exists
if (!(Test-Path "terraform.tfstate") -and !(Test-Path ".terraform/terraform.tfstate")) {
    Write-Warning "⚠️  No Terraform state found. Nothing to destroy."
    exit 0
}

# Initialize Terraform (in case of version updates)
Write-Host "📦 Initializing Terraform..." -ForegroundColor Yellow
try {
    & terraform init
    if ($LASTEXITCODE -ne 0) { throw "Terraform init failed" }
    Write-Host "✅ Terraform initialized successfully" -ForegroundColor Green
} catch {
    Write-Error "❌ Failed to initialize Terraform: $_"
    exit 1
}

# Show current state
Write-Host "📊 Current infrastructure state:" -ForegroundColor Yellow
try {
    & terraform show -no-color | Select-Object -First 20
    Write-Host "..." -ForegroundColor Gray
} catch {
    Write-Warning "⚠️  Could not display current state."
}

# Create destroy plan
Write-Host "📋 Creating destruction plan..." -ForegroundColor Yellow
try {
    if ($Plan) {
        & terraform plan -destroy -var-file="$VarFile" -out="destroy.tfplan"
        Write-Host "✅ Destruction plan created successfully. Review the plan above." -ForegroundColor Green
        Write-Host "To apply this destruction plan, run: terraform apply destroy.tfplan" -ForegroundColor Yellow
        exit 0
    } else {
        & terraform plan -destroy -var-file="$VarFile" -out="destroy.tfplan"
        if ($LASTEXITCODE -ne 0) { throw "Terraform destroy plan failed" }
        Write-Host "✅ Destruction plan created successfully" -ForegroundColor Green
    }
} catch {
    Write-Error "❌ Failed to create destruction plan: $_"
    exit 1
}

# Pre-destruction cleanup (optional)
Write-Host "🧹 Performing pre-destruction cleanup..." -ForegroundColor Yellow

# Try to drain nodes gracefully
try {
    $kubectlCommand = & terraform output -raw kubectl_connection_command 2>$null
    if ($kubectlCommand) {
        Invoke-Expression $kubectlCommand
        $namespace = & terraform output -raw kubernetes_namespace 2>$null
        if ($namespace) {
            Write-Host "  Deleting Kubernetes resources in namespace: $namespace" -ForegroundColor Gray
            & kubectl delete all --all -n $namespace --timeout=60s --ignore-not-found=true 2>$null
            & kubectl delete namespace $namespace --timeout=60s --ignore-not-found=true 2>$null
        }
    }
} catch {
    Write-Host "  Kubernetes cleanup skipped (cluster may not be accessible)" -ForegroundColor Gray
}

# Apply destruction
if ($AutoApprove) {
    Write-Host "💥 Destroying infrastructure (auto-approved)..." -ForegroundColor Red
    try {
        & terraform apply -auto-approve "destroy.tfplan"
        if ($LASTEXITCODE -ne 0) { throw "Terraform destroy failed" }
        Write-Host "✅ Infrastructure destroyed successfully!" -ForegroundColor Green
    } catch {
        Write-Error "❌ Failed to destroy infrastructure: $_"
        Write-Host "You may need to manually clean up remaining resources." -ForegroundColor Yellow
        exit 1
    }
} else {
    Write-Host "💥 Destroying infrastructure..." -ForegroundColor Red
    Write-Host "Review the destruction plan above and type 'yes' to proceed." -ForegroundColor Yellow
    try {
        & terraform apply "destroy.tfplan"
        if ($LASTEXITCODE -ne 0) { throw "Terraform destroy failed" }
        Write-Host "✅ Infrastructure destroyed successfully!" -ForegroundColor Green
    } catch {
        Write-Error "❌ Failed to destroy infrastructure: $_"
        Write-Host "You may need to manually clean up remaining resources." -ForegroundColor Yellow
        exit 1
    }
}

# Post-destruction cleanup
Write-Host "🧹 Performing post-destruction cleanup..." -ForegroundColor Yellow

# Remove local files
$filesToClean = @(
    ".app.env.staging",
    "terraform.tfstate.backup",
    "destroy.tfplan"
)

foreach ($file in $filesToClean) {
    $fullPath = Join-Path $PSScriptRoot ".." $file
    if (Test-Path $fullPath) {
        Remove-Item $fullPath -Force
        Write-Host "  Removed: $file" -ForegroundColor Gray
    }
}

# Clean up kubectl context
try {
    $clusterName = "clubapp-staging-cluster"  # Default cluster name
    $contextName = & kubectl config get-contexts -o name | Where-Object { $_ -like "*$clusterName*" } | Select-Object -First 1
    if ($contextName) {
        & kubectl config delete-context $contextName 2>$null
        Write-Host "  Removed kubectl context: $contextName" -ForegroundColor Gray
    }
} catch {
    Write-Host "  kubectl context cleanup skipped" -ForegroundColor Gray
}

Write-Host ""
Write-Host "🎯 Infrastructure destruction completed!" -ForegroundColor Green
Write-Host "===================================" -ForegroundColor Green
Write-Host "Cleanup summary:" -ForegroundColor Yellow
Write-Host "✅ All Terraform-managed resources destroyed" -ForegroundColor White
Write-Host "✅ Local state files cleaned up" -ForegroundColor White
Write-Host "✅ kubectl context removed" -ForegroundColor White
Write-Host ""
Write-Host "Note: Please verify in GCP Console and MongoDB Atlas that all resources have been removed." -ForegroundColor Yellow
