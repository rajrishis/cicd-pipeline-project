pipeline {
    agent any

    parameters {
        choice(
            name: 'ENVIRONMENT',
            choices: ['production', 'staging', 'dev'],
            description: 'Target environment for deployment'
        )
        booleanParam(
            name: 'SKIP_TESTS',
            defaultValue: false,
            description: 'Skip running tests'
        )
        booleanParam(
            name: 'FORCE_DEPLOY',
            defaultValue: false,
            description: 'Force deployment even if health checks fail'
        )
    }

    environment {
        DOCKER_REGISTRY = 'ghcr.io'
        DOCKER_IMAGE = 'ghcr.io/rajrishis/cicd-pipeline-project'
        DOCKER_CREDENTIALS_ID = 'ghcr-credentials'
        KUBECONFIG_CREDENTIALS_ID = 'kubeconfig'
        GIT_COMMIT_SHORT = sh(
            script: "printf \$(git rev-parse --short HEAD)",
            returnStdout: true
        ).trim()
        BUILD_DATE = sh(
            script: "date -u +'%Y-%m-%dT%H:%M:%SZ'",
            returnStdout: true
        ).trim()
    }

    // Helper functions
    def performHealthChecks(namespace, deploymentName) {
        try {
            echo "Performing health checks for ${deploymentName} in ${namespace}"
            
            // Check if pods are ready
            def readyPods = sh(
                script: "kubectl get deployment ${deploymentName} -n ${namespace} -o jsonpath='{.status.readyReplicas}'",
                returnStdout: true
            ).trim()
            
            def desiredPods = sh(
                script: "kubectl get deployment ${deploymentName} -n ${namespace} -o jsonpath='{.status.replicas}'",
                returnStdout: true
            ).trim()
            
            if (readyPods != desiredPods) {
                echo "Health check failed: ${readyPods}/${desiredPods} pods ready"
                return false
            }
            
            // Test application health endpoint
            def serviceIP = sh(
                script: "kubectl get service cicd-demo-service -n ${namespace} -o jsonpath='{.spec.clusterIP}'",
                returnStdout: true
            ).trim()
            
            if (serviceIP) {
                def healthCheckResult = sh(
                    script: """
                        kubectl run health-check-\${BUILD_NUMBER} --rm -i --restart=Never --image=curlimages/curl -- \
                        curl -f http://${serviceIP}/health -m 10 --retry 3 --retry-delay 5
                    """,
                    returnStatus: true
                )
                
                if (healthCheckResult != 0) {
                    echo "Health check failed: Application health endpoint not responding"
                    return false
                }
            }
            
            echo "All health checks passed"
            return true
            
        } catch (Exception e) {
            echo "Health check failed with exception: ${e.getMessage()}"
            return false
        }
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                script {
                    echo "Building commit: ${GIT_COMMIT_SHORT}"
                }
            }
        }

        stage('Build Docker Image') {
            steps {
                script {
                    dockerImage = docker.build(
                        "${DOCKER_IMAGE}:${GIT_COMMIT_SHORT}",
                        "--build-arg BUILD_DATE=${BUILD_DATE} " +
                        "--build-arg VCS_REF=${GIT_COMMIT_SHORT} ."
                    )
                    docker.build("${DOCKER_IMAGE}:latest", ".")
                }
            }
        }

        stage('Test Docker Image') {
            steps {
                script {
                    sh """
                        docker run --rm ${DOCKER_IMAGE}:${GIT_COMMIT_SHORT} node --version
                        docker run --rm ${DOCKER_IMAGE}:${GIT_COMMIT_SHORT} npm --version
                    """
                }
            }
        }

        stage('Security Scan') {
            steps {
                script {
                    try {
                        sh """
                            docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
                            aquasec/trivy image --severity HIGH,CRITICAL \
                            --exit-code 1 \
                            ${DOCKER_IMAGE}:${GIT_COMMIT_SHORT}
                        """
                    } catch (Exception e) {
                        echo "Security scan found critical vulnerabilities"
                        currentBuild.result = 'FAILURE'
                        error("Security scan failed with critical vulnerabilities")
                    }
                }
            }
        }

        stage('Push to Registry') {
            steps {
                script {
                    docker.withRegistry("https://${DOCKER_REGISTRY}", DOCKER_CREDENTIALS_ID) {
                        dockerImage.push("${GIT_COMMIT_SHORT}")
                        dockerImage.push("latest")
                    }
                }
            }
        }

        stage('Deploy to Kubernetes') {
            steps {
                script {
                    def targetNamespace = "cicd-demo-${params.ENVIRONMENT ?: 'production'}"
                    def deploymentName = "cicd-demo-app"
                    
                    withCredentials([file(credentialsId: KUBECONFIG_CREDENTIALS_ID, variable: 'KUBECONFIG')]) {
                        // Store current image for rollback
                        def currentImage = sh(
                            script: "kubectl get deployment ${deploymentName} -n ${targetNamespace} -o jsonpath='{.spec.template.spec.containers[0].image}'",
                            returnStdout: true
                        ).trim()
                        
                        echo "Current image: ${currentImage}"
                        echo "Deploying new image: ${DOCKER_IMAGE}:${GIT_COMMIT_SHORT}"
                        
                        try {
                            // Perform canary deployment
                            sh """
                                # Create canary deployment
                                kubectl patch deployment ${deploymentName} -n ${targetNamespace} -p '{"spec":{"template":{"spec":{"containers":[{"name":"cicd-demo-app","image":"${DOCKER_IMAGE}:${GIT_COMMIT_SHORT}"}]}}}}'
                                kubectl annotate deployment ${deploymentName} -n ${targetNamespace} deployment.kubernetes.io/revision-history-limit=10
                                
                                # Wait for rollout to complete
                                kubectl rollout status deployment/${deploymentName} -n ${targetNamespace} --timeout=5m
                                
                                # Wait additional time for application to be ready
                                sleep 30
                            """
                            
                            // Perform health checks
                            def healthCheckPassed = performHealthChecks(targetNamespace, deploymentName)
                            
                            if (!healthCheckPassed) {
                                echo "Health checks failed, initiating rollback..."
                                sh """
                                    kubectl rollout undo deployment/${deploymentName} -n ${targetNamespace}
                                    kubectl rollout status deployment/${deploymentName} -n ${targetNamespace} --timeout=5m
                                """
                                error("Deployment failed health checks and was rolled back")
                            }
                            
                            echo "Deployment successful and health checks passed"
                            
                        } catch (Exception e) {
                            echo "Deployment failed: ${e.getMessage()}"
                            echo "Initiating automatic rollback..."
                            
                            sh """
                                kubectl rollout undo deployment/${deploymentName} -n ${targetNamespace}
                                kubectl rollout status deployment/${deploymentName} -n ${targetNamespace} --timeout=5m
                            """
                            
                            throw e
                        }
                    }
                }
            }
        }

        stage('Verify Deployment') {
            steps {
                script {
                    withCredentials([file(credentialsId: KUBECONFIG_CREDENTIALS_ID, variable: 'KUBECONFIG')]) {
                        sh """
                            echo "=== Deployment Status ==="
                            kubectl get deployment cicd-demo-app -n cicd-demo

                            echo "=== Pods ==="
                            kubectl get pods -n cicd-demo -l app=cicd-demo-app

                            echo "=== Services ==="
                            kubectl get services -n cicd-demo
                        """
                    }
                }
            }
        }
    }

    post {
        success {
            script {
                def targetNamespace = "cicd-demo-${params.ENVIRONMENT ?: 'production'}"
                echo '✅ Pipeline completed successfully!'
                echo "Deployed image: ${DOCKER_IMAGE}:${GIT_COMMIT_SHORT}"
                echo "Environment: ${targetNamespace}"
                
                // Send success notification
                if (env.SLACK_WEBHOOK_URL) {
                    sh """
                        curl -X POST -H 'Content-type: application/json' \
                        --data '{"text":"✅ Deployment successful\\nImage: ${DOCKER_IMAGE}:${GIT_COMMIT_SHORT}\\nEnvironment: ${targetNamespace}\\nCommit: ${env.GIT_COMMIT}"}' \
                        '${env.SLACK_WEBHOOK_URL}'
                    """
                }
            }
        }
        
        failure {
            script {
                def targetNamespace = "cicd-demo-${params.ENVIRONMENT ?: 'production'}"
                echo '❌ Pipeline failed!'
                
                // Collect failure information
                def failureInfo = [
                    "Environment": targetNamespace,
                    "Image": "${DOCKER_IMAGE}:${GIT_COMMIT_SHORT}",
                    "Commit": env.GIT_COMMIT ?: 'unknown',
                    "Build": env.BUILD_NUMBER,
                    "Stage": env.STAGE_NAME ?: 'unknown'
                ]
                
                echo "Failure details: ${failureInfo}"
                
                // Send failure notification
                if (env.SLACK_WEBHOOK_URL) {
                    sh """
                        curl -X POST -H 'Content-type: application/json' \
                        --data '{"text":"❌ Deployment failed\\nEnvironment: ${targetNamespace}\\nImage: ${DOCKER_IMAGE}:${GIT_COMMIT_SHORT}\\nCommit: ${env.GIT_COMMIT}\\nBuild: ${env.BUILD_NUMBER}"}' \
                        '${env.SLACK_WEBHOOK_URL}'
                    """
                }
                
                // Archive logs for debugging
                archiveArtifacts artifacts: 'logs/**', fingerprint: true, allowEmptyArchive: true
            }
        }
        
        unstable {
            echo '⚠️ Pipeline completed with warnings'
        }
        
        aborted {
            script {
                echo '🛑 Pipeline was aborted'
                
                if (env.SLACK_WEBHOOK_URL) {
                    sh """
                        curl -X POST -H 'Content-type: application/json' \
                        --data '{"text":"🛑 Deployment aborted\\nEnvironment: ${params.ENVIRONMENT ?: 'production'}\\nBuild: ${env.BUILD_NUMBER}"}' \
                        '${env.SLACK_WEBHOOK_URL}'
                    """
                }
            }
        }
        
        always {
            script {
                // Cleanup
                sh 'docker system prune -f || true'
                
                // Archive test results and logs
                publishTestResults testResultsPattern: 'test-results.xml', allowEmptyResults: true
                
                // Clean workspace
                cleanWs()
                
                echo "Pipeline execution completed at: ${new Date()}"
                echo "Total build duration: ${currentBuild.durationString}"
            }
        }
    }
}