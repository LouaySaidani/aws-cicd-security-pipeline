#!/bin/bash
# VM1 - Jenkins, Docker, SonarQube (conteneur), Trivy, kubectl
# Ubuntu 22.04 - t2.medium - a lancer en root (user data EC2) ou avec sudo.
set -e
export HOME=/root

# 1) Swap de 4 Go : evite que Jenkins ou SonarQube soient tues par manque de RAM
fallocate -l 4G /swapfile
chmod 600 /swapfile
mkswap /swapfile
swapon /swapfile
echo '/swapfile none swap sw 0 0' >> /etc/fstab

# 2) Requis par Elasticsearch (embarque dans SonarQube)
sysctl -w vm.max_map_count=524288
echo 'vm.max_map_count=524288' >> /etc/sysctl.conf

# 3) Java 21 (requis par Jenkins LTS 2026) + outils de base
apt-get update -y
apt-get install -y fontconfig openjdk-21-jre wget curl gnupg apt-transport-https

# 4) Depot Jenkins (cle de signature 2026)
mkdir -p /etc/apt/keyrings
wget -O /etc/apt/keyrings/jenkins-keyring.asc https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key
echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" > /etc/apt/sources.list.d/jenkins.list

# 5) Depot Trivy
wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key | gpg --dearmor > /usr/share/keyrings/trivy.gpg
echo "deb [signed-by=/usr/share/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main" > /etc/apt/sources.list.d/trivy.list

# 6) Installation Jenkins + Docker + Trivy
apt-get update -y
apt-get install -y jenkins docker.io trivy

# 7) Droits Docker pour ubuntu et jenkins
usermod -aG docker ubuntu
usermod -aG docker jenkins
systemctl enable --now docker
systemctl enable jenkins
systemctl restart jenkins

# 8) SonarQube en conteneur (port 9000)
docker run -d --name sonar --restart unless-stopped -p 9000:9000 sonarqube:lts-community

# 9) kubectl (Jenkins s'en sert pour deployer sur k3s)
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
rm -f kubectl
