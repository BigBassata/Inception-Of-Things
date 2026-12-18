#!/bin/bash
set -e
set -o pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"

if ! docker port k3d-staging-serverlb 80 &>/dev/null; then
  k3d cluster edit staging --port-add "80:80@loadbalancer"
fi

kubectl create namespace gitlab --dry-run=client -o yaml | kubectl apply -f -

# --- PostgreSQL : op\Uffffffffteur CloudNativePG ---
kubectl apply --server-side -f https://raw.githubusercontent.com/cloudnative-pg/cloudnative-pg/release-1.28/releases/cnpg-1.28.0.yaml
kubectl rollout status deployment/cnpg-controller-manager -n cnpg-system --timeout=300s

# --- PostgreSQL : le cluster ---
kubectl apply -f "$DIR/../confs/postgres.yaml"
kubectl wait --for=condition=Ready cluster/postgres -n gitlab --timeout=300s

# pg_stat_statements cree ici car pb dans yaml
kubectl exec -n gitlab postgres-1 -- psql -U postgres -d gitlabhq_production \
  -c 'CREATE EXTENSION IF NOT EXISTS pg_stat_statements;'

# --- Valkey ---
kubectl get secret valkey-auth -n gitlab &>/dev/null || \
  kubectl create secret generic valkey-auth -n gitlab \
    --from-literal=default-password="$(openssl rand -hex 16)"

helm repo add valkey https://valkey.io/valkey-helm/
helm repo update
helm upgrade --install valkey valkey/valkey -n gitlab --version 1.0.0 \
  --set persistence.enabled=true \
  --set persistence.size=1Gi \
  --set deploymentStrategy=Recreate \
  --set extraConfig="appendonly yes" \
  --set auth.enabled=true \
  --set auth.usersExistingSecret=valkey-auth \
  --set auth.aclUsers.default.permissions="~* &* +@all" \
  --set auth.aclUsers.default.passwordKey=default-password

kubectl wait --for=condition=available deployment -l app.kubernetes.io/instance=valkey -n gitlab --timeout=300s

#--- Garage ---

GARAGE_APP_VERSION="${GARAGE_APP_VERSION:-2.4.1}"
GARAGE_RELEASE=garage

helm plugin ls | grep -q helm-git || helm plugin install https://github.com/aslafy-z/helm-git --verify=false
helm repo add garage "git+https://git.deuxfleurs.fr/Deuxfleurs/garage.git@script/helm?ref=v${GARAGE_APP_VERSION}"
helm repo update
helm upgrade --install garage garage/garage -n gitlab \
    --set garage.replicationFactor=1 \
    --set deployment.replicaCount=1 \
    --set persistence.enabled=false \
    --set environment[0].name=RUST_LOG \
    --set environment[0].value="garage=warn" \
    --set resources.requests.memory="256Mi" \
    --set resources.requests.cpu="100m" \
    --set resources.limits.memory="512Mi" \
    --set resources.limits.cpu="500m" \
    --set image.repository=docker.io/dxflrs/garage \
    --set initImage.repository=docker.io/busybox

kubectl wait --for=condition=Ready pod -l app.kubernetes.io/instance=garage -n gitlab --timeout=300s

GARAGE_POD=$(kubectl get pod -n gitlab \
  -l app.kubernetes.io/instance=garage \
  --field-selector=status.phase=Running \
  -o jsonpath='{.items[0].metadata.name}')

echo "Using Garage pod: ${GARAGE_POD}"

if ! kubectl get secret "${GARAGE_RELEASE}-gitlab-object-storage" -n gitlab &>/dev/null; then
  NODE_ID=$(kubectl exec -n gitlab "${GARAGE_POD}" -- \
      /garage status 2>/dev/null | grep -oE '[0-9a-f]{16}' | head -1) || true

  if [ -z "${NODE_ID}" ]; then
      echo "ERROR: Could not detect Garage node ID. Full status output:"
      kubectl exec -n gitlab "${GARAGE_POD}" -- /garage status
      exit 1
  fi
  echo "Detected Garage node ID: ${NODE_ID}"


  # Initialize Layout
  kubectl exec -n gitlab "${GARAGE_POD}" -- /garage layout assign -z ci -c 1G "${NODE_ID}"
  kubectl exec -n gitlab "${GARAGE_POD}" -- /garage layout apply --version 1

  # https://docs.gitlab.com/charts/installation/migration/bundled_chart_migration/
  buckets=(
      "git-lfs"
      "gitlab-agent-plan-content"
      "gitlab-artifacts"
      "gitlab-backups"
      "gitlab-ci-catalog-bundles"
      "gitlab-ci-secure-files"
      "gitlab-dependency-proxy"
      "gitlab-duo-session-capsules"
      "gitlab-mr-diffs"
      "gitlab-packages"
      "gitlab-pages"
      "gitlab-terraform-state"
      "gitlab-uploads"
      "runner-cache"
      "tmp"
  )

  for bucket in "${buckets[@]}"; do
      if kubectl exec -n gitlab "${GARAGE_POD}" -- /garage bucket create "${bucket}"; then
          echo "Bucket ${bucket} created"
      else
          echo "Bucket ${bucket} might already exist"
      fi
  done

  KEY_OUTPUT=$(kubectl exec -n gitlab "${GARAGE_POD}" -- \
      /garage key create gitlab-app-key)
  GARAGE_ACCESS_KEY=$(echo "${KEY_OUTPUT}" | grep 'Key ID:' | awk '{print $3}')
  GARAGE_SECRET_KEY=$(echo "${KEY_OUTPUT}" | grep 'Secret key:' | awk '{print $3}')

  if [ -z "$GARAGE_ACCESS_KEY" ] || [ -z "$GARAGE_SECRET_KEY" ]; then
      echo "Error: Failed to extract access key or secret key from garage output"
      exit 1
  fi

  # access to buckets
  for bucket in "${buckets[@]}"; do
      kubectl exec -n gitlab "${GARAGE_POD}" -- /garage bucket allow \
          --read --write --key gitlab-app-key "${bucket}"
  done

# https://docs.gitlab.com/charts/installation/migration/bundled_chart_migration/
kubectl create secret generic "${GARAGE_RELEASE}-gitlab-object-storage" \
    --namespace gitlab \
    --from-literal=config="$(cat <<EOF
provider: AWS
region: garage
aws_access_key_id: ${GARAGE_ACCESS_KEY}
aws_secret_access_key: ${GARAGE_SECRET_KEY}
endpoint: "http://${GARAGE_RELEASE}.gitlab.svc.cluster.local:3900"
path_style: true
EOF
)" --dry-run=client -o yaml | kubectl apply -f -

fi

# --- GitLab : a reactiver une fois que les dependances sont installees ---
helm repo add gitlab https://charts.gitlab.io/
helm repo update
helm upgrade --install gitlab gitlab/gitlab -n gitlab \
	--skip-crds \
	-f "$DIR/../confs/value.yaml" \
	--timeout 20m 
kubectl wait --for=condition=available deployment --all -n gitlab --timeout=20m
