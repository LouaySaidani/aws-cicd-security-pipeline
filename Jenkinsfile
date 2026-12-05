// Pipeline DevSecOps - Netflix Clone
// Aucun secret n'est ecrit ici : chaque secret est lu depuis les credentials Jenkins
// (Manage Jenkins -> Credentials) grace a son ID.
//
//   tmdb-key     : Secret text            -> cle API TMDB (v3)
//   docker       : Username with password -> utilisateur Docker Hub + access token (Read & Write)
//   Sonar-token  : Secret text            -> token SonarQube
//   k8s          : Secret file            -> kubeconfig du cluster k3s
//   gmail        : Username with password -> utilise par Extended E-mail Notification (System)

pipeline {
    agent any

    tools {
        jdk 'jdk17'
        nodejs 'node16'
    }

    environment {
        SCANNER_HOME   = tool 'sonar-scanner'
        DOCKERHUB_USER = 'louays'
        TMDB_KEY       = credentials('tmdb-key')
        NOTIFY_EMAIL   = 'ton.email@example.com'   // a remplacer par ton adresse
    }

    stages {
        stage('Clean workspace') {
            steps {
                cleanWs()
            }
        }

        stage('Checkout from Git') {
            steps {
                git branch: 'main', url: 'https://github.com/LouaySaidani/Netflix-clone.git'
            }
        }

        stage('SonarQube Analysis') {
            steps {
                withSonarQubeEnv('sonar-server') {
                    sh '$SCANNER_HOME/bin/sonar-scanner -Dsonar.projectName=Netflix -Dsonar.projectKey=Netflix'
                }
            }
        }

        stage('Quality Gate') {
            steps {
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: false, credentialsId: 'Sonar-token'
                }
            }
        }

        stage('Install Dependencies') {
            steps {
                sh 'npm install'
            }
        }

        // Optionnel : tres long au premier lancement sans cle API NVD
        // stage('OWASP FS Scan') {
        //     steps {
        //         dependencyCheck additionalArguments: '--scan ./ --disableYarnAudit --disableNodeAudit', odcInstallation: 'DP-Check'
        //         dependencyCheckPublisher pattern: '**/dependency-check-report.xml'
        //     }
        // }

        stage('Trivy FS Scan') {
            steps {
                sh 'trivy fs . > trivyfs.txt'
            }
        }

        stage('Docker Build & Push') {
            steps {
                script {
                    withDockerRegistry(credentialsId: 'docker', url: 'https://index.docker.io/v1/') {
                        sh 'docker build --build-arg TMDB_V3_API_KEY=$TMDB_KEY -t netflix .'
                        sh 'docker tag netflix $DOCKERHUB_USER/netflix:latest'
                        sh 'docker push $DOCKERHUB_USER/netflix:latest'
                    }
                }
            }
        }

        stage('Trivy Image Scan') {
            steps {
                sh 'trivy image $DOCKERHUB_USER/netflix:latest > trivyimage.txt'
            }
        }

        stage('Deploy to Container') {
            steps {
                sh 'docker rm -f netflix || true'
                sh 'docker run -d --name netflix -p 8081:80 $DOCKERHUB_USER/netflix:latest'
            }
        }

        stage('Deploy to Kubernetes') {
            steps {
                dir('Kubernetes') {
                    withKubeConfig(credentialsId: 'k8s') {
                        sh 'kubectl apply -f deployment.yml'
                        sh 'kubectl apply -f service.yml'
                        sh 'kubectl rollout restart deployment netflix-app'
                    }
                }
            }
        }
    }

    post {
        always {
            emailext attachLog: true,
                subject: "'${currentBuild.result}' - ${env.JOB_NAME} #${env.BUILD_NUMBER}",
                body: "Project: ${env.JOB_NAME}<br/>" +
                      "Build Number: ${env.BUILD_NUMBER}<br/>" +
                      "URL: ${env.BUILD_URL}<br/>",
                to: "${env.NOTIFY_EMAIL}",
                attachmentsPattern: 'trivyfs.txt,trivyimage.txt'
        }
    }
}
