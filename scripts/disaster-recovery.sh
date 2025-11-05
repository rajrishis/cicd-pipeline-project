#!/bin/bash

# Disaster Recovery Script for CI/CD Demo Application
# This script helps restore the application from backups in case of disasters

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENVIRONMENTS=("dev" "staging" "production")

# Function to display usage
usage() {
    echo "Usage: $0 [COMMAND] [OPTIONS]"
    echo ""
    echo "Commands:"
    echo "  restore-app ENV BACKUP_DATE    Restore application from Velero backup"
    echo "  restore-db ENV BACKUP_FILE     Restore database from backup file"
    echo "  health-check ENV               Check environment health"
    echo "  rollback ENV                   Rollback to previous version"
    echo "  scale ENV REPLICAS             Scale application replicas"
    echo ""
    echo "Examples:"
    echo "  $0 restore-app production 20231201_140000"
    echo "  $0 restore-db staging /path/to/backup.gz"
    echo "  $0 health-check production"
    echo "  $0 rollback production"
    echo "  $0 scale production 5"
}

# Function to validate environment
validate_env() {
    local env=$1
    if [[ ! " ${ENVIRONMENTS[@]} " =~ " ${env} " ]]; then
        echo "Error: Invalid environment. Must be one of: ${ENVIRONMENTS[*]}"
        exit 1
    fi
}

# Function to restore application using Velero
restore_app() {
    local env=$1
    local backup_date=$2
    local namespace="cicd-demo-${env}"
    
    echo "Restoring application for environment: $env"
    echo "Backup date: $backup_date"
    
    # Create restore from Velero backup
    local restore_name="restore-${env}-${backup_date}"
    
    kubectl create restore "$restore_name" \
        --from-backup "daily-backup-${backup_date}" \
        --include-namespaces "$namespace" \
        -n velero
    
    echo "Restore initiated: $restore_name"
    echo "Monitor progress with: kubectl get restore $restore_name -n velero -w"
    
    # Wait for restore to complete
    echo "Waiting for restore to complete..."
    kubectl wait --for=condition=Complete restore/"$restore_name" -n velero --timeout=600s
    
    if [ $? -eq 0 ]; then
        echo "✅ Application restore completed successfully"
        health_check "$env"
    else
        echo "❌ Application restore failed"
        exit 1
    fi
}

# Function to restore database
restore_db() {
    local env=$1
    local backup_file=$2
    local namespace="cicd-demo-${env}"
    
    echo "Restoring database for environment: $env"
    echo "Backup file: $backup_file"
    
    if [ ! -f "$backup_file" ]; then
        echo "Error: Backup file not found: $backup_file"
        exit 1
    fi
    
    # Get MongoDB pod name
    local mongo_pod=$(kubectl get pods -n "$namespace" -l app=mongodb -o jsonpath='{.items[0].metadata.name}')
    
    if [ -z "$mongo_pod" ]; then
        echo "Error: No MongoDB pod found in namespace $namespace"
        exit 1
    fi
    
    echo "Restoring to MongoDB pod: $mongo_pod"
    
    # Stop application pods to prevent data corruption
    kubectl scale deployment/cicd-demo-app -n "$namespace" --replicas=0
    
    # Wait for pods to terminate
    echo "Waiting for application pods to terminate..."
    kubectl wait --for=delete pod -l app=cicd-demo-app -n "$namespace" --timeout=120s
    
    # Restore database
    kubectl exec -n "$namespace" "$mongo_pod" -- mongorestore --archive --gzip --drop < "$backup_file"
    
    if [ $? -eq 0 ]; then
        echo "✅ Database restore completed successfully"
        
        # Restart application
        local replicas=$(kubectl get deployment cicd-demo-app -n "$namespace" -o jsonpath='{.spec.replicas}')
        [ "$replicas" = "0" ] && replicas=2  # Default to 2 if scaled to 0
        
        kubectl scale deployment/cicd-demo-app -n "$namespace" --replicas="$replicas"
        
        # Wait for pods to be ready
        kubectl wait --for=condition=Ready pod -l app=cicd-demo-app -n "$namespace" --timeout=300s
        
        echo "✅ Application restarted successfully"
        health_check "$env"
    else
        echo "❌ Database restore failed"
        exit 1
    fi
}

# Function to check environment health
health_check() {
    local env=$1
    local namespace="cicd-demo-${env}"
    
    echo "Performing health check for environment: $env"
    
    # Check pod status
    echo "Checking pod status..."
    kubectl get pods -n "$namespace"
    
    # Check deployment status
    echo "Checking deployment status..."
    kubectl rollout status deployment/cicd-demo-app -n "$namespace" --timeout=60s
    
    # Check service endpoints
    echo "Checking service endpoints..."
    kubectl get endpoints -n "$namespace"
    
    # Test application health endpoint
    local service_ip=$(kubectl get service cicd-demo-service -n "$namespace" -o jsonpath='{.spec.clusterIP}')
    if [ -n "$service_ip" ]; then
        kubectl run test-pod --rm -i --restart=Never --image=curlimages/curl -- \
            curl -f "http://${service_ip}/health" -m 10
        
        if [ $? -eq 0 ]; then
            echo "✅ Health check passed"
        else
            echo "❌ Health check failed"
            return 1
        fi
    else
        echo "⚠️ Could not get service IP for health check"
    fi
}

# Function to rollback to previous version
rollback() {
    local env=$1
    local namespace="cicd-demo-${env}"
    
    echo "Rolling back application for environment: $env"
    
    # Rollback deployment
    kubectl rollout undo deployment/cicd-demo-app -n "$namespace"
    
    # Wait for rollback to complete
    kubectl rollout status deployment/cicd-demo-app -n "$namespace" --timeout=300s
    
    if [ $? -eq 0 ]; then
        echo "✅ Rollback completed successfully"
        health_check "$env"
    else
        echo "❌ Rollback failed"
        exit 1
    fi
}

# Function to scale application
scale_app() {
    local env=$1
    local replicas=$2
    local namespace="cicd-demo-${env}"
    
    echo "Scaling application for environment: $env to $replicas replicas"
    
    kubectl scale deployment/cicd-demo-app -n "$namespace" --replicas="$replicas"
    
    # Wait for scaling to complete
    kubectl wait --for=condition=Ready pod -l app=cicd-demo-app -n "$namespace" --timeout=300s
    
    if [ $? -eq 0 ]; then
        echo "✅ Scaling completed successfully"
        kubectl get pods -n "$namespace"
    else
        echo "❌ Scaling failed"
        exit 1
    fi
}

# Main function
main() {
    if [ $# -lt 1 ]; then
        usage
        exit 1
    fi
    
    local command=$1
    shift
    
    case $command in
        restore-app)
            if [ $# -ne 2 ]; then
                echo "Error: restore-app requires ENV and BACKUP_DATE"
                usage
                exit 1
            fi
            validate_env "$1"
            restore_app "$1" "$2"
            ;;
        restore-db)
            if [ $# -ne 2 ]; then
                echo "Error: restore-db requires ENV and BACKUP_FILE"
                usage
                exit 1
            fi
            validate_env "$1"
            restore_db "$1" "$2"
            ;;
        health-check)
            if [ $# -ne 1 ]; then
                echo "Error: health-check requires ENV"
                usage
                exit 1
            fi
            validate_env "$1"
            health_check "$1"
            ;;
        rollback)
            if [ $# -ne 1 ]; then
                echo "Error: rollback requires ENV"
                usage
                exit 1
            fi
            validate_env "$1"
            rollback "$1"
            ;;
        scale)
            if [ $# -ne 2 ]; then
                echo "Error: scale requires ENV and REPLICAS"
                usage
                exit 1
            fi
            validate_env "$1"
            scale_app "$1" "$2"
            ;;
        *)
            echo "Error: Unknown command: $command"
            usage
            exit 1
            ;;
    esac
}

# Run main function
main "$@"