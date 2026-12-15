#!/bin/bash
set -e
 
IFACE=$(ip -o -4 addr show | grep -F "${NODE_IP}/" | awk '{print $2}')
[ -n "$IFACE" ] || { echo "ERREUR: interface ${NODE_IP} introuvable"; exit 1; }
echo "[*] Interface privee : ${IFACE}"
 
curl -sfL https://get.k3s.io | \
  K3S_URL="${K3S_URL}" \
  K3S_TOKEN="${K3S_TOKEN}" \
  INSTALL_K3S_EXEC="agent --node-ip=${NODE_IP} --flannel-iface=${IFACE}" \
  sh -
 
echo "[*] K3s agent installe"
 
