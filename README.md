# DevSecOps : Netflix Clone – CI/CD, sécurité et monitoring sur AWS

Pipeline DevSecOps complet qui construit, analyse, sécurise et déploie un clone de Netflix (React + TypeScript) sur AWS, avec supervision par Prometheus et Grafana et notification par e-mail à chaque build.

Projet réalisé sur **3 instances EC2 t2.medium** dans un labo AWS de 3 heures, à partir du projet [DevOps-Project-09](https://github.com/NotHarshhaa/DevOps-Projects/blob/master/DevOps-Project-09/README.md), adapté et corrigé pour les versions d'outils de 2026.

![Jenkins](https://img.shields.io/badge/CI%2FCD-Jenkins-D24939?logo=jenkins&logoColor=white)
![SonarQube](https://img.shields.io/badge/Qualité-SonarQube-4E9BCD?logo=sonarqube&logoColor=white)
![Trivy](https://img.shields.io/badge/Sécurité-Trivy-1904DA?logo=aqua&logoColor=white)
![Docker](https://img.shields.io/badge/Conteneur-Docker-2496ED?logo=docker&logoColor=white)
![Kubernetes](https://img.shields.io/badge/Orchestration-k3s-FFC61C?logo=k3s&logoColor=black)
![Prometheus](https://img.shields.io/badge/Monitoring-Prometheus-E6522C?logo=prometheus&logoColor=white)
![Grafana](https://img.shields.io/badge/Dashboards-Grafana-F46800?logo=grafana&logoColor=white)
![AWS](https://img.shields.io/badge/Cloud-AWS%20EC2-FF9900?logo=amazonaws&logoColor=white)

---

## Sommaire

- [Architecture](#architecture)
- [Stack technique](#stack-technique)
- [Le pipeline Jenkins](#le-pipeline-jenkins)
- [Résultats](#résultats)
- [Analyse de sécurité](#analyse-de-sécurité)
- [Reproduire le projet](#reproduire-le-projet)
- [Problèmes rencontrés et solutions](#problèmes-rencontrés-et-solutions)
- [Structure du dépôt](#structure-du-dépôt)
- [Crédits](#crédits)

---

## Architecture

```mermaid
flowchart LR
    GH["GitHub<br/>fork Netflix-clone"] -->|clone| J

    subgraph VM1["VM1 · jenkins (t2.medium)"]
        J["Jenkins :8080"]
        S["SonarQube :9000"]
        T["Trivy"]
        D["Docker<br/>app :8081"]
        J --> S
        J --> T
        J --> D
    end

    J -->|push| DH["Docker Hub<br/>louays/netflix"]
    J -->|kubectl apply| K

    subgraph VM3["VM3 · k8s (t2.medium)"]
        K["k3s<br/>2 pods · NodePort :30007"]
        NE3["Node Exporter :9100"]
    end

    DH -->|pull| K

    subgraph VM2["VM2 · monitoring (t2.medium)"]
        P["Prometheus :9090"]
        G["Grafana :3000"]
        NE2["Node Exporter :9100"]
        P --> G
    end

    P -.->|scrape /prometheus| J
    P -.->|scrape| NE3
    P -.->|scrape| NE2
    J -->|e-mail + rapports Trivy| M["Gmail"]
```

| VM | Rôle | Ports |
| --- | --- | --- |
| VM1 · jenkins | Jenkins, Docker, SonarQube (conteneur), Trivy, kubectl | 22, 8080, 9000, 8081 |
| VM2 · monitoring | Prometheus, Node Exporter, Grafana | 22, 9090, 3000 |
| VM3 · k8s | k3s (Kubernetes), Node Exporter | 22, 30007 |

Les trois VM partagent un Security Group : les ports publics sont ouverts uniquement pour l'IP de l'administrateur, et une règle « All traffic » dont la source est le Security Group lui-même permet aux VM de communiquer par IP privée.

---

## Stack technique

| Catégorie | Outil | Rôle |
| --- | --- | --- |
| Cloud | AWS EC2 (Ubuntu 22.04, t2.medium) | Infrastructure |
| CI/CD | Jenkins LTS (Java 21) | Orchestration du pipeline |
| Qualité du code | SonarQube 9.9 LTS Community | Analyse statique + Quality Gate |
| Sécurité | Trivy | Scan des dépendances (FS) et de l'image Docker |
| Sécurité (optionnel) | OWASP Dependency-Check | Scan des dépendances (CVE) |
| Conteneurisation | Docker, Docker Hub | Build et registre d'images |
| Orchestration | k3s (Kubernetes léger) | Déploiement en cluster |
| Monitoring | Prometheus, Node Exporter, Grafana | Métriques des machines et de Jenkins |
| Notification | Jenkins Email Extension + Gmail | E-mail de résultat avec rapports |

---

## Le pipeline Jenkins

Le [`Jenkinsfile`](Jenkinsfile) enchaîne les étapes suivantes :

| # | Stage | Ce qu'il fait |
| --- | --- | --- |
| 1 | Clean workspace | Vide le dossier de travail |
| 2 | Checkout from Git | Clone le fork [LouaySaidani/Netflix-clone](https://github.com/LouaySaidani/Netflix-clone) |
| 3 | SonarQube Analysis | Analyse statique du code (bugs, vulnérabilités, code smells) |
| 4 | Quality Gate | Attend le verdict de SonarQube via webhook |
| 5 | Install Dependencies | `npm install` |
| 6 | Trivy FS Scan | Scan des dépendances du code source → `trivyfs.txt` |
| 7 | Docker Build & Push | Build de l'image (clé TMDB injectée au build) et push sur Docker Hub |
| 8 | Trivy Image Scan | Scan de l'image finale → `trivyimage.txt` |
| 9 | Deploy to Container | Lance l'app dans Docker sur VM1 (port 8081) |
| 10 | Deploy to Kubernetes | `kubectl apply` sur k3s (2 réplicas, NodePort 30007) |
| — | Post actions | E-mail avec le log et les deux rapports Trivy |

### Gestion des secrets

Aucun secret n'est écrit dans ce dépôt. Le pipeline lit tous les secrets depuis les **credentials Jenkins** grâce à leur ID ; Jenkins les masque (`****`) dans les logs.

| ID du credential | Type | Contenu |
| --- | --- | --- |
| `tmdb-key` | Secret text | Clé API TMDB (v3) |
| `docker` | Username with password | Utilisateur Docker Hub + access token **Read & Write** |
| `Sonar-token` | Secret text | Token SonarQube |
| `k8s` | Secret file | Kubeconfig du cluster k3s |
| `gmail` | Username with password | Adresse Gmail + mot de passe d'application |

---

## Résultats

### Infrastructure AWS

Les 3 instances EC2 t2.medium en fonctionnement :

![Instances EC2](images/01-ec2-instances.png)

### Pipeline Jenkins

Le build #6 réussit de bout en bout. Les builds précédents montrent les corrections successives (voir [Problèmes rencontrés](#problèmes-rencontrés-et-solutions)).

![Pipeline Jenkins](images/02-jenkins-pipeline.png)

Fin du log du build : déploiement Kubernetes, envoi de l'e-mail et `Finished: SUCCESS`.

![Console Jenkins](images/03-jenkins-console-success.png)

### Qualité du code – SonarQube

Quality Gate **Passed**, avec la note A en fiabilité, sécurité et maintenabilité.

![SonarQube Quality Gate](images/04-sonarqube-quality-gate.png)

Vue d'ensemble : 3,2k lignes de TypeScript analysées, 0 bug, 0 vulnérabilité.

![SonarQube vue d'ensemble](images/05-sonarqube-overview.png)

### Image Docker

Image `louays/netflix:latest` poussée sur Docker Hub par le pipeline.

![Docker Hub](images/06-dockerhub-image.png)

### Application déployée

Dans Docker sur VM1 (`:8081`) :

![Netflix dans Docker](images/07-netflix-docker.png)

Dans Kubernetes sur VM3 (`:30007`) :

![Netflix dans Kubernetes](images/08-netflix-kubernetes.png)

État du cluster : 2 pods en Running, service NodePort 30007, déploiement 2/2.

![kubectl get all](images/09-kubectl-get-all.png)

### Monitoring

Les 4 cibles Prometheus sont UP : Prometheus, Node Exporter de VM2 et de VM3, Jenkins.

![Cibles Prometheus](images/10-prometheus-targets.png)

Dashboard Grafana **Node Exporter Full** (ID 1860) :

![Grafana Node Exporter](images/11-grafana-node-exporter.png)

Dashboard Grafana **Jenkins: Performance and Health Overview** (ID 9964) :

![Grafana Jenkins](images/12-grafana-jenkins.png)

### Notification par e-mail

E-mail envoyé automatiquement à la fin du build, avec les rapports Trivy et le log en pièces jointes.

![E-mail de notification](images/13-email-notification.png)

---

## Analyse de sécurité

Les rapports complets sont dans [`reports/`](reports/).

| Scan | Cible | Total | CRITICAL | HIGH | MEDIUM | LOW |
| --- | --- | --- | --- | --- | --- | --- |
| Trivy Image | `louays/netflix:latest` (Alpine 3.24) | 33 | 0 | 13 | 11 | 9 |
| Trivy FS | `package-lock.json` (npm) | 73 | 0 | 35 | 33 | 5 |
| Trivy FS | `yarn.lock` (yarn) | 37 | 0 | 23 | 12 | 2 |

**Lecture des résultats :**

- **Image Docker :** les vulnérabilités viennent des paquets système de l'image de base (openssl, libxml2, busybox, libexpat, zlib). Une version corrigée existe pour chacune ; reconstruire avec une image `nginx` plus récente les éliminerait.
- **Code source :** les vulnérabilités viennent de dépendances anciennes, car le projet d'origine date de 2023 (vite 3, react-router 6.9, postcss 8.4, xmldom…). Les mettre à jour corrigerait la plupart d'entre elles.
- **Aucune vulnérabilité CRITICAL** n'a été détectée.

Repérer ces problèmes à chaque build, avant le déploiement, est précisément le rôle de la partie « Sec » du pipeline.

---

## Reproduire le projet

### Prérequis

- Un compte AWS (3 instances t2.medium, Ubuntu 22.04, disque 30 Go pour VM1 et 15 Go pour les autres)
- Une clé API [TMDB](https://www.themoviedb.org/) (v3)
- Un compte Docker Hub et un access token **Read & Write**
- Un mot de passe d'application Gmail (validation en 2 étapes requise)
- Un fork de [Aj7Ay/Netflix-clone](https://github.com/Aj7Ay/Netflix-clone) avec :
  - `Kubernetes/deployment.yml` pointant vers ton image Docker Hub
  - le `Dockerfile` en Node 18 (voir [`app/Dockerfile`](app/Dockerfile))

### Étapes

1. **Security Group** : ouvrir 22, 8080, 9000, 8081, 9090, 3000 et 30007 pour ton IP, et ajouter une règle « All traffic » avec comme source le Security Group lui-même.
2. **Lancer les 3 VM** en collant le script correspondant dans *User data* :
   - VM1 : [`scripts/vm1-jenkins-sonar-trivy.sh`](scripts/vm1-jenkins-sonar-trivy.sh)
   - VM2 : [`scripts/vm2-monitoring.sh`](scripts/vm2-monitoring.sh)
   - VM3 : [`scripts/vm3-k3s.sh`](scripts/vm3-k3s.sh)
3. **Jenkins** (`http://IP_VM1:8080`) : débloquer avec `sudo cat /var/lib/jenkins/secrets/initialAdminPassword`, puis installer les plugins : Eclipse Temurin installer, SonarQube Scanner, NodeJS, OWASP Dependency-Check, Docker, Docker Pipeline, Prometheus metrics, Email Extension, Kubernetes CLI.
4. **SonarQube** (`http://IP_VM1:9000`) : générer un token et créer le webhook `http://IP_PRIVEE_VM1:8080/sonarqube-webhook/`.
5. **Tools Jenkins** : `jdk17` (JDK 17), `node16` (NodeJS 16.20.2), `sonar-scanner`, `DP-Check`.
6. **System Jenkins** : serveur SonarQube `sonar-server` avec l'URL `http://localhost:9000`, puis configurer E-mail Notification et Extended E-mail Notification (`smtp.gmail.com`, port 465, SSL).
7. **Kubeconfig** : lancer [`scripts/export-kubeconfig.sh`](scripts/export-kubeconfig.sh) sur VM3, puis ajouter le fichier dans Jenkins comme credential *Secret file* `k8s`.
8. **Prometheus** : remplacer `/etc/prometheus/prometheus.yml` par [`monitoring/prometheus.yml`](monitoring/prometheus.yml) avec les IP privées, puis `curl -X POST http://localhost:9090/-/reload`.
9. **Grafana** (`http://IP_VM2:3000`) : ajouter la data source Prometheus (`http://localhost:9090`) et importer les dashboards 1860 et 9964.
10. **Pipeline** : créer un job *Pipeline* avec le [`Jenkinsfile`](Jenkinsfile), remplacer `NOTIFY_EMAIL`, puis lancer **Build Now**.

> Pense à **terminer les instances** et à **révoquer** le token Docker Hub et le mot de passe d'application Gmail à la fin.

---

## Problèmes rencontrés et solutions

Le README d'origine date de 2023 ; plusieurs étapes ne fonctionnaient plus en 2026.

| Problème | Cause | Solution |
| --- | --- | --- |
| `apt update` : NO_PUBKEY pour Jenkins | Clé de dépôt renouvelée en 2026 | `jenkins.io-2026.key` |
| Jenkins ne démarre pas | Les LTS récentes exigent Java 21 | `openjdk-21-jre` |
| Dépôt `apt.kubernetes.io` introuvable | Ancien dépôt Kubernetes fermé | k3s, installé en une commande |
| SonarQube : `HTTP connect timed out` | URL avec l'IP publique, bloquée par le Security Group | `http://localhost:9000` (même VM) |
| Quality Gate bloqué jusqu'au timeout | Webhook pointant vers l'IP publique | Webhook vers l'IP privée de VM1 |
| Cibles Prometheus DOWN | IP publiques dans `prometheus.yml` | IP privées des VM |
| Docker Build échoue en 1 seconde | Outil Docker téléchargé par Jenkins | `withDockerRegistry(url: ...)` avec le Docker de la VM |
| `yarn install` : engine `node` incompatible | Une dépendance exige Node ≥ 18 | `node:18-alpine` + `--ignore-engines` |
| `docker push` : *insufficient scopes* | Token Docker Hub en lecture seule | Token **Read & Write** |
| Sites inaccessibles après changement de réseau | Règles Security Group limitées à l'ancienne IP | Mise à jour avec « My IP » |

---

## Structure du dépôt

```
.
├── Jenkinsfile                      # Pipeline CI/CD DevSecOps
├── app/
│   └── Dockerfile                   # Dockerfile corrigé (Node 18)
├── kubernetes/
│   ├── deployment.yml               # 2 réplicas de louays/netflix
│   └── service.yml                  # NodePort 30007
├── monitoring/
│   └── prometheus.yml               # Cibles Prometheus (IP privées à renseigner)
├── scripts/
│   ├── vm1-jenkins-sonar-trivy.sh   # Installation VM1
│   ├── vm2-monitoring.sh            # Installation VM2
│   ├── vm3-k3s.sh                   # Installation VM3
│   └── export-kubeconfig.sh         # Kubeconfig k3s pour Jenkins
├── reports/
│   ├── trivyfs.txt                  # Rapport Trivy du code source
│   └── trivyimage.txt               # Rapport Trivy de l'image Docker
└── images/                          # Captures d'écran
```

---

## Crédits

- Projet d'origine : [NotHarshhaa/DevOps-Projects – DevOps-Project-09](https://github.com/NotHarshhaa/DevOps-Projects/tree/master/DevOps-Project-09)
- Application : [Aj7Ay/Netflix-clone](https://github.com/Aj7Ay/Netflix-clone)
- Données des films : [TMDB](https://www.themoviedb.org/)

Réalisé par **Louay Saidani**.
