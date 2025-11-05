#!/bin/bash

# Secrets Management Script for CI/CD Demo Application
# This script helps manage sealed secrets across environments

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENVIRONMENTS=("dev" "staging" "production")

# Function to display usage
usage() {
    echo "Usage: $0 [COMMAND] [OPTIONS]"
    echo ""
    echo "Commands:"
    echo "  create-secret ENV SECRET_NAME KEY=VALUE [KEY=VALUE...]"
    echo "  seal-secret ENV SECRET_FILE"
    echo "  rotate-secrets ENV"
    echo "  list-secrets ENV"
    echo "  backup-secrets ENV"
    echo ""
    echo "Examples:"
    echo "  $0 create-secret production db-creds username=admin password=secret123"
    echo "  $0 seal-secret production /tmp/secret.yaml"
    echo "  $0 rotate-secrets production"
    echo "  $0 list-secrets production"
    echo "  $0 backup-secrets production"
}

# Function to validate environment
validate_env() {
    local env=$1
    if [[ ! " ${ENVIRONMENTS[@]} " =~ " ${env} " ]]; then
        echo "Error: Invalid environment. Must be one of: ${ENVIRONMENTS[*]}"
        exit 1
    fi
}

# Function to check if kubeseal is installed
check_kubeseal() {
    if ! command -v kubeseal &> /dev/null; then
        echo "Error: kubeseal is not installed. Please install it first:"
        echo "https://github.com/bitnami-labs/sealed-secrets/releases"
        exit 1
    fi
}

# Function to create and seal a secret
create_secret() {
    local env=$1
    local secret_name=$2
    shift 2
    local namespace="cicd-demo-${env}"
    
    echo "Creating secret '$secret_name' for environment: $env"
    
    # Build kubectl create secret command
    local cmd="kubectl create secret generic $secret_name --namespace=$namespace --dry-run=client -o yaml"
    
    # Add key-value pairs
    for kv in "$@"; do
        if [[ "$kv" =~ ^([^=]+)=(.*)$ ]]; then
            local key="${BASH_REMATCH[1]}"
            local value="${BASH_REMATCH[2]}"
            cmd="$cmd --from-literal=$key=$value"
        else
            echo "Error: Invalid key=value format: $kv"
            exit 1
        fi
    done
    
    # Create and seal the secret
    local sealed_secret_file="/tmp/${secret_name}-${env}-sealed.yaml"
    
    eval "$cmd" | kubeseal -o yaml > "$sealed_secret_file"
    
    if [ $? -eq 0 ]; then
        echo "✅ Sealed secret created: $sealed_secret_file"
        echo "Apply it with: kubectl apply -f $sealed_secret_file"
    else
        echo "❌ Failed to create sealed secret"
        exit 1
    fi
}

# Function to seal an existing secret file
seal_secret() {
    local env=$1
    local secret_file=$2
    local namespace="cicd-demo-${env}"
    
    echo "Sealing secret file: $secret_file for environment: $env"
    
    if [ ! -f "$secret_file" ]; then
        echo "Error: Secret file not found: $secret_file"
        exit 1
    fi
    
    # Ensure the namespace is correct in the secret
    local temp_file="/tmp/secret-temp.yaml"
    sed "s/namespace:.*/namespace: $namespace/" "$secret_file" > "$temp_file"
    
    # Seal the secret
    local sealed_secret_file="${secret_file%.yaml}-sealed.yaml"
    
    kubeseal -o yaml < "$temp_file" > "$sealed_secret_file"
    
    if [ $? -eq 0 ]; then
        echo "✅ Secret sealed: $sealed_secret_file"
        rm "$temp_file"
    else
        echo "❌ Failed to seal secret"
        rm "$temp_file"
        exit 1
    fi
}

# Function to rotate secrets
rotate_secrets() {
    local env=$1
    local namespace="cicd-demo-${env}"
    
    echo "Rotating secrets for environment: $env"
    
    # Get all sealed secrets in the namespace
    local sealed_secrets=$(kubectl get sealedsecrets -n "$namespace" -o jsonpath='{.items[*].metadata.name}')
    
    if [ -z "$sealed_secrets" ]; then
        echo "No sealed secrets found in namespace: $namespace"
        return 0
    fi
    
    for secret in $sealed_secrets; do
        echo "Rotating secret: $secret"
        
        # Get the current secret data
        kubectl get secret "$secret" -n "$namespace" -o yaml > "/tmp/${secret}-backup.yaml"
        
        # Delete and recreate (this forces regeneration of encrypted data)
        kubectl delete sealedsecret "$secret" -n "$namespace"
        
        # Wait a moment for cleanup
        sleep 2
        
        # Recreate from backup (you would typically update values here)
        echo "⚠️  Manual intervention required to update secret values for: $secret"
        echo "   Backup saved to: /tmp/${secret}-backup.yaml"
    done
    
    echo "✅ Secret rotation initiated for $env"
}

# Function to list secrets
list_secrets() {
    local env=$1
    local namespace="cicd-demo-${env}"
    
    echo "Listing secrets for environment: $env"
    echo "Namespace: $namespace"
    echo ""
    
    echo "=== Sealed Secrets ==="
    kubectl get sealedsecrets -n "$namespace" -o wide 2>/dev/null || echo "No sealed secrets found"
    
    echo ""
    echo "=== Regular Secrets ==="
    kubectl get secrets -n "$namespace" -o wide 2>/dev/null || echo "No secrets found"
}

# Function to backup secrets
backup_secrets() {
    local env=$1
    local namespace="cicd-demo-${env}"
    local backup_dir="/tmp/secrets-backup-${env}-$(date +%Y%m%d-%H%M%S)"
    
    echo "Backing up secrets for environment: $env"
    echo "Backup directory: $backup_dir"
    
    mkdir -p "$backup_dir"
    
    # Backup sealed secrets
    echo "Backing up sealed secrets..."
    kubectl get sealedsecrets -n "$namespace" -o yaml > "$backup_dir/sealed-secrets.yaml"
    
    # Backup regular secrets (excluding service account tokens)
    echo "Backing up regular secrets..."
    kubectl get secrets -n "$namespace" -o yaml \
        --field-selector type!=kubernetes.io/service-account-token > "$backup_dir/secrets.yaml"
    
    # Create a compressed archive
    tar -czf "${backup_dir}.tar.gz" -C "/tmp" "$(basename "$backup_dir")"
    rm -rf "$backup_dir"
    
    echo "✅ Secrets backup completed: ${backup_dir}.tar.gz"
    
    # Upload to cloud storage if configured
    if [ -n "${S3_BACKUP_BUCKET:-}" ]; then
        aws s3 cp "${backup_dir}.tar.gz" "s3://${S3_BACKUP_BUCKET}/secrets-backups/"
        echo "✅ Backup uploaded to S3"
    fi
}

# Main function
main() {
    check_kubeseal
    
    if [ $# -lt 1 ]; then
        usage
        exit 1
    fi
    
    local command=$1
    shift
    
    case $command in
        create-secret)
            if [ $# -lt 3 ]; then
                echo "Error: create-secret requires ENV SECRET_NAME KEY=VALUE [KEY=VALUE...]"
                usage
                exit 1
            fi
            validate_env "$1"
            create_secret "$@"
            ;;
        seal-secret)
            if [ $# -ne 2 ]; then
                echo "Error: seal-secret requires ENV SECRET_FILE"
                usage
                exit 1
            fi
            validate_env "$1"
            seal_secret "$1" "$2"
            ;;
        rotate-secrets)
            if [ $# -ne 1 ]; then
                echo "Error: rotate-secrets requires ENV"
                usage
                exit 1
            fi
            validate_env "$1"
            rotate_secrets "$1"
            ;;
        list-secrets)
            if [ $# -ne 1 ]; then
                echo "Error: list-secrets requires ENV"
                usage
                exit 1
            fi
            validate_env "$1"
            list_secrets "$1"
            ;;
        backup-secrets)
            if [ $# -ne 1 ]; then
                echo "Error: backup-secrets requires ENV"
                usage
                exit 1
            fi
            validate_env "$1"
            backup_secrets "$1"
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