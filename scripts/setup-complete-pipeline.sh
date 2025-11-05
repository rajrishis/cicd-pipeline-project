#!/bin/bash

# Complete CI/CD Pipeline Setup Script
# This script sets up the entire production-ready CI/CD pipeline

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging function
log() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1"
}

success() {
    echo -e "${GREEN}✅ $1${NC}"
}

warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

error() {
    echo -e "${RED}❌ $1${NC}"
}

# Function to check prerequisites
check_prerequisites() {
    log "Checking prerequisites..."
    
    local prerequisites=("kubectl" "helm" "docker" "git")
    local missing=()
    
    for cmd in "${prerequisites[@]}"; do
        if ! command -v "$cmd" &> /dev/null; then
            missing+=("$cmd")
        fi
    done
    
    if [ ${#missing[@]} -ne 0 ]; then
        error "Missing prerequisites: ${missing[*]}"
        echo "Please install the missing tools and try again."
        exit 1
    fi
    
    # Check kubectl connectivity
    if ! kubectl cluster-info &> /dev/null; then
        error "Cannot connect to Kubernetes cluster. Please check your kubeconfig."
        exit 1
    fi
    
    success "All prerequisites are met"
}

# Function to create namespaces
create_namespaces() {
    log "Creating namespaces..."
    
    kubectl apply -f "$PROJECT_ROOT/k8s/namespaces.yml"
    kubectl apply -f "$PROJECT_ROOT/k8s/monitoring/namespace.yml"
    kubectl apply -f "$PROJECT_ROOT/k8s/logging/elasticsearch.yml" | head -5  # Just the namespace part
    
    success "Namespaces created"
}

# Function to set up security components
setup_security() {
    log "Setting up security components..."
    
    # Apply RBAC configurations
    kubectl apply -f "$PROJECT_ROOT/k8s/security/rbac.yml"
    
    # Apply Pod Security Policies
    kubectl apply -f "$PROJECT_ROOT/k8s/security/pod-security-policies.yml"
    
    # Apply Network Policies
    kubectl apply -f "$PROJECT_ROOT/k8s/security/network-policies.yml"
    
    # Set up Sealed Secrets Controller
    kubectl apply -f "$PROJECT_ROOT/k8s/secrets/sealed-secrets-controller.yml"
    
    success "Security components deployed"
}

# Function to set up ingress controller
setup_ingress() {
    log "Setting up NGINX Ingress Controller..."
    
    kubectl apply -f "$PROJECT_ROOT/k8s/ingress/nginx-ingress-controller.yml"
    
    # Wait for ingress controller to be ready
    kubectl wait --namespace ingress-nginx \
        --for=condition=ready pod \
        --selector=app.kubernetes.io/component=controller \
        --timeout=300s
    
    success "NGINX Ingress Controller deployed"
}

# Function to set up cert-manager
setup_cert_manager() {
    log "Setting up Cert-Manager..."
    
    kubectl apply -f "$PROJECT_ROOT/k8s/ingress/cert-manager.yml"
    
    # Wait for cert-manager to be ready
    kubectl wait --namespace cert-manager \
        --for=condition=ready pod \
        --selector=app.kubernetes.io/name=cert-manager \
        --timeout=300s
    
    success "Cert-Manager deployed"
}

# Function to set up monitoring stack
setup_monitoring() {
    log "Setting up monitoring stack..."
    
    # Apply Prometheus RBAC
    kubectl apply -f "$PROJECT_ROOT/k8s/monitoring/rbac.yml"
    
    # Apply Prometheus configuration
    kubectl apply -f "$PROJECT_ROOT/k8s/monitoring/prometheus/prometheus-config.yml"
    kubectl apply -f "$PROJECT_ROOT/k8s/monitoring/prometheus/prometheus-deployment.yml"
    
    # Apply Grafana configuration
    kubectl apply -f "$PROJECT_ROOT/k8s/monitoring/grafana/grafana-config.yml"
    kubectl apply -f "$PROJECT_ROOT/k8s/monitoring/grafana/grafana-deployment.yml"
    
    # Wait for monitoring components to be ready
    kubectl wait --namespace monitoring \
        --for=condition=ready pod \
        --selector=app=prometheus \
        --timeout=300s
    
    kubectl wait --namespace monitoring \
        --for=condition=ready pod \
        --selector=app=grafana \
        --timeout=300s
    
    success "Monitoring stack deployed"
}

# Function to set up logging stack
setup_logging() {
    log "Setting up logging stack..."
    
    # Apply Elasticsearch
    kubectl apply -f "$PROJECT_ROOT/k8s/logging/elasticsearch.yml"
    
    # Wait for Elasticsearch to be ready
    kubectl wait --namespace logging \
        --for=condition=ready pod \
        --selector=app=elasticsearch \
        --timeout=600s
    
    # Apply Fluentd
    kubectl apply -f "$PROJECT_ROOT/k8s/logging/fluentd.yml"
    
    # Apply Kibana
    kubectl apply -f "$PROJECT_ROOT/k8s/logging/kibana.yml"
    
    # Apply Jaeger for tracing
    kubectl apply -f "$PROJECT_ROOT/k8s/logging/jaeger.yml"
    
    success "Logging stack deployed"
}

# Function to set up GitOps with ArgoCD
setup_gitops() {
    log "Setting up GitOps with ArgoCD..."
    
    # Apply ArgoCD RBAC
    kubectl apply -f "$PROJECT_ROOT/k8s/gitops/argocd-rbac.yml"
    
    # Apply ArgoCD installation
    kubectl apply -f "$PROJECT_ROOT/k8s/gitops/argocd-install.yml"
    
    # Apply ArgoCD services
    kubectl apply -f "$PROJECT_ROOT/k8s/gitops/argocd-services.yml"
    
    # Wait for ArgoCD to be ready
    kubectl wait --namespace argocd \
        --for=condition=ready pod \
        --selector=app.kubernetes.io/name=argocd-server \
        --timeout=300s
    
    # Apply ArgoCD projects and applications
    kubectl apply -f "$PROJECT_ROOT/k8s/gitops/argocd-projects.yml"
    kubectl apply -f "$PROJECT_ROOT/k8s/gitops/argocd-applications.yml"
    
    success "GitOps with ArgoCD deployed"
}

# Function to set up backup solution
setup_backup() {
    log "Setting up backup solution..."
    
    # Apply Velero backup configuration
    kubectl apply -f "$PROJECT_ROOT/k8s/backup/velero-backup.yml"
    
    success "Backup solution configured"
}

# Function to deploy applications
deploy_applications() {
    log "Deploying applications to environments..."
    
    # Deploy to development
    kubectl apply -f "$PROJECT_ROOT/config/environments/dev/app.yaml"
    
    # Deploy to staging
    kubectl apply -f "$PROJECT_ROOT/config/environments/staging/app.yaml"
    
    # Deploy to production
    kubectl apply -f "$PROJECT_ROOT/config/environments/production/app.yaml"
    
    success "Applications deployed to all environments"
}

# Function to set up ingress rules
setup_ingress_rules() {
    log "Setting up ingress rules..."
    
    kubectl apply -f "$PROJECT_ROOT/k8s/ingress/ingress-rules.yml"
    
    success "Ingress rules configured"
}

# Function to get access information
get_access_info() {
    log "Getting access information..."
    
    echo ""
    echo "=== CI/CD Pipeline Access Information ==="
    echo ""
    
    # Get LoadBalancer IP for ingress
    INGRESS_IP=$(kubectl get service ingress-nginx-controller -n ingress-nginx -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "Pending...")
    
    echo "🌐 Ingress Controller IP: $INGRESS_IP"
    echo ""
    
    # ArgoCD access
    echo "🚀 ArgoCD:"
    echo "   URL: https://argocd.example.com (or http://$INGRESS_IP if using IP)"
    ARGOCD_PASSWORD=$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" 2>/dev/null | base64 -d 2>/dev/null || echo "Not available")
    echo "   Username: admin"
    echo "   Password: $ARGOCD_PASSWORD"
    echo ""
    
    # Grafana access
    echo "📊 Grafana:"
    echo "   URL: https://grafana.example.com"
    echo "   Username: admin"
    echo "   Password: admin123 (change immediately!)"
    echo ""
    
    # Kibana access
    echo "📋 Kibana:"
    echo "   URL: https://kibana.example.com"
    echo ""
    
    # Jaeger access
    echo "🔍 Jaeger:"
    echo "   URL: https://jaeger.example.com"
    echo ""
    
    # Applications
    echo "🔧 Applications:"
    echo "   Production: https://api.example.com"
    echo "   Staging: https://staging-api.example.com"
    echo "   Development: http://dev-api.internal.example.com"
    echo ""
    
    warning "Remember to:"
    echo "   1. Update DNS records to point domains to $INGRESS_IP"
    echo "   2. Update email addresses in cert-manager configuration"
    echo "   3. Configure GitHub repository webhooks"
    echo "   4. Set up GitHub repository secrets for CI/CD"
    echo "   5. Configure Slack webhooks for notifications"
    echo "   6. Update sealed secrets with actual values"
    echo "   7. Configure backup storage credentials"
}

# Function to display usage
usage() {
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  --full          Install complete pipeline (default)"
    echo "  --security      Install security components only"
    echo "  --monitoring    Install monitoring stack only"
    echo "  --logging       Install logging stack only"
    echo "  --gitops        Install GitOps components only"
    echo "  --apps          Deploy applications only"
    echo "  --help          Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0                    # Install complete pipeline"
    echo "  $0 --monitoring       # Install monitoring stack only"
    echo "  $0 --security --apps  # Install security and deploy apps"
}

# Main function
main() {
    echo "🚀 CI/CD Pipeline Setup"
    echo "======================="
    echo ""
    
    # Parse arguments
    INSTALL_FULL=true
    INSTALL_SECURITY=false
    INSTALL_MONITORING=false
    INSTALL_LOGGING=false
    INSTALL_GITOPS=false
    INSTALL_APPS=false
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            --security)
                INSTALL_FULL=false
                INSTALL_SECURITY=true
                shift
                ;;
            --monitoring)
                INSTALL_FULL=false
                INSTALL_MONITORING=true
                shift
                ;;
            --logging)
                INSTALL_FULL=false
                INSTALL_LOGGING=true
                shift
                ;;
            --gitops)
                INSTALL_FULL=false
                INSTALL_GITOPS=true
                shift
                ;;
            --apps)
                INSTALL_FULL=false
                INSTALL_APPS=true
                shift
                ;;
            --full)
                INSTALL_FULL=true
                shift
                ;;
            --help)
                usage
                exit 0
                ;;
            *)
                echo "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
    done
    
    # Check prerequisites
    check_prerequisites
    
    # Create namespaces first
    create_namespaces
    
    if [[ "$INSTALL_FULL" == "true" ]]; then
        setup_security
        setup_ingress
        setup_cert_manager
        setup_monitoring
        setup_logging
        setup_gitops
        setup_backup
        deploy_applications
        setup_ingress_rules
        
        sleep 30  # Wait for everything to settle
        get_access_info
        
    else
        if [[ "$INSTALL_SECURITY" == "true" ]]; then
            setup_security
        fi
        
        if [[ "$INSTALL_MONITORING" == "true" ]]; then
            setup_monitoring
        fi
        
        if [[ "$INSTALL_LOGGING" == "true" ]]; then
            setup_logging
        fi
        
        if [[ "$INSTALL_GITOPS" == "true" ]]; then
            setup_gitops
        fi
        
        if [[ "$INSTALL_APPS" == "true" ]]; then
            deploy_applications
        fi
    fi
    
    success "Setup completed successfully!"
}

# Run main function
main "$@"