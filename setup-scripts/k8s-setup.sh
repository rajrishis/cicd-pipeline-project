#!/bin/bash

echo "☸️  Kubernetes Setup Script"
echo "=========================="

# Create namespace
echo "Creating namespace..."
kubectl apply -f k8s/namespace.yaml

# Deploy application
echo "Deploying application..."
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml

# Wait for deployment
echo "Waiting for deployment to be ready..."
kubectl wait --for=condition=available --timeout=300s deployment/cicd-demo-app -n cicd-demo

# Get service info
echo ""
echo "✅ Deployment complete!"
echo ""
kubectl get all -n cicd-demo

echo ""
echo "🌐 Access your application:"
kubectl get service cicd-demo-service -n cicd-demo