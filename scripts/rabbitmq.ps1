param(
  [string]$Namespace = "clubapp-staging",
  [string]$SvcName   = "rabbitmq",
  [string]$User      = "rmq_admin"
)

$ErrorActionPreference = "Stop"
$root = (Get-Item -Path ".").FullName
$appEnv = Join-Path $root ".app.env.staging"

Write-Host "🐰 Setting up RabbitMQ with production-ready configuration...`n" -ForegroundColor Cyan

# 1) make sure namespace exists
if (-not (kubectl get ns $Namespace --ignore-not-found | Out-String)) {
  Write-Host "📦 Creating namespace: $Namespace"
  kubectl create namespace $Namespace | Out-Null
}
kubectl label ns $Namespace pod-security.kubernetes.io/enforce=baseline --overwrite | Out-Null
kubectl label ns $Namespace pod-security.kubernetes.io/audit=restricted --overwrite | Out-Null

# 2) generate strong credentials
Write-Host "🔐 Generating secure credentials..."
$bytes = New-Object byte[] 24
[Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
$Pwd = ([Convert]::ToBase64String($bytes) -replace '[^a-zA-Z0-9]','').Substring(0,24)

# Generate Erlang cookie for clustering
$cookieBytes = New-Object byte[] 32
[Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($cookieBytes)
$ErlangCookie = ([Convert]::ToBase64String($cookieBytes) -replace '[^a-zA-Z0-9]','').Substring(0,32)

# Enhanced Secret with Erlang cookie
kubectl -n $Namespace create secret generic rabbitmq-admin `
  --from-literal=username=$User `
  --from-literal=password=$Pwd `
  --from-literal=erlang_cookie=$ErlangCookie `
  --dry-run=client -o yaml | kubectl apply -f -

# 3) apply configurations in correct order
Write-Host "📋 Applying ConfigMaps..."
kubectl -n $Namespace apply -f k8s/rabbitmq/configmap.yaml
kubectl -n $Namespace apply -f k8s/rabbitmq/advanced-config.yaml

Write-Host "💾 Creating persistent storage..."
kubectl -n $Namespace apply -f k8s/rabbitmq/pvc.yaml

Write-Host "🚀 Deploying RabbitMQ..."
kubectl -n $Namespace apply -f k8s/rabbitmq/deployment.yaml

Write-Host "🌐 Creating service and network policies..."
kubectl -n $Namespace apply -f k8s/rabbitmq/service.yaml
kubectl -n $Namespace apply -f k8s/rabbitmq/networkpolicy.yaml

Write-Host "⏳ Waiting for RabbitMQ to be ready..."
kubectl -n $Namespace wait --for=condition=available deployment/rabbitmq --timeout=300s

# 4) compute URI and write to .app.env.staging (then your existing app-env Secret picks it up)
$HostFqdn = "$SvcName.$Namespace.svc.cluster.local"
$Uri = "amqp://$User:`"$Pwd`"@$HostFqdn:5672"
if (!(Test-Path $appEnv)) { New-Item -ItemType File -Path $appEnv | Out-Null }

# replace-or-append helpers
function Upsert-Line([string]$path,[string]$key,[string]$val) {
  $lines = @(); if (Test-Path $path) { $lines = Get-Content $path }
  $found = $false
  for ($i=0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match "^\s*$key\s*=") { $lines[$i] = "$key=$val"; $found = $true; break }
  }
  if (-not $found) { $lines += "$key=$val" }
  Set-Content -Path $path -Value $lines
}
Upsert-Line $appEnv "RABBITMQ_URI" $Uri
Upsert-Line $appEnv "RABBITMQ_HOST" $HostFqdn
Upsert-Line $appEnv "RABBITMQ_USERNAME" $User
Upsert-Line $appEnv "RABBITMQ_PASSWORD" $Pwd

Write-Host "`n✅ RabbitMQ deployment completed successfully!`n" -ForegroundColor Green

Write-Host "📊 Connection Information:" -ForegroundColor Yellow
Write-Host "  URI: $Uri" -ForegroundColor White
Write-Host "  Host: $HostFqdn" -ForegroundColor White
Write-Host "  Username: $User" -ForegroundColor White
Write-Host "  Management UI (internal): http://$HostFqdn:15672" -ForegroundColor White
Write-Host "  Prometheus metrics: http://$HostFqdn:15692/metrics" -ForegroundColor White

Write-Host "`n🔧 Quick Commands:" -ForegroundColor Yellow
Write-Host "  Update app secret: kubectl -n $Namespace create secret generic app-env --from-env-file=.app.env.staging --dry-run=client -o yaml | kubectl apply -f -" -ForegroundColor Gray
Write-Host "  Access management UI: kubectl -n $Namespace port-forward svc/rabbitmq 15672:15672" -ForegroundColor Gray
Write-Host "  View logs: kubectl -n $Namespace logs -l app=rabbitmq -f" -ForegroundColor Gray
Write-Host "  Check status: kubectl -n $Namespace get pods -l app=rabbitmq" -ForegroundColor Gray

Write-Host "`n📈 Features enabled:" -ForegroundColor Yellow
Write-Host "  ✓ Persistent storage (10Gi)" -ForegroundColor Green
Write-Host "  ✓ Enhanced security with NetworkPolicies" -ForegroundColor Green
Write-Host "  ✓ Prometheus metrics integration" -ForegroundColor Green
Write-Host "  ✓ Production-ready health checks" -ForegroundColor Green
Write-Host "  ✓ Pre-configured queues and exchanges" -ForegroundColor Green
Write-Host "  ✓ Memory and resource limits" -ForegroundColor Green
