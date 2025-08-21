# Manual Provider Download Script for Regions with Registry Restrictions
param(
    [string]$TerraformDir = "terraform"
)

$ErrorActionPreference = "Stop"

Write-Host "Downloading Terraform Providers Manually" -ForegroundColor Yellow
Write-Host "==========================================" -ForegroundColor Yellow

# Provider URLs (direct from releases)
$providers = @{
    "google" = @{
        "version" = "4.84.0"
        "url" = "https://releases.hashicorp.com/terraform-provider-google/4.84.0/terraform-provider-google_4.84.0_windows_amd64.zip"
        "filename" = "terraform-provider-google_v4.84.0_x5.exe"
    }
    "kubernetes" = @{
        "version" = "2.23.0"
        "url" = "https://releases.hashicorp.com/terraform-provider-kubernetes/2.23.0/terraform-provider-kubernetes_2.23.0_windows_amd64.zip"
        "filename" = "terraform-provider-kubernetes_v2.23.0_x5.exe"
    }
    "random" = @{
        "version" = "3.4.3"
        "url" = "https://releases.hashicorp.com/terraform-provider-random/3.4.3/terraform-provider-random_3.4.3_windows_amd64.zip"
        "filename" = "terraform-provider-random_v3.4.3_x5.exe"
    }
}

# Create plugins directory
$pluginsDir = Join-Path $TerraformDir ".terraform\providers\registry.terraform.io\hashicorp"
New-Item -ItemType Directory -Path $pluginsDir -Force | Out-Null

foreach ($provider in $providers.Keys) {
    $info = $providers[$provider]
    $providerDir = Join-Path $pluginsDir "$provider\$($info.version)\windows_amd64"
    New-Item -ItemType Directory -Path $providerDir -Force | Out-Null
    
    $zipPath = Join-Path $env:TEMP "$provider.zip"
    $exePath = Join-Path $providerDir $info.filename
    
    Write-Host "Downloading $provider provider v$($info.version)..." -ForegroundColor Cyan
    
    try {
        Invoke-WebRequest -Uri $info.url -OutFile $zipPath -UseBasicParsing
        Expand-Archive -Path $zipPath -DestinationPath $providerDir -Force
        Remove-Item $zipPath -Force
        Write-Host "$provider provider installed" -ForegroundColor Green
    } catch {
        Write-Warning "Failed to download $provider provider: $_"
    }
}

# MongoDB Atlas provider (different source)
Write-Host "Note: MongoDB Atlas provider needs to be downloaded separately from GitHub releases" -ForegroundColor Yellow
Write-Host "Visit: https://github.com/mongodb/terraform-provider-mongodbatlas/releases" -ForegroundColor White

Write-Host ""
Write-Host "Manual provider installation attempted!" -ForegroundColor Green
Write-Host "Try running 'terraform init' again." -ForegroundColor Yellow
