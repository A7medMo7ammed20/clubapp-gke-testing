# Visual (UI) Walkthrough: GKE + Atlas

## GKE (Console)

1) Namespace
- Kubernetes Engine → Namespaces → Create → `clubapp-staging`
- After create → Labels → add:
  - pod-security.kubernetes.io/enforce=baseline
  - pod-security.kubernetes.io/audit=restricted

2) Secret
- Kubernetes Engine → Configurations → Secrets → Create Secret
- Name: `app-env`, Namespace: `clubapp-staging`
- Source: From file → upload `.app.env.staging`

3) Workload
- Workloads → Deploy → container image (e.g., `ghcr.io/your-org/clubapp-backend:staging`)
- Namespace: `clubapp-staging`
- Env: Add from Secret → `app-env`
- Probes: GET /health on port 3000
- Resources: set requests/limits

4) Service
- After workload created → Expose
- Type: ClusterIP (or LoadBalancer)
- Port 80 → Target 3000

5) Autoscaling
- Workloads → your deployment → Autoscale
- Min: 1, Max: 3, CPU target: 70%

## MongoDB Atlas (Console)

- Project: Create `clubapp-staging`
- Cluster: GCP us-central1, M10, autoscaling ON (compute+disk)
- Network Access: add GKE NAT IPs or CIDRs
- DB User: `clubapp-staging-user` with strong password
- Connection: copy SRV, swap password and DB to `clubapp_staging`, put into `.app.env.staging` as `MONGODB_URI`


how to run (super short)

Sign in:

gcloud auth login
gcloud auth application-default login
atlas auth login


Create and edit env files at the repo root:

copy .env.staging.example .env.staging         # Windows
copy .app.env.staging.example .app.env.staging
# or: cp .env.staging.example .env.staging && cp .app.env.staging.example .app.env.staging
# Edit .env.staging (project/cluster names). Leave Mongo vars blank in .app.env.staging


Run one of the scripts:

Windows: pwsh -File scripts/staging.ps1

macOS/Linux/WSL: chmod +x scripts/staging.sh && ./scripts/staging.sh

Check:

kubectl -n clubapp-staging get pods,svc,hpa