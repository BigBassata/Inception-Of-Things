#!/bin/sh
set -e
#Namespaces : argocd et dev. Tu peux les créer avec kubectl create namespace.
#Argo CD : applique son manifeste officiel dans argocd, en mode server-side, et attends qu'il soit prêt avec kubectl wait.
#L'Application : un fichier YAML dans confs/, appliqué à la fin par le script.

k3d cluster create staging -p "8888:80@loadbalancer"
kubectl create namespace argocd
kubectl create namespace dev

kubectl apply -n argocd --server-side --force-conflicts \
  -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.4.5/manifests/install.yaml

kubectl wait --for=condition=available deployment \
  -l app.kubernetes.io/name=argocd-server \
  -n argocd \
  --timeout=300s
kubectl get pods -n argocd


kubectl get secret argocd-initial-admin-secret \
  -n argocd \
  -o jsonpath="{.data.password}" | base64 -d && echo

curl -sSL -o argocd \
  https://github.com/argoproj/argo-cd/releases/download/v3.4.5/argocd-linux-amd64
chmod +x argocd
sudo mv argocd /usr/local/bin/
argocd version --client --short


