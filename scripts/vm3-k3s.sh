#!/bin/bash
# VM3 - k3s (Kubernetes leger) + Node Exporter
# Ubuntu 22.04 - t2.medium - a lancer en root (user data EC2) ou avec sudo.
set -e
export HOME=/root

# ---------- k3s ----------
curl -sfL https://get.k3s.io | sh -

# ---------- Node Exporter ----------
useradd --system --no-create-home --shell /bin/false node_exporter
cd /tmp
wget -q https://github.com/prometheus/node_exporter/releases/download/v1.6.1/node_exporter-1.6.1.linux-amd64.tar.gz
tar -xf node_exporter-1.6.1.linux-amd64.tar.gz
mv node_exporter-1.6.1.linux-amd64/node_exporter /usr/local/bin/
rm -rf node_exporter-1.6.1.linux-amd64*

cat > /etc/systemd/system/node_exporter.service <<'EOF'
[Unit]
Description=Node Exporter
Wants=network-online.target
After=network-online.target

[Service]
User=node_exporter
Group=node_exporter
Type=simple
Restart=on-failure
RestartSec=5s
ExecStart=/usr/local/bin/node_exporter --collector.logind

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now node_exporter
