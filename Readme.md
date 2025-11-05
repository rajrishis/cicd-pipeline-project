# 🚀 Production-Ready CI/CD Pipeline

Enterprise-grade CI/CD pipeline with comprehensive security, monitoring, logging, backup, and GitOps capabilities.

## 🏗️ Architecture Overview

```
GitHub Actions (CI) → Jenkins (CD) → Kubernetes
    ↓                      ↓              ↓
Security Scanning    Automated Tests   Multi-Environment
Performance Tests    Docker Build      Auto-scaling
Container Registry   Health Checks     Monitoring
                    Notifications      Logging
                                      Backup
                                      GitOps
```

## ✨ Production Features

- 🔐 **Enterprise Security**: RBAC, NetworkPolicies, Sealed Secrets, Pod Security Standards
- 📊 **Full Observability**: Prometheus, Grafana, EFK Stack, Jaeger Tracing
- 🔄 **GitOps**: ArgoCD for declarative deployment management
- 🛡️ **Backup & Recovery**: Velero cluster backups, automated database backups
- 🌐 **Ingress & TLS**: NGINX Ingress with automatic cert-manager certificates
- 🏗️ **Multi-Environment**: Dev, Staging, Production with proper isolation
- 🔍 **Health Monitoring**: Startup, liveness, readiness probes with auto-healing
- 📈 **Auto-scaling**: HPA with custom metrics and resource optimization

## 📋 Prerequisites

### Required Tools
- **Kubernetes cluster** (1.23+) - EKS, GKE, AKS, or local (minikube/kind)
- **kubectl** configured for your cluster
- **Helm 3.x**
- **Docker** (for local builds)
- **Git**

### Optional Tools
- **kubeseal** (for sealed secrets)
- **argocd CLI** (for GitOps management)
- **velero CLI** (for backup management)

### Cluster Requirements
- **Minimum Resources**: 4 CPU cores, 8GB RAM
- **Recommended**: 8 CPU cores, 16GB RAM
- **Storage**: 50GB+ for logs and metrics
- **Load Balancer**: For ingress controller (cloud provider or MetalLB)

## 🚀 Installation Guide

### Step 1: Clone Repository

```bash
git clone https://github.com/your-org/cicd-pipeline-project.git
cd cicd-pipeline-project
```

### Step 2: Pre-Installation Configuration

#### A. Update Domain Configuration
```bash
# Replace example.com with your domain throughout the project
find . -name "*.yml" -o -name "*.yaml" | xargs sed -i 's/example\.com/your-domain.com/g'

# Update email for Let's Encrypt certificates
sed -i 's/your-email@example.com/your-actual-email@your-domain.com/g' k8s/ingress/cert-manager.yml
```

#### B. Configure Container Registry
```bash
# Update container registry in GitHub Actions
sed -i 's/ghcr.io\/rajrishis/your-registry\/your-org/g' .github/workflows/ci.yml

# Update container registry in Jenkinsfile
sed -i 's/ghcr.io\/rajrishis/your-registry\/your-org/g' Jenkinsfile
```

### Step 3: Set Up GitHub Repository Secrets

Go to **GitHub Repository → Settings → Secrets and Variables → Actions** and add:

```bash
# CI/CD Integration
JENKINS_URL=https://your-jenkins-server.com
JENKINS_USER=your-jenkins-username
JENKINS_TOKEN=your-jenkins-api-token

# Code Coverage
CODECOV_TOKEN=your-codecov-token

# Notifications
SLACK_WEBHOOK=https://hooks.slack.com/services/YOUR/SLACK/WEBHOOK
```

### Step 4: Installation Options

#### Option A: Complete Production Setup (Recommended)

```bash
# Make setup script executable
chmod +x scripts/setup-complete-pipeline.sh

# Run complete installation
./scripts/setup-complete-pipeline.sh

# This installs ALL components:
# - Security (RBAC, NetworkPolicies, Sealed Secrets)
# - Monitoring (Prometheus, Grafana)
# - Logging (Elasticsearch, Fluentd, Kibana, Jaeger)
# - Ingress (NGINX Ingress Controller, cert-manager)
# - GitOps (ArgoCD)
# - Backup (Velero)
# - Applications (dev/staging/production environments)
```

#### Option B: Component-by-Component Installation

```bash
# Install individual components
./scripts/setup-complete-pipeline.sh --security      # Security components
./scripts/setup-complete-pipeline.sh --monitoring    # Prometheus + Grafana
./scripts/setup-complete-pipeline.sh --logging       # EFK + Jaeger
./scripts/setup-complete-pipeline.sh --gitops        # ArgoCD
./scripts/setup-complete-pipeline.sh --apps          # Applications only

# Combine multiple components
./scripts/setup-complete-pipeline.sh --security --monitoring --apps
```

#### Option C: Manual Step-by-Step Installation

```bash
# 1. Create namespaces
kubectl apply -f k8s/namespaces.yml
kubectl apply -f k8s/monitoring/namespace.yml

# 2. Install security components
kubectl apply -f k8s/security/rbac.yml
kubectl apply -f k8s/security/network-policies.yml
kubectl apply -f k8s/security/pod-security-policies.yml
kubectl apply -f k8s/secrets/sealed-secrets-controller.yml

# 3. Install ingress controller
kubectl apply -f k8s/ingress/nginx-ingress-controller.yml
kubectl apply -f k8s/ingress/cert-manager.yml

# 4. Install monitoring
kubectl apply -f k8s/monitoring/rbac.yml
kubectl apply -f k8s/monitoring/prometheus/
kubectl apply -f k8s/monitoring/grafana/

# 5. Install logging
kubectl apply -f k8s/logging/

# 6. Install GitOps
kubectl apply -f k8s/gitops/

# 7. Deploy applications
kubectl apply -f config/environments/dev/
kubectl apply -f config/environments/staging/
kubectl apply -f config/environments/production/
```

### Step 5: Post-Installation Configuration

#### A. DNS Configuration
```bash
# Get ingress controller external IP
kubectl get service ingress-nginx-controller -n ingress-nginx

# Configure DNS records to point to this IP:
# argocd.your-domain.com
# grafana.your-domain.com
# kibana.your-domain.com
# api.your-domain.com
# staging-api.your-domain.com
```

#### B. Access Credentials
```bash
# Get ArgoCD admin password
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d

# Default Grafana credentials
# Username: admin
# Password: admin123 (change immediately!)
```

## 🔧 Local Development

### Run Application Locally

```bash
# Install dependencies
npm install

# Run in development mode
npm run dev

# Run tests
npm test
npm run test:integration
npm run test:performance

# Build application
npm run build

# Security audit
npm run security:audit

# Lint code
npm run lint
npm run lint:fix
```

### Run with Docker

```bash
# Build and run locally
npm run docker:build
npm run docker:run

# Or use docker-compose
docker-compose up
```

### Local Kubernetes Testing

```bash
# Use minikube or kind for local testing
minikube start --cpus=4 --memory=8192

# Deploy to local cluster
./scripts/setup-complete-pipeline.sh

# Port forward for local access
kubectl port-forward -n argocd service/argocd-server 8080:443
kubectl port-forward -n monitoring service/grafana 3000:3000
```

## 🔄 CI/CD Pipeline Workflow

### GitHub Actions (Continuous Integration)

1. **Security Scan**: Trivy filesystem scan
2. **Unit Tests**: Jest with coverage reporting
3. **Integration Tests**: API endpoint testing
4. **Performance Tests**: Artillery load testing
5. **Security Audit**: npm audit for vulnerabilities
6. **Docker Build**: Multi-platform container build
7. **Container Scan**: Trivy container security scan
8. **Registry Push**: Push to GitHub Container Registry
9. **Deploy Trigger**: Trigger Jenkins for staging/production

### Jenkins Pipeline (Continuous Deployment)

1. **Checkout**: Pull latest code from Git
2. **Docker Build**: Build application container
3. **Image Testing**: Verify container functionality
4. **Security Scan**: Critical vulnerability check (fails on HIGH/CRITICAL)
5. **Registry Push**: Push to production registry
6. **Kubernetes Deploy**: Rolling deployment with health checks
7. **Health Verification**: Comprehensive application health checks
8. **Auto-Rollback**: Automatic rollback on deployment failure
9. **Notification**: Slack notifications for all events

### GitOps Workflow (ArgoCD)

1. **Git Repository**: Source of truth for configurations
2. **ArgoCD Sync**: Automatic detection of configuration changes
3. **Drift Detection**: Identifies manual changes in cluster
4. **Self-Healing**: Automatically corrects configuration drift
5. **Multi-Environment**: Separate ArgoCD applications per environment

## 📊 Monitoring & Observability

### Access Dashboards

```bash
# Grafana (Metrics & Alerting)
https://grafana.your-domain.com
Username: admin
Password: admin123

# Kibana (Logs)
https://kibana.your-domain.com

# Jaeger (Tracing)
https://jaeger.your-domain.com

# ArgoCD (GitOps)
https://argocd.your-domain.com
Username: admin
Password: [run command above to get password]

# Prometheus (Raw Metrics)
https://prometheus.your-domain.com
```

### Application Endpoints

```bash
# Production
https://api.your-domain.com/health
https://api.your-domain.com/health/detailed
https://api.your-domain.com/health/ready
https://api.your-domain.com/health/live

# Staging
https://staging-api.your-domain.com/health

# Development (internal)
http://dev-api.internal.your-domain.com/health
```

### Key Metrics to Monitor

- **Application**: Response time, error rate, throughput
- **Infrastructure**: CPU, memory, disk, network
- **Kubernetes**: Pod status, deployments, services
- **Security**: Failed logins, policy violations, certificate expiry

## 🗂️ Project Structure

```
cicd-pipeline-project/
├── 📁 .github/workflows/          # GitHub Actions CI pipeline
│   └── ci.yml                     # Main CI workflow
├── 📁 config/environments/        # Environment-specific configurations
│   ├── dev/app.yaml              # Development environment
│   ├── staging/app.yaml          # Staging environment
│   └── production/app.yaml       # Production environment
├── 📁 k8s/                       # Kubernetes manifests
│   ├── monitoring/               # Prometheus, Grafana
│   ├── logging/                  # EFK stack, Jaeger
│   ├── security/                 # RBAC, NetworkPolicies
│   ├── secrets/                  # Sealed secrets
│   ├── ingress/                  # NGINX, cert-manager
│   ├── backup/                   # Velero configuration
│   └── gitops/                   # ArgoCD setup
├── 📁 scripts/                   # Automation scripts
│   ├── setup-complete-pipeline.sh   # Main setup script
│   ├── disaster-recovery.sh         # Recovery procedures
│   ├── backup-database.sh           # Database backup
│   └── manage-secrets.sh            # Secret management
├── 📁 src/                       # Application source code
│   ├── index.js                  # Main application
│   ├── health.js                 # Health check endpoints
│   └── routes/api.js             # API routes
├── 📁 tests/                     # Test suites
│   ├── app.test.js              # Unit tests
│   ├── integration/             # Integration tests
│   └── performance/             # Performance tests
├── Jenkinsfile                   # Jenkins pipeline definition
├── Dockerfile                    # Container build instructions
├── docker-compose.yml           # Local development setup
├── package.json                 # Node.js dependencies
└── PRODUCTION-READY-GUIDE.md    # Detailed production guide
```

## 🔒 Security Features

### Network Security
- **NetworkPolicies**: Micro-segmentation between namespaces
- **Ingress Security**: Rate limiting, IP whitelisting, security headers
- **TLS Everywhere**: Automatic certificate management

### Pod Security
- **Pod Security Standards**: Restricted security contexts
- **RBAC**: Least-privilege access control
- **Service Accounts**: Minimal permissions per component

### Secrets Management
- **Sealed Secrets**: GitOps-friendly encrypted secrets
- **Automatic Rotation**: Service account token rotation
- **Audit Logging**: Comprehensive access logs

### Compliance
- **Resource Quotas**: Prevent resource exhaustion
- **Limit Ranges**: Enforce resource constraints
- **Admission Controllers**: Policy enforcement

## 🗃️ Backup & Disaster Recovery

### Automated Backups

```bash
# Database backups (daily)
./scripts/backup-database.sh

# Cluster backups (Velero)
velero backup create manual-backup --include-namespaces cicd-demo-production

# Verify backups
velero backup get
```

### Disaster Recovery Procedures

```bash
# Health check
./scripts/disaster-recovery.sh health-check production

# Application rollback
./scripts/disaster-recovery.sh rollback production

# Database restore
./scripts/disaster-recovery.sh restore-db production /path/to/backup.gz

# Full cluster restore
./scripts/disaster-recovery.sh restore-app production 20231201_140000

# Emergency scaling
./scripts/disaster-recovery.sh scale production 0  # Scale down
./scripts/disaster-recovery.sh scale production 3  # Scale up
```

## 🛠️ Maintenance & Operations

### Regular Maintenance Tasks

```bash
# Update application image
kubectl set image deployment/cicd-demo-app cicd-demo-app=new-image:tag -n cicd-demo-production

# Scale application
kubectl scale deployment cicd-demo-app --replicas=5 -n cicd-demo-production

# Check resource usage
kubectl top nodes
kubectl top pods --all-namespaces

# Certificate status
kubectl get certificates --all-namespaces

# Backup verification
velero backup describe backup-name
```

### Troubleshooting Commands

```bash
# Check pod logs
kubectl logs -f deployment/cicd-demo-app -n cicd-demo-production

# Debug pod issues
kubectl describe pod <pod-name> -n <namespace>

# Network connectivity test
kubectl exec -it <pod-name> -n <namespace> -- nslookup <service-name>

# Check ingress status
kubectl get ingress --all-namespaces
kubectl describe ingress <ingress-name> -n <namespace>

# ArgoCD application status
kubectl get applications -n argocd
```

## 🔧 Customization

### Environment Variables
Update configurations in `config/environments/*/app.yaml`:
- Database connections
- API endpoints
- Resource limits
- Replica counts

### Custom Metrics
Add Prometheus metrics to your application:
```javascript
const prometheus = require('prom-client');
const httpRequestDuration = new prometheus.Histogram({
  name: 'http_request_duration_seconds',
  help: 'Duration of HTTP requests in seconds',
  labelNames: ['method', 'route', 'status']
});
```

### Custom Alerts
Add Grafana alerts in `k8s/monitoring/grafana/grafana-config.yml`

### Custom Dashboards
Import dashboards via Grafana UI or add to config maps

## 📞 Support & Documentation

### Additional Resources
- 📖 [Production-Ready Guide](PRODUCTION-READY-GUIDE.md) - Comprehensive production documentation
- 🔧 [Kubernetes Documentation](https://kubernetes.io/docs/)
- 🚀 [ArgoCD Documentation](https://argo-cd.readthedocs.io/)
- 📊 [Prometheus Documentation](https://prometheus.io/docs/)
- 🛡️ [Security Best Practices](https://kubernetes.io/docs/concepts/security/)

### Getting Help
- 🐛 **Issues**: Create GitHub issues for bugs
- 💬 **Discussions**: Use GitHub discussions for questions
- 📧 **Email**: platform-team@your-company.com

## 📝 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---

🎉 **Ready to deploy enterprise-grade CI/CD?** Run `./scripts/setup-complete-pipeline.sh` to get started!