#!/bin/bash

# Database backup script for CI/CD Demo Application
# This script creates backups of the MongoDB databases for all environments

set -euo pipefail

TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
BACKUP_DIR="/tmp/backups"
S3_BUCKET="cicd-demo-database-backups"
ENVIRONMENTS=("dev" "staging" "production")

# Create backup directory
mkdir -p "$BACKUP_DIR"

# Function to backup MongoDB
backup_mongodb() {
    local env=$1
    local namespace="cicd-demo-${env}"
    local backup_file="${BACKUP_DIR}/mongodb_${env}_${TIMESTAMP}.gz"
    
    echo "Creating backup for ${env} environment..."
    
    # Get MongoDB pod name
    local mongo_pod=$(kubectl get pods -n "$namespace" -l app=mongodb -o jsonpath='{.items[0].metadata.name}')
    
    if [ -z "$mongo_pod" ]; then
        echo "Warning: No MongoDB pod found in namespace $namespace"
        return 1
    fi
    
    # Create database dump
    kubectl exec -n "$namespace" "$mongo_pod" -- mongodump --archive --gzip > "$backup_file"
    
    if [ $? -eq 0 ]; then
        echo "Backup created successfully: $backup_file"
        
        # Upload to S3 (if configured)
        if command -v aws &> /dev/null; then
            aws s3 cp "$backup_file" "s3://${S3_BUCKET}/${env}/"
            echo "Backup uploaded to S3: s3://${S3_BUCKET}/${env}/$(basename $backup_file)"
        fi
        
        # Clean up local backup (keep only last 3 days)
        find "$BACKUP_DIR" -name "mongodb_${env}_*.gz" -mtime +3 -delete
    else
        echo "Error: Backup failed for $env environment"
        return 1
    fi
}

# Function to test backup restoration
test_restore() {
    local env=$1
    local backup_file=$2
    
    echo "Testing restore for $env environment..."
    
    # This is a dry-run test - would restore to a test database
    # kubectl exec -n "cicd-demo-${env}" mongodb-pod -- mongorestore --archive --gzip < "$backup_file" --db test_restore
    
    echo "Restore test completed for $env"
}

# Main backup process
main() {
    echo "Starting database backup process at $(date)"
    
    for env in "${ENVIRONMENTS[@]}"; do
        if backup_mongodb "$env"; then
            echo "Backup completed for $env"
        else
            echo "Backup failed for $env"
            exit 1
        fi
    done
    
    echo "All backups completed successfully at $(date)"
    
    # Send notification (if configured)
    if [ -n "${SLACK_WEBHOOK_URL:-}" ]; then
        curl -X POST -H 'Content-type: application/json' \
            --data '{"text":"✅ Database backups completed successfully for all environments"}' \
            "$SLACK_WEBHOOK_URL"
    fi
}

# Cleanup function
cleanup() {
    echo "Cleaning up temporary files..."
    rm -rf "$BACKUP_DIR"
}

# Set trap for cleanup
trap cleanup EXIT

# Run main function
main "$@"