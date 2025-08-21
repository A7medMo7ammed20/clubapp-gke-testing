# ClubApp Staging Infrastructure - Terraform Apply Script
# This script applies the Terraform configuration to create/update infrastructure

param(
    [switch]$AutoApprove,
    [switch]$Plan,
    [string]$VarFile = "terraform.tfvars"
)

$ErrorActionPreference = "Stop"

# Change to terraform directory
$terraformDir = Join-Path $PSScriptRoot ".." "terraform"
Set-Location $terraformDir

Write-Host "🚀 ClubApp Staging Infrastructure - Terraform Apply" -ForegroundColor Green
Write-Host "=================================================" -ForegroundColor Green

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

try {
    $gcloudVersion = & gcloud version --format="value(Google Cloud SDK)"
    Write-Host "✅ Google Cloud SDK found: $gcloudVersion" -ForegroundColor Green
} catch {
    Write-Error "❌ Google Cloud SDK not found. Please install gcloud CLI first."
    exit 1
}

try {
    $atlasVersion = & atlas --version
    Write-Host "✅ MongoDB Atlas CLI found: $atlasVersion" -ForegroundColor Green
} catch {
    Write-Warning "⚠️  MongoDB Atlas CLI not found. Atlas resources may fail to create."
}

# Check if user is authenticated with gcloud
Write-Host "🔐 Checking Google Cloud authentication..." -ForegroundColor Yellow
try {
    $currentAccount = & gcloud auth list --filter=status:ACTIVE --format="value(account)" | Select-Object -First 1
    if ($currentAccount) {
        Write-Host "✅ Authenticated as: $currentAccount" -ForegroundColor Green
    } else {
        Write-Warning "⚠️  No active Google Cloud authentication found."
        Write-Host "Please run: gcloud auth login" -ForegroundColor Yellow
        exit 1
    }
} catch {
    Write-Warning "⚠️  Could not verify Google Cloud authentication."
}

# Initialize Terraform
Write-Host "📦 Initializing Terraform..." -ForegroundColor Yellow
try {
    & terraform init -upgrade
    if ($LASTEXITCODE -ne 0) { throw "Terraform init failed" }
    Write-Host "✅ Terraform initialized successfully" -ForegroundColor Green
} catch {
    Write-Error "❌ Failed to initialize Terraform: $_"
    exit 1
}

# Validate Terraform configuration
Write-Host "🔍 Validating Terraform configuration..." -ForegroundColor Yellow
try {
    & terraform validate
    if ($LASTEXITCODE -ne 0) { throw "Terraform validation failed" }
    Write-Host "✅ Terraform configuration is valid" -ForegroundColor Green
} catch {
    Write-Error "❌ Terraform validation failed: $_"
    exit 1
}

# Format check
Write-Host "📝 Checking Terraform formatting..." -ForegroundColor Yellow
$formatCheck = & terraform fmt -check -recursive
if ($LASTEXITCODE -ne 0) {
    Write-Warning "⚠️  Terraform files are not properly formatted. Running terraform fmt..."
    & terraform fmt -recursive
    Write-Host "✅ Terraform files formatted" -ForegroundColor Green
}

# Plan
Write-Host "📋 Creating Terraform execution plan..." -ForegroundColor Yellow
try {
    if ($Plan) {
        & terraform plan -var-file="$VarFile" -out="tfplan"
        Write-Host "✅ Plan created successfully. Review the plan above." -ForegroundColor Green
        Write-Host "To apply this plan, run: terraform apply tfplan" -ForegroundColor Yellow
        exit 0
    } else {
        & terraform plan -var-file="$VarFile" -out="tfplan"
        if ($LASTEXITCODE -ne 0) { throw "Terraform plan failed" }
        Write-Host "✅ Plan created successfully" -ForegroundColor Green
    }
} catch {
    Write-Error "❌ Failed to create Terraform plan: $_"
    exit 1
}

# Apply
if ($AutoApprove) {
    Write-Host "🚀 Applying Terraform configuration (auto-approved)..." -ForegroundColor Yellow
    try {
        & terraform apply -auto-approve "tfplan"
        if ($LASTEXITCODE -ne 0) { throw "Terraform apply failed" }
        Write-Host "✅ Infrastructure deployed successfully!" -ForegroundColor Green
    } catch {
        Write-Error "❌ Failed to apply Terraform configuration: $_"
        exit 1
    }
} else {
    Write-Host "🚀 Applying Terraform configuration..." -ForegroundColor Yellow
    Write-Host "Review the plan above and type 'yes' to proceed." -ForegroundColor Yellow
    try {
        & terraform apply "tfplan"
        if ($LASTEXITCODE -ne 0) { throw "Terraform apply failed" }
        Write-Host "✅ Infrastructure deployed successfully!" -ForegroundColor Green
    } catch {
        Write-Error "❌ Failed to apply Terraform configuration: $_"
        exit 1
    }
}

# Show outputs
Write-Host "📊 Infrastructure Outputs:" -ForegroundColor Yellow
& terraform output

# Configure kubectl
Write-Host "⚙️  Configuring kubectl..." -ForegroundColor Yellow
try {
    $kubectlCommand = & terraform output -raw kubectl_connection_command
    Invoke-Expression $kubectlCommand
    Write-Host "✅ kubectl configured successfully" -ForegroundColor Green
    
    # Test kubectl connection
    $nodes = & kubectl get nodes --no-headers 2>$null
    if ($nodes) {
        Write-Host "✅ kubectl connection verified - found $($nodes.Count) node(s)" -ForegroundColor Green
    }
} catch {
    Write-Warning "⚠️  Could not configure kubectl automatically. Use the command from outputs above."
}

# Create .app.env.staging file
Write-Host "📄 Creating .app.env.staging file..." -ForegroundColor Yellow
try {
    $appEnvContent = & terraform output -raw app_env_content
    $appEnvPath = Join-Path $PSScriptRoot ".." ".app.env.staging"
    Set-Content -Path $appEnvPath -Value $appEnvContent
    Write-Host "✅ Created .app.env.staging file" -ForegroundColor Green
} catch {
    Write-Warning "⚠️  Could not create .app.env.staging file automatically."
}

Write-Host ""
Write-Host "🎉 Infrastructure deployment completed successfully!" -ForegroundColor Green
Write-Host "=================================================" -ForegroundColor Green
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "1. Apply your Kubernetes manifests: kubectl apply -f k8s/" -ForegroundColor White
Write-Host "2. Check cluster status: kubectl get all -n $(& terraform output -raw kubernetes_namespace)" -ForegroundColor White
Write-Host "3. View logs: kubectl logs -n $(& terraform output -raw kubernetes_namespace) -l app=clubapp" -ForegroundColor White

# Clean up plan file
Remove-Item "tfplan" -ErrorAction SilentlyContinue
