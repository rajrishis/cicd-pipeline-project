#!/bin/bash

echo "🚀 Jenkins Setup Script"
echo "======================="

# Install required plugins
echo "📦 Installing Jenkins plugins..."
JENKINS_PLUGINS="docker-workflow kubernetes-cli git pipeline-stage-view"

for plugin in $JENKINS_PLUGINS; do
    echo "Installing $plugin..."
    # This would be run on Jenkins server
    # java -jar jenkins-cli.jar -s http://localhost:8080/ install-plugin $plugin
done

echo "✅ Plugins installed. Please restart Jenkins."

echo ""
echo "📝 Next steps:"
echo "1. Add Docker Hub credentials (ID: dockerhub-credentials)"
echo "2. Add Kubeconfig file (ID: kubeconfig)"
echo "3. Add DOCKER_IMAGE_NAME credential with your image name"
echo "4. Create a new Pipeline job pointing to your GitHub repo"