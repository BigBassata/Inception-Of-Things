#!/bin/sh
set -e
# Add Docker's official GPG key:
sudo apt update
sudo apt install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

# Add the repository to Apt sources:
sudo tee /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/debian
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF

sudo apt update

VERSION_ENGINE=$(apt-cache madison docker-ce | awk '/29\.9\.2/ {print $3; exit}')
VERSION_COMPOSE=$(apt-cache madison docker-compose-plugin | awk '/5\.6\.1/ {print $3; exit}')
VERSION_BUILDX=$(apt-cache madison docker-buildx-plugin | awk '/0\.38\.1/ {print $3; exit}')
VERSION_CONTAINERD=$(apt-cache madison containerd.io | awk '/2\.4\.2/ {print $3; exit}')
echo "$VERSION_ENGINE $VERSION_COMPOSE $VERSION_BUILDX $VERSION_CONTAINERD"
[ -n "$VERSION_ENGINE" ] || { echo "docker-ce version introuvable" >&2; exit 1; }
[ -n "$VERSION_COMPOSE" ] || { echo "docker-compose version introuvable" >&2; exit 1; }
[ -n "$VERSION_BUILDX" ] || { echo "docker-buildx version introuvable" >&2; exit 1; }
[ -n "$VERSION_CONTAINERD" ] || { echo "containerd-io version introuvable" >&2; exit 1; }

sudo apt install -y \
  docker-ce="$VERSION_ENGINE" \
  docker-ce-cli="$VERSION_ENGINE" \
  docker-ce-rootless-extras="$VERSION_ENGINE" \
  containerd.io="$VERSION_CONTAINERD" \
  docker-buildx-plugin="$VERSION_BUILDX" \
  docker-compose-plugin="$VERSION_COMPOSE"
sudo apt-mark hold docker-ce docker-ce-cli docker-ce-rootless-extras containerd.io docker-buildx-plugin docker-compose-plugin

sudo usermod -aG docker "$USER"

K3D_VERSION=v5.9.0
cd /tmp
base="https://github.com/k3d-io/k3d/releases/download/${K3D_VERSION}"
curl -sSfLO "${base}/k3d-linux-amd64"
curl -sSfLO "${base}/checksums.txt"
expected=$(grep 'k3d-linux-amd64$' checksums.txt | awk '{print $1}')
echo "${expected}  k3d-linux-amd64" | sha256sum -c -
sudo install -m 0755 k3d-linux-amd64 /usr/local/bin/k3d
k3d version

KUBECTL_VERSION=v1.37.2
BASE="https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64"
curl -fsSLO "${BASE}/kubectl"
curl -fsSLO "${BASE}/kubectl.sha256"
echo "$(cat kubectl.sha256)  kubectl" | sha256sum --check
sudo install -m 0755 kubectl /usr/local/bin/kubectl
kubectl version --client
