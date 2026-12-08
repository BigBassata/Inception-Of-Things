#!/bin/bash

# WORKER PROVISIONING

# This script installs K3s in agent mode and joins the 
# cluster run by licohenS, authenticating with the token
# the server dropped in the shared /vagrant folder

# The worker node initiates contact with the server to join
# It runs pods that the server/control plane schedules onto it 
# and reports status

set -eu

IFACE=$(ip -4 -o addr show | awk '/192\.168\.56\.111/ {print $2}')
if [ -z "$IFACE" ]; then
    echo "Error: No interface found for IP 192.168.56.111"
    exit 1
fi
echo "Using interface: $IFACE"

curl -sfL https://get.k3s.io | K3S_URL=https://192.168.56.110:6443 \
    K3S_TOKEN="$(cat /vagrant/.node-token)" \
    sh -s - agent \
    --node-ip 192.168.56.111 \
    --flannel-iface "$IFACE"

rm /vagrant/.node-token

# K3S_URL is whom to join (this is a joining machine)
# K3S_TOKEN proof it's allowed to join
# agents have no API of their own (kubectl runs on saimarS)
# vagrant boots machines in the order they are defined (server first)