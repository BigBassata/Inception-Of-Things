#!/bin/bash
set -eu

# SERVER PROVISIONING

# (1) We fetch the interface name for the server
IFACE=$(ip -4 -o addr show | awk '/192\.168\.56\.110/ {print $2}')
if [ -z "$IFACE" ]; then
    echo "Error: No interface found for IP 192.168.56.110"
    exit 1
fi

# (2) We install K3s
curl -sfL https://get.k3s.io | sh -s - server \
    --node-ip 192.168.56.110 \
    --flannel-iface "$IFACE" \
    --write-kubeconfig-mode 644

# (3) We copy the node token into the shared folder
cp /var/lib/rancher/k3s/server/node-token /vagrant/.node-token





# FLANNEL: overlay network that is used to connect the nodes in the cluster
# it gives the pods their own network namespace
# In Kubernetes, every pod gets its IP address 
