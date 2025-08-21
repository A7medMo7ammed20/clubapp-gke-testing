param(
  [string]$Action = "test",  # "test" or "revert"
  [string]$Namespace = "clubapp-staging"
)

$ErrorActionPreference = "Stop"

Write-Host "🔧 RabbitMQ LoadBalancer Testing Script" -ForegroundColor Cyan
Write-Host "Action: $Action" -ForegroundColor Yellow

switch ($Action.ToLower()) {
  "test" {
    Write-Host "`n🚀 Deploying LoadBalancer configuration..." -ForegroundColor Green
    
    # Apply the LoadBalancer configuration
    kubectl apply -f k8s/rabbitmq/networkpolicy.yaml -n $Namespace
    kubectl apply -f k8s/rabbitmq/service.yaml -n $Namespace
    
    Write-Host "⏳ Waiting for deployment to be ready..." -ForegroundColor Yellow
    kubectl wait --for=condition=available deployment/rabbitmq -n $Namespace --timeout=300s
    
    Write-Host "⏳ Waiting for external IP (this may take 2-5 minutes)..." -ForegroundColor Yellow
    $timeout = 300
    $elapsed = 0
    $interval = 10
    
    while ($elapsed -lt $timeout) {
      $externalIP = kubectl get svc rabbitmq -n $Namespace -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>$null
      
      if ($externalIP -and $externalIP -ne "") {
        Write-Host "`n✅ External IP assigned: $externalIP" -ForegroundColor Green
        break
      }
      
      Write-Host "." -NoNewline -ForegroundColor Yellow
      Start-Sleep $interval
      $elapsed += $interval
    }
    
    if (-not $externalIP -or $externalIP -eq "") {
      Write-Warning "External IP not assigned yet. Check manually with: kubectl get svc rabbitmq -n $Namespace"
      exit 1
    }
    
    # Get credentials
    Write-Host "`n🔐 Getting RabbitMQ credentials..." -ForegroundColor Cyan
    $username = kubectl get secret rabbitmq-admin -n $Namespace -o jsonpath='{.data.username}' | ForEach-Object { [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($_)) }
    $password = kubectl get secret rabbitmq-admin -n $Namespace -o jsonpath='{.data.password}' | ForEach-Object { [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($_)) }
    
    Write-Host "`n🎉 LoadBalancer Testing Ready!" -ForegroundColor Green
    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Gray
    Write-Host "🌐 External IP: $externalIP" -ForegroundColor White
    Write-Host "👤 Username: $username" -ForegroundColor White  
    Write-Host "🔑 Password: $password" -ForegroundColor White
    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor Gray
    
    Write-Host "`n🔗 Access URLs:" -ForegroundColor Yellow
    Write-Host "  📊 Management UI: http://$externalIP:15672" -ForegroundColor Cyan
    Write-Host "  📈 Prometheus: http://$externalIP:15692/metrics" -ForegroundColor Cyan
    Write-Host "  🔌 AMQP: amqp://$username`:$password@$externalIP:5672" -ForegroundColor Cyan
    
    Write-Host "`n🧪 Quick Tests:" -ForegroundColor Yellow
    Write-Host "  Test AMQP connection:" -ForegroundColor Gray
    Write-Host "    nc -zv $externalIP 5672" -ForegroundColor White
    Write-Host "  Test Prometheus metrics:" -ForegroundColor Gray
    Write-Host "    curl -s http://$externalIP:15692/metrics | head -10" -ForegroundColor White
    
    Write-Host "`n⚠️  Security Warning:" -ForegroundColor Red
    Write-Host "  This configuration EXPOSES RabbitMQ to the INTERNET!" -ForegroundColor Red
    Write-Host "  Use only for testing. Revert with: ./test-loadbalancer.ps1 -Action revert" -ForegroundColor Red
    
    # Show cost warning
    Write-Host "`n💰 Cost Impact:" -ForegroundColor Yellow
    Write-Host "  This LoadBalancer will cost approximately $18+/month" -ForegroundColor Yellow
    Write-Host "  Monitor your GCP billing console" -ForegroundColor Yellow
  }
  
  "revert" {
    Write-Host "`n🔄 Reverting to secure ClusterIP configuration..." -ForegroundColor Green
    
    # Get current external IP for reference
    $currentIP = kubectl get svc rabbitmq -n $Namespace -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>$null
    if ($currentIP) {
      Write-Host "📍 Current external IP (will be removed): $currentIP" -ForegroundColor Yellow
    }
    
    # Change service type back to ClusterIP
    Write-Host "🔧 Changing service type to ClusterIP..." -ForegroundColor Cyan
    kubectl patch svc rabbitmq -n $Namespace -p '{"spec":{"type":"ClusterIP"}}'
    
    # Note about NetworkPolicy (would need manual editing)
    Write-Host "`n⚠️  Manual Step Required:" -ForegroundColor Yellow
    Write-Host "To fully restore security, you need to uncomment NetworkPolicy rules:" -ForegroundColor Yellow
    Write-Host "1. Edit k8s/rabbitmq/networkpolicy.yaml" -ForegroundColor White
    Write-Host "2. Remove # comments from policyTypes, ingress, and egress sections" -ForegroundColor White  
    Write-Host "3. Run: kubectl apply -f k8s/rabbitmq/networkpolicy.yaml" -ForegroundColor White
    
    Write-Host "`n✅ Service reverted to ClusterIP (internal only)" -ForegroundColor Green
    Write-Host "💰 LoadBalancer costs will stop accruing" -ForegroundColor Green
    Write-Host "🔒 RabbitMQ is now internal-only again" -ForegroundColor Green
    
    # Show how to access securely
    Write-Host "`n🔐 Secure Access Methods:" -ForegroundColor Cyan
    Write-Host "  Port-forward for management UI:" -ForegroundColor Gray
    Write-Host "    kubectl port-forward svc/rabbitmq 15672:15672 -n $Namespace" -ForegroundColor White
    Write-Host "  Internal AMQP access:" -ForegroundColor Gray  
    Write-Host "    amqp://rabbitmq.$Namespace.svc.cluster.local:5672" -ForegroundColor White
  }
  
  "status" {
    Write-Host "`n📊 Current RabbitMQ Status:" -ForegroundColor Cyan
    
    # Check service type
    $serviceType = kubectl get svc rabbitmq -n $Namespace -o jsonpath='{.spec.type}' 2>$null
    $externalIP = kubectl get svc rabbitmq -n $Namespace -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>$null
    
    Write-Host "Service Type: $serviceType" -ForegroundColor White
    
    if ($serviceType -eq "LoadBalancer") {
      Write-Host "🌐 External IP: $externalIP" -ForegroundColor Yellow
      Write-Host "⚠️  Security Level: LOW (Internet accessible)" -ForegroundColor Red
      Write-Host "💰 Monthly Cost: ~$18+" -ForegroundColor Yellow
    } else {
      Write-Host "🔒 Access: Internal only" -ForegroundColor Green  
      Write-Host "✅ Security Level: HIGH" -ForegroundColor Green
      Write-Host "💰 Additional Cost: $0" -ForegroundColor Green
    }
    
    # Check NetworkPolicy status
    $policyTypes = kubectl get networkpolicy rabbitmq-network-policy -n $Namespace -o jsonpath='{.spec.policyTypes}' 2>$null
    if ($policyTypes) {
      Write-Host "🛡️  NetworkPolicy: Active ($policyTypes)" -ForegroundColor Green
    } else {
      Write-Host "⚠️  NetworkPolicy: Inactive (rules commented out)" -ForegroundColor Yellow
    }
  }
  
  default {
    Write-Host "`n❌ Invalid action. Use:" -ForegroundColor Red
    Write-Host "  ./test-loadbalancer.ps1 -Action test    # Deploy LoadBalancer" -ForegroundColor White
    Write-Host "  ./test-loadbalancer.ps1 -Action revert  # Revert to ClusterIP" -ForegroundColor White
    Write-Host "  ./test-loadbalancer.ps1 -Action status  # Check current status" -ForegroundColor White
    exit 1
  }
}
