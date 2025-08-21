# ---- set your values once ----
$GCP_PROJECT_ID="clubapp-staging-portal"
$REGION="us-central1"
$ZONE="us-central1-a"
$CLUSTER="clubapp-staging-cluster"
$VPC="default"                    # or your own VPC
$ROUTER="clubapp-router"
$NAT="clubapp-nat"
$NAT_IP_NAME="clubapp-nat-ip"

gcloud config set project $GCP_PROJECT_ID

# 1) Create a small zonal Standard cluster (VPC-native)
# must be run: gcloud components install gke-gcloud-auth-plugin

gcloud container clusters create $CLUSTER `
  --zone $ZONE `
  --num-nodes 1 `
  --enable-autoscaling --min-nodes 1 --max-nodes 2 `
  --machine-type e2-micro `
  --disk-size 20GB `
  --release-channel regular `
  --enable-ip-alias

# 2) Reserve a static external IP for NAT
gcloud compute addresses create $NAT_IP_NAME --region=$REGION
gcloud compute addresses describe $NAT_IP_NAME --region=$REGION --format='value(address)'

# 3) Create Cloud Router + NAT (use that static IP)
gcloud compute routers create $ROUTER --region=$REGION --network=$VPC
gcloud compute routers nats create $NAT `
  --router=$ROUTER `
  --region=$REGION `
  --nat-all-subnet-ip-ranges `
  --nat-external-ip-pool=$NAT_IP_NAME

# 4) Get cluster credentials for kubectl
gcloud container clusters get-credentials $CLUSTER --zone $ZONE --project $GCP_PROJECT_ID
