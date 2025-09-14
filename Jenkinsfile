pipeline {
  agent any

  environment {
    // Docker Hub image name (username resolved at runtime via credentials binding)
    DOCKER_IMAGE = "node-backend"

    // Kubernetes context name for Minikube
    KUBE_CONTEXT = 'minikube'

    // Node environment variables
    NODE_ENV = 'production'
  }

  options {
    buildDiscarder(logRotator(numToKeepStr: '20'))
    timestamps()
    ansiColor('xterm')
  }

  stages {
    stage('Checkout') {
      steps {
        checkout scm
      }
    }

    stage('Install Dependencies') {
      steps {
        sh '''
          set -euo pipefail
          echo "Node version:" && node -v || true
          echo "NPM version:" && npm -v || true
          npm ci || npm install
        '''
      }
    }

    stage('Run Tests') {
      steps {
        sh '''
          set -euo pipefail
          if grep -q '"test"' package.json; then
            echo "Running tests..."
            npm test
          else
            echo "No test script found in package.json. Skipping tests."
          fi
        '''
      }
    }

    stage('Build') {
      steps {
        sh '''
          set -euo pipefail
          echo "Build step: (optional) compile or bundle if needed"
          # For a pure Node.js backend, build may be a no-op
        '''
      }
    }

    stage('Docker Build') {
      steps {
        sh '''
          set -euo pipefail
          IMAGE_TAG=${BUILD_NUMBER}
          # Resolve Docker Hub username later during push; use local tag first
          echo "Building Docker image: ${DOCKER_IMAGE}:${IMAGE_TAG}"
          docker build -t ${DOCKER_IMAGE}:${IMAGE_TAG} .
          docker tag ${DOCKER_IMAGE}:${IMAGE_TAG} ${DOCKER_IMAGE}:latest
          echo ${IMAGE_TAG} > .image_tag
        '''
      }
    }

    stage('Docker Push') {
      steps {
        withEnv(["IMAGE_TAG=${env.BUILD_NUMBER}"]) {
          withCredentials([usernamePassword(credentialsId: 'dockerhub', passwordVariable: 'DOCKERHUB_PSW', usernameVariable: 'DOCKERHUB_USR')]) {
            sh '''
              set -euo pipefail
              FULL_IMAGE_NAME=${DOCKERHUB_USR}/${DOCKER_IMAGE}
              echo "Logging in to Docker Hub as ${DOCKERHUB_USR}"
              echo "$DOCKERHUB_PSW" | docker login -u "$DOCKERHUB_USR" --password-stdin
              docker tag ${DOCKER_IMAGE}:${IMAGE_TAG} ${FULL_IMAGE_NAME}:${IMAGE_TAG}
              docker tag ${DOCKER_IMAGE}:latest ${FULL_IMAGE_NAME}:latest
              docker push ${FULL_IMAGE_NAME}:${IMAGE_TAG}
              docker push ${FULL_IMAGE_NAME}:latest
              echo ${FULL_IMAGE_NAME} > .image_name
              docker logout || true
            '''
          }
        }
      }
    }

    stage('Deploy to Minikube') {
      steps {
        withEnv(["IMAGE_TAG=${env.BUILD_NUMBER}"]) {
          sh '''
            set -euo pipefail
            echo "Using kube context: ${KUBE_CONTEXT}"
            kubectl config use-context ${KUBE_CONTEXT}

            # Create namespace if not exists
            kubectl get ns backend || kubectl create ns backend

            # Apply k8s manifests
            kubectl apply -n backend -f k8s/

            # Update image tag explicitly to this build number
            FULL_IMAGE_NAME=$(cat .image_name)
            kubectl -n backend set image deployment/node-backend node-backend=${FULL_IMAGE_NAME}:${IMAGE_TAG} --record

            # Wait for rollout
            kubectl -n backend rollout status deployment/node-backend --timeout=120s
          '''
        }
      }
    }
  }

  post {
    success {
      echo "Pipeline completed successfully."
      script {
        def tag = readFile('.image_tag').trim()
        def name = fileExists('.image_name') ? readFile('.image_name').trim() : env.DOCKER_IMAGE
        echo "Deployed image: ${name}:${tag}"
      }
    }
    failure {
      echo "Pipeline failed. Please check the logs above."
    }
    always {
      archiveArtifacts artifacts: '.image_tag,.image_name', onlyIfSuccessful: false, allowEmptyArchive: true
    }
  }
}
