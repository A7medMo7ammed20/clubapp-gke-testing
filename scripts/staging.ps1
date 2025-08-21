<# 
ClubApp — Staging Bootstrap (Windows PowerShell) — resilient version
- Uses Atlas region codes (maps from GCP strings if needed)
- Checks cluster existence via `atlas clusters list` (no try/catch on native exe)
- Creates DB user + password, writes .app.env.staging
- Resolves Cloud NAT URLs to real IPs before adding to Atlas
- Applies K8s namespace/labels, Secret, Deployment, Service, HPA, NetworkPolicy

NOTE: RabbitMQ deployment has been separated to scripts/rabbitmq.ps1
      Use -DeployRabbitMQ parameter to automatically deploy RabbitMQ after staging setup
#>

param(
  [switch]$DeployRabbitMQ = $false  # Optional: Deploy RabbitMQ after staging setup
)

$ErrorActionPreference = "Stop"

function Read-Dotenv($path) {
  if (!(Test-Path $path)) { return @{} }
  $pairs = @{}
  Get-Content $path | ForEach-Object {
    $line = $_.Trim()
    if ($line -eq "" -or $line.StartsWith("#")) { return }
    $idx = $line.IndexOf("="); if ($idx -lt 0) { return }
    $key = $line.Substring(0,$idx).Trim()
    $val = $line.Substring($idx+1).Trim()
    if (($val.StartsWith('"') -and $val.EndsWith('"')) -or ($val.StartsWith("'") -and $val.EndsWith("'"))) {
      $val = $val.Substring(1, $val.Length-2)
    }
    $pairs[$key] = $val
  }
  return $pairs
}

function Write-DotenvLine($path, $key, $value) {
  $lines = @(); if (Test-Path $path) { $lines = Get-Content $path }
  $found = $false
  for ($i=0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match "^\s*$key\s*=") { $lines[$i] = "$key=$value"; $found = $true; break }
  }
  if (-not $found) { $lines += "$key=$value" }
  Set-Content -Path $path -Value $lines
}

function Get-AtlasRegionCode([string]$gcpOrAtlasRegion) {
  $map = @{
    "us-central1" = "CENTRAL_US"
    "us-east4"    = "US_EAST_4"
    "us-east5"    = "US_EAST_5"
    "us-west1"    = "WESTERN_US"
    "europe-west1"= "WESTERN_EUROPE"
    "europe-west2"= "UK_SOUTH"
    "asia-south1" = "MUMBAI"
    "asia-east1"  = "TOKYO"
    "asia-southeast1" = "SINGAPORE"
  }
  if ($map.ContainsKey($gcpOrAtlasRegion)) { return $map[$gcpOrAtlasRegion] }
  return $gcpOrAtlasRegion
}

function Try-GetCredentials($name, $loc) {
  try { & gcloud container clusters get-credentials $name --region $loc | Out-Null; return $true } catch {
    try { & gcloud container clusters get-credentials $name --zone $loc | Out-Null; return $true } catch { return $false }
  }
}

function Try-DescribeCluster($name, $loc) {
  $res = @{ ok=$false; json=$null; scope="none" }
  $txt = & gcloud container clusters describe $name --region $loc --format=json 2>$null
  if ($LASTEXITCODE -eq 0 -and $txt) { $res.ok=$true; $res.json=$txt|ConvertFrom-Json; $res.scope="region"; return $res }
  $txt = & gcloud container clusters describe $name --zone $loc --format=json 2>$null
  if ($LASTEXITCODE -eq 0 -and $txt) { $res.ok=$true; $res.json=$txt|ConvertFrom-Json; $res.scope="zone"; return $res }
  return $res
}

# ---------- Load envs ----------
$root = (Get-Item -Path ".").FullName
$infraEnvPath = Join-Path $root ".env.staging"
$appEnvPath   = Join-Path $root ".app.env.staging"
if (!(Test-Path $infraEnvPath)) { throw ".env.staging not found." }
$INFRA = Read-Dotenv $infraEnvPath
  
$GCP_PROJECT_ID       = $INFRA["GCP_PROJECT_ID"]
if ([string]::IsNullOrEmpty($GCP_PROJECT_ID)) { $GCP_PROJECT_ID = "clubapp-staging-portal" }
$GKE_CLUSTER_NAME     = $INFRA["GKE_CLUSTER_NAME"]
if ([string]::IsNullOrEmpty($GKE_CLUSTER_NAME)) { $GKE_CLUSTER_NAME = "clubapp-staging-cluster" }
$defaultGKE_LOCATION_inner = $INFRA["GKE_ZONE"]
if ([string]::IsNullOrEmpty($defaultGKE_LOCATION_inner)) { $defaultGKE_LOCATION_inner = "us-central1-a" }
$GKE_LOCATION         = $INFRA["GKE_LOCATION"]
if ([string]::IsNullOrEmpty($GKE_LOCATION)) { $GKE_LOCATION = $defaultGKE_LOCATION_inner }
$ATLAS_PROJECT_NAME   = $INFRA["ATLAS_PROJECT_NAME"]
if ([string]::IsNullOrEmpty($ATLAS_PROJECT_NAME)) { $ATLAS_PROJECT_NAME = "clubapp-staging" }
$MONGODB_CLUSTER_NAME = $INFRA["MONGODB_CLUSTER_NAME"]
if ([string]::IsNullOrEmpty($MONGODB_CLUSTER_NAME)) { $MONGODB_CLUSTER_NAME = "clubapp-atlas-staging" }
$ATLAS_REGION_RAW     = $INFRA["ATLAS_REGION"]
if ([string]::IsNullOrEmpty($ATLAS_REGION_RAW)) { $ATLAS_REGION_RAW = "us-central1" }
$ATLAS_REGION         = Get-AtlasRegionCode $ATLAS_REGION_RAW
$K8S_NAMESPACE        = $INFRA["K8S_NAMESPACE"]
if ([string]::IsNullOrEmpty($K8S_NAMESPACE)) { $K8S_NAMESPACE = "clubapp-staging" }
$DB_NAME              = $INFRA["DB_NAME"]
if ([string]::IsNullOrEmpty($DB_NAME)) { $DB_NAME = "clubapp_staging" }
$DB_USERNAME          = $INFRA["DB_USERNAME"]
if ([string]::IsNullOrEmpty($DB_USERNAME)) { $DB_USERNAME = "clubapp-staging-user" }
$NAT_ROUTER           = $INFRA["NAT_ROUTER"]
if ([string]::IsNullOrEmpty($NAT_ROUTER)) { $NAT_ROUTER = "" }
$NAT_NAME             = $INFRA["NAT_NAME"]
if ([string]::IsNullOrEmpty($NAT_NAME)) { $NAT_NAME = "" }
$NAT_REGION           = $INFRA["NAT_REGION"]
if ([string]::IsNullOrEmpty($NAT_REGION)) { $NAT_REGION = "us-central1" }

Write-Host "==> GCP project: $GCP_PROJECT_ID"
Write-Host "==> GKE cluster: $GKE_CLUSTER_NAME ($GKE_LOCATION)"
Write-Host "==> Atlas project/cluster: $ATLAS_PROJECT_NAME / $MONGODB_CLUSTER_NAME ($ATLAS_REGION)"
Write-Host "==> Namespace: $K8S_NAMESPACE`n"

& gcloud config set project $GCP_PROJECT_ID | Out-Null

# ---------- GKE network info (optional) ----------
$GKE_OK = Try-GetCredentials -name $GKE_CLUSTER_NAME -loc $GKE_LOCATION
$CLUSTER_CIDR=""; $SERVICES_CIDR=""; $NAT_IPS=@()
if ($GKE_OK) {
  Write-Host "Fetching GKE CIDRs ..."
  $desc = Try-DescribeCluster -name $GKE_CLUSTER_NAME -loc $GKE_LOCATION
  if ($desc.ok) {
    $CLUSTER_CIDR  = $desc.json.clusterIpv4Cidr
    $SERVICES_CIDR = $desc.json.servicesIpv4Cidr
    Write-Host "  Cluster CIDR : $CLUSTER_CIDR"
    Write-Host "  Services CIDR: $SERVICES_CIDR"
  }

  if ($NAT_NAME -and $NAT_ROUTER) {
    try {
      $natJson = & gcloud compute routers nats describe $NAT_NAME --router=$NAT_ROUTER --region=$NAT_REGION --format=json | ConvertFrom-Json
      foreach ($url in $natJson.natIps) {
        $name = ($url -split "/addresses/")[-1]
        $addr = & gcloud compute addresses describe $name --region=$NAT_REGION --format="value(address)"
        if ($addr) { $NAT_IPS += $addr }
      }
      if ($NAT_IPS.Count -gt 0) { Write-Host "  NAT IPs      : $($NAT_IPS -join ', ')" } else { Write-Host "  NAT IPs      : none" }
    } catch { Write-Host "  NAT lookup skipped or not found (ok for public egress)" }
  } else {
    Write-Host "  NAT lookup not configured (ok for public egress)"
  }
} else {
  Write-Warning "Could not reach GKE (project/cluster/location). Will still build Atlas, then you can rerun to apply K8s."
}

# ---------- Atlas project ----------
Write-Host "`nEnsuring Atlas project exists ..."
$projList = & atlas projects list --output json | ConvertFrom-Json
# Some atlas versions return an array, some return {results=[...]}; handle both.
$projItems = if ($projList.results) { $projList.results } else { $projList }
$project  = @($projItems | Where-Object { $_.name -eq $ATLAS_PROJECT_NAME })[0]
if (-not $project) { $project = & atlas projects create $ATLAS_PROJECT_NAME --output json | ConvertFrom-Json }
$ATLAS_PROJECT_ID = $project.id
Write-Host "  ATLAS_PROJECT_ID: $ATLAS_PROJECT_ID"

# ---------- Atlas cluster (create if missing) ----------
Write-Host "Ensuring Atlas cluster exists (M10 autoscaling) ..."
$clusters = & atlas clusters list --projectId $ATLAS_PROJECT_ID --output json | ConvertFrom-Json
$items = if ($clusters.results) { $clusters.results } else { $clusters }
$exists = @($items | Where-Object { $_.name -eq $MONGODB_CLUSTER_NAME }).Count -gt 0
if (-not $exists) {
  & atlas clusters create $MONGODB_CLUSTER_NAME `
    --provider GCP `
    --region $ATLAS_REGION `
    --tier M10 `
    --diskSizeGB 20 `
    --members 3 `
    --mdbVersion 8.0 `
    --backup `
    --projectId $ATLAS_PROJECT_ID
}
& atlas clusters watch $MONGODB_CLUSTER_NAME --projectId $ATLAS_PROJECT_ID

# ---------- Access lists ----------
Write-Host "Configuring Atlas access lists ..."
if ($CLUSTER_CIDR)  { try { & atlas accessLists create $CLUSTER_CIDR --type cidrBlock --comment "GKE Cluster CIDR (staging)" --projectId $ATLAS_PROJECT_ID | Out-Null } catch {} }
if ($SERVICES_CIDR) { try { & atlas accessLists create $SERVICES_CIDR --type cidrBlock --comment "GKE Services CIDR (staging)" --projectId $ATLAS_PROJECT_ID | Out-Null } catch {} }
foreach ($ip in $NAT_IPS) { try { & atlas accessLists create "$ip/32" --type ipAddress --comment "GKE NAT (staging)" --projectId $ATLAS_PROJECT_ID | Out-Null } catch {} }

# ---------- DB user + URI ----------
if (!(Test-Path $appEnvPath)) { New-Item -ItemType File -Path $appEnvPath | Out-Null }
$appENV = Read-Dotenv $appEnvPath
$MONGODB_PASSWORD = $appENV["MONGODB_PASSWORD"]
if ([string]::IsNullOrEmpty($MONGODB_PASSWORD)) { $MONGODB_PASSWORD = "" }
if ([string]::IsNullOrEmpty($MONGODB_PASSWORD)) {
  $bytes = New-Object byte[] 24
  [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
  $MONGODB_PASSWORD = [Convert]::ToBase64String($bytes) -replace '[^a-zA-Z0-9]',''
  $MONGODB_PASSWORD = $MONGODB_PASSWORD.Substring(0,24)
}

# idempotent create (ignore if exists)
try {
  & atlas dbusers create --username $DB_USERNAME --password $MONGODB_PASSWORD --role readWriteAnyDatabase --projectId $ATLAS_PROJECT_ID | Out-Null
} catch {}

$conn = & atlas clusters connectionStrings describe $MONGODB_CLUSTER_NAME --projectId $ATLAS_PROJECT_ID --type standard --output json | ConvertFrom-Json
$SRV = $conn.standardSrv
$encPwd = [System.Uri]::EscapeDataString($MONGODB_PASSWORD)
$uri = $SRV -replace "<password>", $encPwd
$uri = $uri -replace "mongodb\.net/[^?]*", ("mongodb.net/{0}" -f $DB_NAME)

Write-DotenvLine $appEnvPath "NODE_ENV" "staging"
Write-DotenvLine $appEnvPath "PORT" "3000"
Write-DotenvLine $appEnvPath "MONGODB_URI" $uri
Write-DotenvLine $appEnvPath "MONGODB_DB_NAME" $DB_NAME
Write-DotenvLine $appEnvPath "MONGODB_USERNAME" $DB_USERNAME
Write-DotenvLine $appEnvPath "MONGODB_PASSWORD" $MONGODB_PASSWORD
Write-Host "  Wrote/updated .app.env.staging"
Write-Host "  MONGODB_URI => $uri"

# ---------- Kubernetes apply ----------
if ($GKE_OK) {
  kubectl get ns $K8S_NAMESPACE 1>$null 2>$null; if ($LASTEXITCODE -ne 0) { kubectl create namespace $K8S_NAMESPACE | Out-Null }
  kubectl label ns $K8S_NAMESPACE pod-security.kubernetes.io/enforce=baseline --overwrite | Out-Null
  kubectl label ns $K8S_NAMESPACE pod-security.kubernetes.io/audit=restricted --overwrite | Out-Null

  # ---------- Create ConfigMaps ----------
  Write-Host "`nCreating ConfigMaps..."
  
  # MongoDB ConfigMap
  $mongoConfigYaml = @"
apiVersion: v1
kind: ConfigMap
metadata:
  name: mongodb-config
  namespace: $K8S_NAMESPACE
data:
  MONGODB_DB_NAME: "$DB_NAME"
  MONGODB_HOST: "mongodb"
  MONGODB_PORT: "27017"
"@
  $mongoConfigYaml | kubectl apply -f -

  # ---------- RabbitMQ Setup (Delegated) ----------
  Write-Host "`n🐰 Setting up RabbitMQ via dedicated script..." -ForegroundColor Cyan
  
  # Add basic RabbitMQ connection info to app environment
  # (The rabbitmq.ps1 script will handle credential generation and deployment)
  Write-DotenvLine $appEnvPath "RABBITMQ_HOST" "rabbitmq.${K8S_NAMESPACE}.svc.cluster.local"
  Write-DotenvLine $appEnvPath "RABBITMQ_PORT" "5672"
  Write-DotenvLine $appEnvPath "RABBITMQ_MANAGEMENT_PORT" "15672"

  # ---------- Create Secrets ----------
  Write-Host "Creating Secrets..."

  # MongoDB Credentials Secret
  $mongoSecretYaml = @"
apiVersion: v1
kind: Secret
metadata:
  name: mongodb-credentials
  namespace: $K8S_NAMESPACE
type: Opaque
data:
  MONGODB_USERNAME: $([Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($DB_USERNAME)))
  MONGODB_PASSWORD: $([Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($MONGODB_PASSWORD)))
  MONGODB_URI: $([Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($uri)))
"@
  $mongoSecretYaml | kubectl apply -f -

  Write-Host "  Created MongoDB ConfigMap and Secret"

  # Deploy main application
  kubectl -n $K8S_NAMESPACE apply -f k8s/deployment.yaml
  kubectl -n $K8S_NAMESPACE apply -f k8s/service.yaml
  kubectl -n $K8S_NAMESPACE apply -f k8s/hpa.yaml
  kubectl -n $K8S_NAMESPACE apply -f k8s/networkpolicy-egress-basic.yaml

  # ---------- RabbitMQ (Conditionally Deploy) ----------
  if ($DeployRabbitMQ) {
    Write-Host "`n🐰 Deploying RabbitMQ automatically..." -ForegroundColor Cyan
    $rabbitMqScriptPath = Join-Path $root "scripts\rabbitmq.ps1"
    if (Test-Path $rabbitMqScriptPath) {
      & $rabbitMqScriptPath -Namespace $K8S_NAMESPACE
    } else {
      Write-Warning "RabbitMQ deployment script not found at: $rabbitMqScriptPath"
    }
  } else {
    Write-Host "`nℹ️ Skipping RabbitMQ deployment in staging.ps1. Use scripts/rabbitmq.ps1 to manage RabbitMQ." -ForegroundColor Yellow
    Write-Host "   Example: ./scripts/rabbitmq.ps1 -Namespace '$K8S_NAMESPACE'" -ForegroundColor DarkGray
  }
} else {
  Write-Warning "Skipped Kubernetes apply (couldn't reach GKE). Re-run after fixing GKE project/cluster/location."
}

Write-Host "`n✅ Done."
