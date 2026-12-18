#!/bin/sh

VERSION=v4.3.2
curl -fsSLO "https://get.helm.sh/helm-${VERSION}-linux-amd64.tar.gz"
curl -fsSLO "https://get.helm.sh/helm-${VERSION}-linux-amd64.tar.gz.sha256sum"
sha256sum -c "helm-${VERSION}-linux-amd64.tar.gz.sha256sum"
tar -xzf "helm-${VERSION}-linux-amd64.tar.gz"
sudo install -m 0755 linux-amd64/helm /usr/local/bin/helm


