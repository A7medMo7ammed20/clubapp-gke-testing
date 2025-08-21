#!/usr/bin/env bash
set -euo pipefail

# ClubApp — Staging Bootstrap (Bash)
# Requirements: gcloud, kubectl, atlas, jq; .env.staging and (will create/update) .app.env.staging
# Run: chmod +x scripts/staging.sh && ./scripts/staging.sh

# Load infra env
if [[ ! -f ".env.staging" ]]; then
  echo ".env.staging not found. Copy .env.staging.example and fill values." >&2
  exit 1
fi
set -a; source ./.env.staging; set +a

GCP_PROJECT_ID="${GCP_PROJECT_ID:-clubapp-staging}"
GKE_CLUSTER_NAME="${GKE_CLUSTER_NAME:-clubapp-staging-cluster}"
GKE_ZONE="${GKE_ZONE:-us-central1-a}"
ATLAS_PROJECT_NAME="${ATLAS_PROJECT_NAME:-clubapp-staging}"
MONGODB_CLUSTER_NAME="${MONGODB_CLUSTER_NAME:-clubapp-atlas-staging}"
ATLAS_REGION="${ATLAS_REGION:-us-central1}"
K8S_NAMESPACE="${K8S_NAMESPACE:-clubapp-staging}"
DB_NAME="${DB_NAME:-clubapp_staging}"
DB_USERNAME="${DB_USERNAME:-clubapp-staging-user}"
NAT_ROUTER="${NAT_ROUTER:-clubapp-router}"
NAT_NAME="${NAT_NAME:-clubapp-nat}"
NAT_REGION="${NAT_REGION:-us-central1}"

echo "==> Using GCP project $GCP_PROJECT_ID, cluster $GKE_CLUSTER_NAME ($GKE_ZONE)"
echo "==> Using Atlas project $ATLAS_PROJECT_NAME, cluster $MONGODB_CLUSTER_NAME ($ATLAS_REGION)"

gcloud config set project "$GCP_PROJECT_ID" >/dev/null
gcloud container clusters get-credentials "$GKE_CLUSTER_NAME" --zone "$GKE_ZONE" --project "$GCP_PROJECT_ID"

CLUSTER_CIDR="$(gcloud container clusters describe "$GKE_CLUSTER_NAME" --zone "$GKE_ZONE" --format='value(clusterIpv4Cidr)')"
SERVICES_CIDR="$(gcloud container clusters describe "$GKE_CLUSTER_NAME" --zone "$GKE_ZONE" --format='value(servicesIpv4Cidr)')"

echo "Cluster CIDR: $CLUSTER_CIDR"
echo "Services CIDR: $SERVICES_CIDR"

set +e
NAT_IPS="$(gcloud compute routers nats describe "$NAT_NAME" --router="$NAT_ROUTER" --region="$NAT_REGION" --format='value(natIps[].list())' 2>/dev/null)"
set -e
echo "NAT IPs: ${NAT_IPS:-none}"

ATLAS_PROJECT_ID="$(atlas projects list --output json | jq -r --arg name "$ATLAS_PROJECT_NAME" '.[] | select(.name==$name) | .id')"
if [[ -z "$ATLAS_PROJECT_ID" || "$ATLAS_PROJECT_ID" == "null" ]]; then
  ATLAS_PROJECT_ID="$(atlas projects create "$ATLAS_PROJECT_NAME" --output json | jq -r '.id')"
fi
echo "ATLAS_PROJECT_ID=$ATLAS_PROJECT_ID"

if ! atlas clusters describe "$MONGODB_CLUSTER_NAME" --projectId "$ATLAS_PROJECT_ID" >/dev/null 2>&1; then
  atlas clusters create "$MONGODB_CLUSTER_NAME" \
    --provider GCP \
    --region "$ATLAS_REGION" \
    --tier M10 \
    --diskSizeGB 20 \
    --enableAutoScaling \
    --minInstanceSize M10 \
    --maxInstanceSize M20 \
    --enableDiskAutoScaling \
    --maxDiskSizeGB 100 \
    --projectId "$ATLAS_PROJECT_ID"
fi

atlas clusters watch "$MONGODB_CLUSTER_NAME" --projectId "$ATLAS_PROJECT_ID"

atlas accessLists create --type cidrBlock --cidrBlock "$CLUSTER_CIDR" --comment "GKE Cluster CIDR (staging)" --projectId "$ATLAS_PROJECT_ID" || true
atlas accessLists create --type cidrBlock --cidrBlock "$SERVICES_CIDR" --comment "GKE Services CIDR (staging)" --projectId "$ATLAS_PROJECT_ID" || true

if [[ -n "${NAT_IPS:-}" ]]; then
  IFS=',' read -ra ARR <<< "$NAT_IPS"
  for ip in "${ARR[@]}"; do
    atlas accessLists create --type ipAddress --ipAddress "${ip}/32" --comment "GKE NAT (staging)" --projectId "$ATLAS_PROJECT_ID" || true
  done
fi

APP_ENV=".app.env.staging"
touch "$APP_ENV"

if ! grep -q '^MONGODB_PASSWORD=' "$APP_ENV"; then
  DB_PASSWORD="$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24)"
  echo "MONGODB_PASSWORD=$DB_PASSWORD" >> "$APP_ENV"
else
  DB_PASSWORD="$(grep '^MONGODB_PASSWORD=' "$APP_ENV" | sed 's/^MONGODB_PASSWORD=//')"
fi

atlas dbusers create --username "$DB_USERNAME" --password "$DB_PASSWORD" --role readWriteAnyDatabase --projectId "$ATLAS_PROJECT_ID" || true

SRV="$(atlas clusters connectionStrings describe "$MONGODB_CLUSTER_NAME" --projectId "$ATLAS_PROJECT_ID" --type standard --output json | jq -r '.standardSrv')"
ENC_PWD="$(python3 - <<PY
import urllib.parse, os
print(urllib.parse.quote(os.environ['DB_PASSWORD']))
PY
)"
MONGODB_URI="${SRV/<password>/$ENC_PWD}"
MONGODB_URI="$(echo "$MONGODB_URI" | sed -E "s#mongodb\.net/[^?]*#mongodb.net/${DB_NAME}#")"

grep -q '^NODE_ENV=' "$APP_ENV" || echo "NODE_ENV=staging" >> "$APP_ENV"
grep -q '^PORT=' "$APP_ENV" || echo "PORT=3000" >> "$APP_ENV"
grep -q '^MONGODB_DB_NAME=' "$APP_ENV" || echo "MONGODB_DB_NAME=$DB_NAME" >> "$APP_ENV"
grep -q '^MONGODB_URI=' "$APP_ENV" && sed -i.bak -E "s#^MONGODB_URI=.*#MONGODB_URI=$MONGODB_URI#" "$APP_ENV" || echo "MONGODB_URI=$MONGODB_URI" >> "$APP_ENV"
grep -q '^MONGODB_USERNAME=' "$APP_ENV" && sed -i.bak -E "s#^MONGODB_USERNAME=.*#MONGODB_USERNAME=$DB_USERNAME#" "$APP_ENV" || echo "MONGODB_USERNAME=$DB_USERNAME" >> "$APP_ENV"

kubectl get ns "$K8S_NAMESPACE" >/dev/null 2>&1 || kubectl create namespace "$K8S_NAMESPACE"
kubectl label ns "$K8S_NAMESPACE" pod-security.kubernetes.io/enforce=baseline --overwrite
kubectl label ns "$K8S_NAMESPACE" pod-security.kubernetes.io/audit=restricted --overwrite

kubectl -n "$K8S_NAMESPACE" create secret generic app-env \
  --from-env-file="$APP_ENV" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl -n "$K8S_NAMESPACE" apply -f k8s/deployment.yaml
kubectl -n "$K8S_NAMESPACE" apply -f k8s/service.yaml
kubectl -n "$K8S_NAMESPACE" apply -f k8s/hpa.yaml
kubectl -n "$K8S_NAMESPACE" apply -f k8s/networkpolicy-egress-basic.yaml

echo "Done. Check: kubectl -n $K8S_NAMESPACE get pods,svc,hpa"
