#!/bin/bash
# A lancer sur VM3 (k3s).
# Genere un kubeconfig qui pointe vers l'IP privee de la VM au lieu de 127.0.0.1,
# pour que Jenkins (VM1) puisse piloter le cluster.
#
# Le fichier genere contient des certificats d'acces au cluster :
# NE PAS le committer. Il s'ajoute dans Jenkins comme credential "Secret file" (ID : k8s).
set -e

IP=$(hostname -I | awk '{print $1}')
sudo sed "s/127.0.0.1/$IP/" /etc/rancher/k3s/k3s.yaml > ~/k8s-config.txt
chmod 600 ~/k8s-config.txt
echo "Kubeconfig genere : ~/k8s-config.txt (server: https://$IP:6443)"
