# ClubApp Staging Infrastructure - Terraform Plan Script
# This script creates and displays a Terraform execution plan

param(
    [string]$VarFile = "terraform.tfvars",
    [switch]$Destroy,
    [string]$Out = $null
)

$ErrorActionPreference = "Stop"

# Change to terraform directory
$terraformDir = Join-Path $PSScriptRoot ".." "terraform"
Set-Location $terraformDir

if ($Destroy) {
    Write-Host "📋 ClubApp Staging Infrastructure - Terraform Destroy Plan" -ForegroundColor Yellow
    Write-Host "=========================================================" -ForegroundColor Yellow
} else {
    Write-Host "📋 ClubApp Staging Infrastructure - Terraform Plan" -ForegroundColor Cyan
    Write-Host "=================================================" -ForegroundColor Cyan
}

# Check if terraform.tfvars exists
$varFilePath = Join-Path $terraformDir $VarFile
if (!(Test-Path $varFilePath)) {
    Write-Error "❌ Variable file '$VarFile' not found. Please copy terraform.tfvars.example to terraform.tfvars and configure your values."
    exit 1
}

# Verify Terraform is installed
try {
    $terraformVersion = & terraform version
    Write-Host "✅ Terraform found: $($terraformVersion[0])" -ForegroundColor Green
} catch {
    Write-Error "❌ Terraform not found. Please install Terraform first."
    exit 1
}

# Initialize Terraform
Write-Host "📦 Initializing Terraform..." -ForegroundColor Yellow
try {
    & terraform init
    if ($LASTEXITCODE -ne 0) { throw "Terraform init failed" }
    Write-Host "✅ Terraform initialized successfully" -ForegroundColor Green
} catch {
    Write-Error "❌ Failed to initialize Terraform: $_"
    exit 1
}

# Validate configuration
Write-Host "🔍 Validating Terraform configuration..." -ForegroundColor Yellow
try {
    & terraform validate
    if ($LASTEXITCODE -ne 0) { throw "Terraform validation failed" }
    Write-Host "✅ Terraform configuration is valid" -ForegroundColor Green
} catch {
    Write-Error "❌ Terraform validation failed: $_"
    exit 1
}

# Create plan
Write-Host "📋 Creating execution plan..." -ForegroundColor Yellow
try {
    $planArgs = @("-var-file=$VarFile")
    
    if ($Destroy) {
        $planArgs += "-destroy"
        if (-not $Out) { $Out = "destroy.tfplan" }
    } else {
        if (-not $Out) { $Out = "tfplan" }
    }
    
    if ($Out) {
        $planArgs += "-out=$Out"
    }
    
    & terraform plan @planArgs
    
    if ($LASTEXITCODE -ne 0) { 
        throw "Terraform plan failed" 
    }
    
    Write-Host "✅ Plan created successfully" -ForegroundColor Green
    
    if ($Out) {
        Write-Host "📁 Plan saved to: $Out" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "To apply this plan, run:" -ForegroundColor Yellow
        Write-Host "  terraform apply $Out" -ForegroundColor White
        Write-Host ""
        Write-Host "Or use the PowerShell scripts:" -ForegroundColor Yellow
        if ($Destroy) {
            Write-Host "  .\scripts\terraform-destroy.ps1 -AutoApprove" -ForegroundColor White
        } else {
            Write-Host "  .\scripts\terraform-apply.ps1 -AutoApprove" -ForegroundColor White
        }
    }
    
} catch {
    Write-Error "❌ Failed to create plan: $_"
    exit 1
}

Write-Host ""
Write-Host "📊 Plan Summary:" -ForegroundColor Cyan
Write-Host "===============" -ForegroundColor Cyan

# Try to get plan summary (Terraform 1.1+)
try {
    if ($Out -and (Test-Path $Out)) {
        & terraform show -json $Out | ConvertFrom-Json | ForEach-Object {
            $changes = $_.planned_values.root_module.resources
            if ($changes) {
                Write-Host "📈 Resources planned: $($changes.Count)" -ForegroundColor White
            }
        }
    }
} catch {
    Write-Host "📈 Plan details shown above" -ForegroundColor White
}

Write-Host ""
if ($Destroy) {
    Write-Host "⚠️  This plan will DESTROY infrastructure. Review carefully!" -ForegroundColor Red
} else {
    Write-Host "✅ Review the plan above before applying changes." -ForegroundColor Green
}
