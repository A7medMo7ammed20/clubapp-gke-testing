# RabbitMQ Configuration Comparison

## Overview
This document provides a detailed comparison between RabbitMQ configurations in different parts of the ClubApp project, analyzing the differences between PowerShell scripts and Kubernetes YAML manifests.

## Table of Contents
1. [PowerShell Scripts Comparison](#powershell-scripts-comparison)
2. [Kubernetes YAML Files Comparison](#kubernetes-yaml-files-comparison)
3. [Storage Configuration Analysis](#storage-configuration-analysis)
4. [Security and Credentials Management](#security-and-credentials-management)
5. [Network Policies Comparison](#network-policies-comparison)
6. [Resource Management](#resource-management)
7. [Recommendations](#recommendations)

---

## PowerShell Scripts Comparison

### staging.ps1 vs rabbitmq.ps1

| Aspect | staging.ps1 | rabbitmq.ps1 |
|--------|-------------|---------------|
| **Purpose** | Full staging environment setup including MongoDB, RabbitMQ, and main app | Dedicated RabbitMQ-only deployment |
| **RabbitMQ Focus** | Part of larger deployment | Primary focus |
| **Secret Management** | Creates multiple secrets (`rabbitmq-credentials`, `rabbitmq-secret`) | Creates single secret (`rabbitmq-admin`) |
| **Configuration Method** | Inline YAML generation | References external YAML files |

### RabbitMQ Configuration in staging.ps1

```powershell
# ConfigMap Creation
$rabbitConfigYaml = @"
apiVersion: v1
kind: ConfigMap
metadata:
  name: rabbitmq-config
  namespace: $K8S_NAMESPACE
data:
  RABBITMQ_HOST: "rabbitmq"
  RABBITMQ_PORT: "5672"
  RABBITMQ_MANAGEMENT_PORT: "15672"
  RABBITMQ_VHOST: "/"
  RABBITMQ_QUEUE_NAME: "clubapp_queue"
  RABBITMQ_EXCHANGE_NAME: "clubapp_exchange"
"@

# Credential Generation
$RABBITMQ_USERNAME = "clubapp-user"
$bytes = New-Object byte[] 32
$RABBITMQ_PASSWORD = [Convert]::ToBase64String($bytes) -replace '[^a-zA-Z0-9]',''

# Two Different Secrets Created
# 1. rabbitmq-credentials (used by deployment)
# 2. rabbitmq-secret (duplicate - potential issue)
```

### RabbitMQ Configuration in rabbitmq.ps1

```powershell
# Parameters
param(
  [string]$Namespace = "clubapp-staging",
  [string]$SvcName   = "rabbitmq", 
  [string]$User      = "rmq_admin"
)

# Single Secret Creation
kubectl -n $Namespace create secret generic rabbitmq-admin `
  --from-literal=username=$User `
  --from-literal=password=$Pwd `
  --dry-run=client -o yaml | kubectl apply -f -

# External YAML File References
kubectl -n $Namespace apply -f k8s/rabbitmq/pvc.yaml
kubectl -n $Namespace apply -f k8s/rabbitmq/deployment.yaml
kubectl -n $Namespace apply -f k8s/rabbitmq/service.yaml
kubectl -n $Namespace apply -f k8s/rabbitmq/networkpolicy.yaml
```

---

## Kubernetes YAML Files Comparison

### Deployment Configurations

#### k8s/rabbitmq-deployment.yaml (used by staging.ps1)

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: rabbitmq
  namespace: clubapp-staging
spec:
  replicas: 1
  template:
    spec:
      securityContext:
        fsGroup: 999
        runAsUser: 999
        runAsGroup: 999
      containers:
      - name: rabbitmq
        image: rabbitmq:3.12-management
        envFrom:
        - configMapRef:
            name: rabbitmq-config
        - secretRef:
            name: rabbitmq-credentials
        env:
        - name: RABBITMQ_DEFAULT_USER
          valueFrom:
            secretKeyRef:
              name: rabbitmq-credentials
              key: RABBITMQ_USERNAME
        volumeMounts:
        - name: rabbitmq-data
          mountPath: /var/lib/rabbitmq
      volumes:
      - name: rabbitmq-data
        emptyDir: {}  # ⚠️ NO PERSISTENCE
```

#### k8s/rabbitmq/deployment.yaml (used by rabbitmq.ps1)

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: rabbitmq
  namespace: clubapp-staging
spec:
  replicas: 1
  template:
    spec:
      securityContext:
        runAsUser: 999
        runAsGroup: 999
        fsGroup: 999
      containers:
        - name: rabbitmq
          image: rabbitmq:3.13-management  # ✅ NEWER VERSION
          env:
            - name: RABBITMQ_DEFAULT_USER
              valueFrom:
                secretKeyRef:
                  name: rabbitmq-admin  # Different secret name
                  key: username
          volumeMounts:
            - name: data
              mountPath: /var/lib/rabbitmq
      volumes:
        - name: data
          persistentVolumeClaim:
            claimName: rabbitmq-data  # ✅ PERSISTENT STORAGE
```

### Key Differences in Deployments

| Feature | k8s/rabbitmq-deployment.yaml | k8s/rabbitmq/deployment.yaml |
|---------|-------------------------------|-------------------------------|
| **Image Version** | `rabbitmq:3.12-management` | `rabbitmq:3.13-management` |
| **Storage Type** | `emptyDir: {}` (ephemeral) | `persistentVolumeClaim` (persistent) |
| **Secret Reference** | `rabbitmq-credentials` | `rabbitmq-admin` |
| **ConfigMap Usage** | Uses `rabbitmq-config` ConfigMap | No ConfigMap dependency |
| **Environment Variables** | Mixed (envFrom + env) | Direct env only |
| **Resource Limits** | CPU: 500m, Memory: 1Gi | CPU: 500m, Memory: 512Mi |
| **Health Checks** | TCP Socket probes | `rabbitmq-diagnostics` commands |

---

## Storage Configuration Analysis

### Why PVC is Important

#### Without PVC (staging.ps1 approach)
```yaml
volumes:
- name: rabbitmq-data
  emptyDir: {}
```

**Problems:**
- ❌ **Data Loss**: All messages, queues, and configurations lost on pod restart
- ❌ **No Durability**: Cannot survive node failures
- ❌ **Development Only**: Unsuitable for production environments

#### With PVC (rabbitmq.ps1 approach)
```yaml
# pvc.yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: rabbitmq-data
spec:
  accessModes: ["ReadWriteOnce"]
  resources:
    requests:
      storage: 5Gi

# deployment.yaml
volumes:
- name: data
  persistentVolumeClaim:
    claimName: rabbitmq-data
```

**Benefits:**
- ✅ **Data Persistence**: Messages survive pod restarts
- ✅ **Queue Durability**: Queue definitions and bindings preserved
- ✅ **Production Ready**: Suitable for production workloads
- ✅ **Backup Capability**: Can be backed up and restored

---

## Security and Credentials Management

### staging.ps1 Security Model

```powershell
# Creates TWO secrets with SAME data (redundant)
# Secret 1: rabbitmq-credentials
data:
  RABBITMQ_USERNAME: (base64 encoded)
  RABBITMQ_PASSWORD: (base64 encoded) 
  RABBITMQ_ERLANG_COOKIE: (base64 encoded)

# Secret 2: rabbitmq-secret (duplicate)
data:
  RABBITMQ_USERNAME: (base64 encoded)
  RABBITMQ_PASSWORD: (base64 encoded)
  RABBITMQ_ERLANG_COOKIE: (base64 encoded)
```

**Issues:**
- ❌ **Duplicate Secrets**: Creates confusion and maintenance overhead
- ❌ **Inconsistent Naming**: Different secret names for same purpose
- ⚠️ **Complex Management**: Multiple secrets to manage

### rabbitmq.ps1 Security Model

```powershell
# Creates ONE secret with clear naming
kubectl create secret generic rabbitmq-admin \
  --from-literal=username=$User \
  --from-literal=password=$Pwd
```

**Benefits:**
- ✅ **Single Source of Truth**: One secret per purpose
- ✅ **Clear Naming**: `rabbitmq-admin` clearly indicates purpose
- ✅ **Simplified Management**: Easier to manage and rotate credentials

---

## Network Policies Comparison

### k8s/networkpolicy-rabbitmq.yaml (staging.ps1)

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: rabbitmq-network-policy
spec:
  podSelector:
    matchLabels:
      app: rabbitmq
  policyTypes:
    - Ingress
    - Egress  # ⚠️ Allows both ingress AND egress
  ingress:
    - from:
        - podSelector: {}  # Allows ALL pods in namespace
  egress:
    - to:
        - podSelector: {}  # Allows ALL egress in namespace
    - to:
        - ipBlock:
            cidr: 0.0.0.0/0  # ⚠️ Allows ALL external traffic
```

### k8s/rabbitmq/networkpolicy.yaml (rabbitmq.ps1)

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: rabbitmq-ingress
spec:
  podSelector:
    matchLabels:
      app: rabbitmq
  policyTypes: ["Ingress"]  # ✅ Ingress only
  ingress:
    - from:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: clubapp-staging
      ports:
        - protocol: TCP
          port: 5672
    - from:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: clubapp-staging
          podSelector:
            matchLabels:
              ops: "true"  # ✅ Restricted management access
      ports:
        - protocol: TCP
          port: 15672
```

### Network Security Comparison

| Aspect | staging.ps1 NetworkPolicy | rabbitmq.ps1 NetworkPolicy |
|--------|---------------------------|----------------------------|
| **Scope** | Ingress + Egress | Ingress only |
| **AMQP Access (5672)** | All pods in namespace | All pods in namespace |
| **Management UI (15672)** | All pods in namespace | Only pods with `ops: "true"` label |
| **External Access** | Allows all external egress | No external access defined |
| **Security Level** | Basic | Enhanced |

---

## Resource Management

### Resource Allocation Comparison

| Resource | staging.ps1 (k8s/rabbitmq-deployment.yaml) | rabbitmq.ps1 (k8s/rabbitmq/deployment.yaml) |
|----------|---------------------------------------------|---------------------------------------------|
| **CPU Request** | 200m | 100m |
| **CPU Limit** | 500m | 500m |
| **Memory Request** | 512Mi | 256Mi |
| **Memory Limit** | 1Gi | 512Mi |
| **Storage** | None (emptyDir) | 5Gi (PVC) |

### Health Check Comparison

#### staging.ps1 Health Checks
```yaml
livenessProbe:
  tcpSocket:
    port: amqp
readinessProbe:
  tcpSocket:
    port: amqp
```

#### rabbitmq.ps1 Health Checks
```yaml
livenessProbe:
  exec:
    command: ["rabbitmq-diagnostics","-q","ping"]
readinessProbe:
  exec:
    command: ["rabbitmq-diagnostics","-q","check_port_listener","5672"]
```

**Benefits of rabbitmq-diagnostics:**
- ✅ **More Accurate**: Checks actual RabbitMQ service health
- ✅ **Application-Aware**: Verifies RabbitMQ is ready to accept connections
- ✅ **No Authentication**: Built-in diagnostics don't require credentials

---

## Service Configuration

### Service Differences

Both services are identical in functionality:

```yaml
# Both create ClusterIP services
spec:
  type: ClusterIP
  ports:
    - name: amqp
      port: 5672
      targetPort: 5672
    - name: http/management
      port: 15672
      targetPort: 15672
```

**No significant differences in service configuration.**

---

## Recommendations

### 1. Choose rabbitmq.ps1 Approach for Production

**Reasons:**
- ✅ **Persistent Storage**: Uses PVC for data durability
- ✅ **Better Security**: More restrictive network policies
- ✅ **Newer Image**: Uses RabbitMQ 3.13 vs 3.12
- ✅ **Better Health Checks**: Uses RabbitMQ diagnostics
- ✅ **Cleaner Secret Management**: Single, well-named secret

### 2. Fix staging.ps1 Issues

```powershell
# Remove duplicate secret creation
# Keep only one secret:
$rabbitSecretYaml = @"
apiVersion: v1
kind: Secret
metadata:
  name: rabbitmq-admin  # Use consistent naming
  namespace: $K8S_NAMESPACE
type: Opaque
data:
  username: $([Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($RABBITMQ_USERNAME)))
  password: $([Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($RABBITMQ_PASSWORD)))
"@
```

### 3. Standardize on k8s/rabbitmq/ YAML Files

**Migration Plan:**
1. Update `staging.ps1` to use `k8s/rabbitmq/` YAML files
2. Remove inline YAML generation
3. Use consistent secret naming (`rabbitmq-admin`)
4. Add PVC creation to staging.ps1

### 4. Enhanced Security Recommendations

```yaml
# Add resource quotas
resources:
  requests:
    cpu: "100m"
    memory: "256Mi"
  limits:
    cpu: "500m"
    memory: "512Mi"

# Use specific image versions
image: rabbitmq:3.13.7-management  # Specific version, not just 3.13

# Add security context
securityContext:
  allowPrivilegeEscalation: false
  readOnlyRootFilesystem: false  # RabbitMQ needs to write to certain paths
  runAsNonRoot: true
  runAsUser: 999
  capabilities:
    drop:
      - ALL
```

### 5. Monitoring and Observability

Add to deployment:
```yaml
# Add Prometheus metrics endpoint
- name: prometheus
  containerPort: 15692
  
# Add liveness/readiness with metrics
livenessProbe:
  httpGet:
    path: /api/healthchecks/node
    port: 15672
  initialDelaySeconds: 60
  periodSeconds: 60
```

---

## Summary

The `rabbitmq.ps1` script with `k8s/rabbitmq/` YAML files provides a more robust, production-ready RabbitMQ deployment compared to the inline approach in `staging.ps1`. The key advantages are:

1. **Data Persistence** through PVC
2. **Better Security** with restricted network policies
3. **Cleaner Architecture** with external YAML files
4. **Modern Practices** with better health checks and resource management

For production use, migrate from the `staging.ps1` inline approach to the `rabbitmq.ps1` external YAML approach, ensuring data durability and better operational practices.
