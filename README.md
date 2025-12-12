# Flask + MongoDB Kubernetes Application

A production-grade Flask application with MongoDB integration, deployed on Kubernetes with proper authentication, volumes, autoscaling, and monitoring capabilities.

## Table of Contents

1. [Architecture Overview](#architecture-overview)
2. [Project Structure](#project-structure)
3. [Local Development](#local-development)
4. [Kubernetes Deployment](#kubernetes-deployment)
5. [Design Choices](#design-choices)
6. [Testing & Verification](#testing--verification)
7. [Troubleshooting](#troubleshooting)
8. [API Documentation](#api-documentation)

---

## Architecture Overview

### Components

```
┌─────────────────────────────────────────────────────────────┐
│                    Kubernetes Cluster                       │
├─────────────────────────────────────────────────────────────┤
│                                                               │
│  ┌─────────────────┐              ┌─────────────────────┐  │
│  │  LoadBalancer   │              │  Flask Deployment   │  │
│  │  Service        │◄─────────────┤  (3+ Replicas)      │  │
│  │  (External)     │              │                     │  │
│  └─────────────────┘              │  - CPU: 100m-500m   │  │
│                                   │  - Memory: 128-512Mi│  │
│                                   │  - Liveness Probe   │  │
│                                   │  - Readiness Probe  │  │
│                                   └──────────┬──────────┘  │
│                                              │              │
│                                        HPA (3-10 pods)      │
│                                              │              │
│  ┌─────────────────────────────────────────┴───────────┐  │
│  │          Flask ClusterIP Service                    │  │
│  └─────────────────────────────────────────┬───────────┘  │
│                                            │              │
│  ┌────────────────────────────────────────┴────────────┐  │
│  │     MongoDB StatefulSet                            │  │
│  │     (1 Pod + Headless Service)                     │  │
│  │                                                     │  │
│  │  - PVC for /data/db (10Gi)                        │  │
│  │  - PVC for /data/configdb (1Gi)                   │  │
│  │  - Replica Set initialized                        │  │
│  │  - Authentication enabled                         │  │
│  │  - Collections with schema validation             │  │
│  └────────────────────────────────────────────────────┘  │
│                                                               │
│  ConfigMaps & Secrets:                                       │
│  - flask-config (database name, environment)                │
│  - mongodb-secret (credentials, connection URI)             │
│  - flask-secret (app secrets)                               │
│                                                               │
└─────────────────────────────────────────────────────────────┘
```

### Key Features

- **Multi-pod Flask Deployment**: 3 replicas by default, scales up to 10
- **StatefulSet MongoDB**: Persistent data with replica set support
- **Persistent Volumes**: Separate PVCs for data and config
- **Authentication**: Secrets for MongoDB and Flask credentials
- **Health Checks**: Liveness and readiness probes for reliability
- **Resource Management**: CPU and memory limits/requests
- **HPA**: Horizontal Pod Autoscaler based on CPU/Memory metrics
- **Security**: Non-root users, RBAC, pod security policies
- **Networking**: Service discovery via DNS
- **Monitoring**: Built-in health endpoints

---

## Project Structure

```
flask-mongodb-k8s/
├── app/                                    # Flask application
│   ├── main.py                            # Main Flask app with MongoDB integration
│   ├── wsgi.py                            # WSGI entry point for production
│   ├── requirements.txt                   # Python dependencies
│   └── .env.example                       # Environment variables example
│
├── kubernetes/                             # Kubernetes manifests
│   ├── 00-namespace.yaml                  # Namespace definition
│   ├── 01-configmap-secrets.yaml          # ConfigMaps and Secrets
│   │
│   ├── mongodb/
│   │   ├── 01-mongodb-statefulset.yaml    # MongoDB StatefulSet, PVCs, Services
│   │   └── 02-mongodb-init-script.yaml    # Database initialization script
│   │
│   └── flask/
│       └── 01-flask-deployment.yaml       # Flask Deployment, Services, HPA, RBAC
│
├── scripts/                                # Deployment and utility scripts
│   ├── deploy.sh                          # Main deployment script
│   ├── cleanup.sh                         # Remove all resources
│   ├── status.sh                          # Check deployment status
│   ├── load-test.sh                       # Load testing for autoscaling
│   └── init-mongo.js                      # MongoDB initialization script
│
├── tests/                                  # Testing scripts
│   ├── api-test.sh                        # API endpoint testing
│   ├── mongodb-test.sh                    # MongoDB integration tests
│   └── k8s-verify.sh                      # Kubernetes deployment verification
│
├── Dockerfile                              # Production Docker image
├── docker-compose.yml                      # Local development setup
├── .dockerignore                           # Files to exclude from Docker build
├── .gitignore                              # Git ignore rules
└── README.md                               # This file
```

---

## Local Development

### Prerequisites

- Docker and Docker Compose
- Python 3.8+
- MongoDB

### Setup

1. **Clone the repository**:
   ```bash
   cd flask-mongodb-k8s
   ```

2. **Start local environment with Docker Compose**:
   ```bash
   docker-compose up -d
   ```

3. **Wait for services to be ready**:
   ```bash
   docker-compose ps
   docker logs flask_app_local
   ```

4. **Test the API**:
   ```bash
   curl http://localhost:5000/health
   curl http://localhost:5000/api/stats
   ```

5. **Create a user**:
   ```bash
   curl -X POST http://localhost:5000/api/users \
     -H "Content-Type: application/json" \
     -d '{"name":"John Doe","email":"john@example.com","phone":"+1-234-567-8901"}'
   ```

### Environment Variables

Create a `.env` file in the `app` directory:

```
MONGODB_URI=mongodb://admin:password@mongodb:27017/app_db
MONGODB_DB_NAME=app_db
FLASK_ENV=development
```

### Development Commands

```bash
# Stop services
docker-compose down

# View logs
docker-compose logs -f flask-app
docker-compose logs -f mongodb

# Access MongoDB shell
docker-compose exec mongodb mongosh -u admin -p password

# Rebuild image
docker-compose build --no-cache
```

---

## Kubernetes Deployment

### Prerequisites

- Kubernetes cluster (1.21+)
- kubectl configured
- Metrics server installed (for HPA)
- Container runtime support
- At least 2GB free memory

### Quick Start

1. **Make scripts executable**:
   ```bash
   chmod +x scripts/*.sh
   chmod +x tests/*.sh
   ```

2. **Build and push Docker image** (skip if using pre-built):
   ```bash
   docker build -t flask-mongodb-app:latest -f Dockerfile .
   
   # If using remote registry
   docker tag flask-mongodb-app:latest your-registry/flask-mongodb-app:latest
   docker push your-registry/flask-mongodb-app:latest
   ```

3. **Deploy to Kubernetes**:
   ```bash
   ./scripts/deploy.sh
   ```

   The script will:
   - Create the namespace
   - Apply ConfigMaps and Secrets
   - Deploy MongoDB StatefulSet
   - Deploy Flask application
   - Configure autoscaling

4. **Check deployment status**:
   ```bash
   ./scripts/status.sh
   ```

### Manual Deployment Steps

If you prefer to deploy manually:

```bash
# 1. Create namespace and ConfigMaps/Secrets
kubectl apply -f kubernetes/00-namespace.yaml
kubectl apply -f kubernetes/01-configmap-secrets.yaml

# 2. Deploy MongoDB
kubectl apply -f kubernetes/mongodb/02-mongodb-init-script.yaml
kubectl apply -f kubernetes/mongodb/01-mongodb-statefulset.yaml

# 3. Wait for MongoDB to be ready
kubectl wait --for=condition=ready pod -l app=mongodb -n flask-app --timeout=300s

# 4. Deploy Flask application
kubectl apply -f kubernetes/flask/01-flask-deployment.yaml

# 5. Wait for Flask to be ready
kubectl wait --for=condition=available deployment/flask-app -n flask-app --timeout=300s
```

### Access the Application

**Port Forward (local development)**:
```bash
kubectl port-forward svc/flask-service 5000:5000 -n flask-app
# Access: http://localhost:5000
```

**LoadBalancer Service** (cloud environments):
```bash
kubectl get svc flask-loadbalancer -n flask-app
# Use the EXTERNAL-IP returned
```

**Through proxy** (Minikube):
```bash
minikube service flask-loadbalancer -n flask-app
```

### Useful kubectl Commands

```bash
# Check resources in namespace
kubectl get all -n flask-app

# View detailed pod status
kubectl describe pod <pod-name> -n flask-app

# Check logs
kubectl logs deployment/flask-app -n flask-app
kubectl logs deployment/flask-app -n flask-app --tail=100 -f

# Access MongoDB pod
kubectl exec -it mongodb-0 -n flask-app -- mongosh -u admin -p

# Check HPA metrics
kubectl get hpa flask-app-hpa -n flask-app --watch

# Manually scale deployment
kubectl scale deployment flask-app --replicas=5 -n flask-app

# Check resource usage
kubectl top nodes
kubectl top pods -n flask-app

# Edit resources
kubectl edit deployment flask-app -n flask-app
```

---

## Design Choices

### 1. **Architecture Decisions**

#### Flask + Gunicorn + MongoDB
- **Flask**: Lightweight, flexible, suitable for microservices
- **Gunicorn**: Production WSGI server with multi-worker support
- **MongoDB**: Document-based DB, flexible schema, great with JSON

#### Separate ConfigMaps and Secrets
- **ConfigMaps**: Store non-sensitive configuration (database name, environment)
- **Secrets**: Store sensitive data (credentials, connection strings)
- Enables configuration management without rebuilding images

### 2. **MongoDB Design**

#### StatefulSet with Persistent Volumes
- **StatefulSet**: Ensures stable pod identities and ordinal ordering
- **Headless Service**: Enables direct pod-to-pod communication
- **PVCs**: Persistent storage for data and config
- **Replica Set**: Enables transactions and data redundancy

**Why StatefulSet for MongoDB?**
- Stable hostname: `mongodb-0.mongodb-service.flask-app.svc.cluster.local`
- Persistent identity across restarts
- Ordered pod initialization
- Better suited for databases than regular deployments

#### Schema Validation
- JSON Schema validation in MongoDB
- Ensures data consistency
- Reduces application-level validation overhead

#### Indexes
- Email index (unique): Fast lookups, prevents duplicates
- Created_at index: Enables time-based queries
- Text index on name: Enables full-text search

### 3. **Flask Deployment Design**

#### Rolling Update Strategy
```yaml
strategy:
  type: RollingUpdate
  rollingUpdate:
    maxSurge: 1        # Max pods exceeding desired count
    maxUnavailable: 0  # Zero downtime deployment
```

#### Pod Anti-Affinity
- Distributes pods across different nodes
- Improves availability and fault tolerance
- `preferredDuringSchedulingIgnoredDuringExecution` allows scheduling even if anti-affinity can't be satisfied

#### Resource Management
- **Requests**: Guaranteed resources (100m CPU, 128Mi memory)
- **Limits**: Maximum allowed resources (500m CPU, 512Mi memory)
- Prevents resource starvation and OOM situations

#### Health Checks

**Liveness Probe**:
- HTTP GET to `/health`
- Restarts unhealthy pods
- Initial delay: 30s, period: 10s

**Readiness Probe**:
- HTTP GET to `/health/ready` (checks MongoDB connectivity)
- Removes unready pods from service endpoints
- Initial delay: 15s, period: 5s

### 4. **Autoscaling Design**

#### HorizontalPodAutoscaler (HPA v2)
```yaml
metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70
  - type: Resource
    resource:
      name: memory
      target:
        type: Utilization
        averageUtilization: 80
```

- Scales based on CPU (70%) and Memory (80%)
- Minimum 3 replicas for availability
- Maximum 10 replicas for cost control

#### Scaling Behavior
- **Scale Up**: Fast response (30 seconds), allows 100% increase
- **Scale Down**: Conservative (5 minutes stabilization), 50% reduction

**Why different behaviors?**
- Quick scale-up handles traffic spikes
- Slow scale-down prevents thrashing on temporary load decrease

### 5. **Security Considerations**

#### Non-Root Users
- Flask: UID 1000
- MongoDB: UID 999
- Prevents privilege escalation attacks

#### RBAC
- ServiceAccount for Flask pods
- Role with minimal permissions (list pods, get services)
- RoleBinding connects ServiceAccount to Role

#### Secrets Management
- Never include secrets in images
- Mounted as environment variables
- Can be encrypted at rest (with proper K8s configuration)

#### Network Policies
- Default: Pod-to-pod communication allowed
- LoadBalancer: External traffic to Flask only
- Can be restricted further with NetworkPolicies

### 6. **Data Persistence**

#### PVC Strategy
- MongoDB storage: 10Gi (main data)
- MongoDB config: 1Gi (configuration)
- StorageClass: "standard" (platform-dependent)

**Why separate PVCs?**
- Different scaling needs
- Easier to backup/restore independently
- Can use different storage classes

#### Volume Lifecycle
- StatefulSets use volumeClaimTemplates
- PVCs created per pod ordinal (mongodb-storage-mongodb-0)
- PVCs persist even if StatefulSet is deleted

### 7. **Networking Design**

#### Services

**MongoDB Service**:
- Type: ClusterIP (None - headless)
- No load balancing (direct pod access)
- DNS: `mongodb-0.mongodb-service.flask-app.svc.cluster.local`

**Flask ClusterIP Service**:
- Internal service discovery
- Load balances across all replicas
- DNS: `flask-service.flask-app.svc.cluster.local:5000`

**Flask LoadBalancer Service**:
- External access (in cloud environments)
- Routes to Flask service
- Exposes port 80 (maps to 5000)

### 8. **Configuration Management**

#### Environment Variables
- From ConfigMaps: Non-sensitive settings
- From Secrets: Sensitive credentials
- From fieldRef: Pod metadata (name, namespace)

```yaml
env:
  - name: MONGODB_URI
    valueFrom:
      secretKeyRef:
        name: mongodb-secret
        key: MONGODB_URI
```

#### Why not ConfigFiles?
- Environment variables simpler for 12-factor apps
- Easier to override per environment
- Works well with container orchestration

### 9. **Monitoring & Observability**

#### Health Endpoints
- `/health`: Basic liveness check (always responds)
- `/health/ready`: MongoDB connectivity check (readiness indicator)
- `/api/stats`: Application metrics (pod count, etc.)

#### Logging
- Gunicorn access/error logs to stdout/stderr
- Container logs available via `kubectl logs`
- Can be aggregated with ELK, Prometheus, Loki, etc.

---

## Testing & Verification

### 1. **Verify Kubernetes Deployment**

```bash
./tests/k8s-verify.sh
```

Checks:
- All resources exist
- Pods are running
- Resource requests/limits configured
- Security contexts set
- Probes configured
- RBAC in place

### 2. **Test API Endpoints**

```bash
# Port-forward first
kubectl port-forward svc/flask-service 5000:5000 -n flask-app &

# Run tests
./tests/api-test.sh http://localhost:5000
```

Tests:
- Health check
- User CRUD operations
- Error handling (404, 409, 400)
- Data validation
- Database operations

### 3. **Test MongoDB Integration**

```bash
./tests/mongodb-test.sh
```

Tests:
- MongoDB connectivity
- Replica set status
- Database initialization
- Sample data insertion
- Index creation
- Authentication
- Persistent volume usage

### 4. **Autoscaling Test**

Generate load and watch autoscaling:

```bash
# Terminal 1: Watch HPA
kubectl get hpa flask-app-hpa -n flask-app --watch

# Terminal 2: Run load test
./scripts/load-test.sh 120
```

Observes:
- Pod count increases as CPU/memory increases
- Pod count decreases after load stops
- Scales between min (3) and max (10) replicas

### 5. **Manual API Testing**

```bash
# Get stats
curl http://localhost:5000/api/stats

# Create user
curl -X POST http://localhost:5000/api/users \
  -H "Content-Type: application/json" \
  -d '{"name":"Test User","email":"test@example.com","phone":"+1-234-567-8901"}'

# List users
curl http://localhost:5000/api/users?page=1&per_page=5

# Get specific user
curl http://localhost:5000/api/users/{user_id}

# Update user
curl -X PUT http://localhost:5000/api/users/{user_id} \
  -H "Content-Type: application/json" \
  -d '{"phone":"+1-555-555-5555"}'

# Delete user
curl -X DELETE http://localhost:5000/api/users/{user_id}
```

---

## Troubleshooting

### Common Issues

#### 1. MongoDB pod stuck in pending

**Problem**: `mongodb-0` pod in pending state

**Solutions**:
```bash
# Check PVC creation
kubectl get pvc -n flask-app

# Check for errors
kubectl describe pod mongodb-0 -n flask-app

# Check node resources
kubectl describe nodes

# Check storage class availability
kubectl get storageclass
```

#### 2. Flask app can't connect to MongoDB

**Problem**: Flask pods crash or show connection errors

**Solutions**:
```bash
# Check MongoDB pod is ready
kubectl get pod mongodb-0 -n flask-app

# Test connectivity from Flask pod
kubectl exec -it <flask-pod> -n flask-app -- \
  nc -zv mongodb-0.mongodb-service.flask-app.svc.cluster.local 27017

# Check secret values
kubectl get secret mongodb-secret -n flask-app -o jsonpath='{.data.MONGODB_URI}' | base64 -d

# Verify connection string syntax
# Format: mongodb://user:pass@host:port/db?authSource=admin
```

#### 3. HPA not scaling

**Problem**: Pods not scaling despite high resource usage

**Solutions**:
```bash
# Check metrics server
kubectl get deployment metrics-server -n kube-system

# Check HPA status
kubectl describe hpa flask-app-hpa -n flask-app

# Check if metrics are available
kubectl top pods -n flask-app

# Check HPA events
kubectl get events -n flask-app | grep HPA

# Debug: set verbosity
kubectl set env statefulset/metrics-server -n kube-system v=2
```

**Install metrics server** (if not present):
```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

#### 4. LoadBalancer service stuck in pending

**Problem**: `EXTERNAL-IP` shows as `<pending>`

**Solutions**:
```bash
# This is normal in minikube - use:
minikube service flask-loadbalancer -n flask-app

# For local testing, use port-forward instead:
kubectl port-forward svc/flask-loadbalancer 80:80 -n flask-app

# In cloud providers, may take a few minutes
# Check cloud provider load balancer status
```

#### 5. Pod crashes on startup

**Problem**: Flask pod keeps restarting

**Solutions**:
```bash
# Check logs
kubectl logs <flask-pod> -n flask-app
kubectl logs <flask-pod> -n flask-app --previous

# Check events
kubectl describe pod <flask-pod> -n flask-app

# Check resource availability
kubectl top node

# Check readiness probe delay
# May need to increase initialDelaySeconds in deployment
```

#### 6. Permission denied errors

**Problem**: MongoDB authentication failures

**Solutions**:
```bash
# Verify credentials in secret
kubectl get secret mongodb-secret -n flask-app -o yaml

# Decode values
kubectl get secret mongodb-secret -n flask-app -o \
  jsonpath='{.data.MONGO_INITDB_ROOT_PASSWORD}' | base64 -d

# Check MongoDB logs
kubectl logs mongodb-0 -n flask-app

# Reinitialize MongoDB (warning: data loss)
kubectl delete pod mongodb-0 -n flask-app
```

### Debugging Commands

```bash
# Get detailed pod information
kubectl get pods -n flask-app -o wide
kubectl describe pod <pod-name> -n flask-app

# Check logs with filtering
kubectl logs deployment/flask-app -n flask-app --all-containers=true
kubectl logs <pod-name> -n flask-app -c flask-app

# Access pod shell (if image has shell)
kubectl exec -it <pod-name> -n flask-app -- /bin/bash
kubectl exec -it <pod-name> -n flask-app -- sh

# Port forward for debugging
kubectl port-forward pod/<pod-name> 5000:5000 -n flask-app

# Check resource constraints
kubectl describe node <node-name>
kubectl top node <node-name>
kubectl top pod <pod-name> -n flask-app

# Check events
kubectl get events -n flask-app --sort-by='.lastTimestamp'
kubectl describe events -n flask-app

# Debug network connectivity
kubectl exec -it <flask-pod> -n flask-app -- nc -zv mongodb-service 27017
kubectl exec -it <flask-pod> -n flask-app -- curl -v http://mongodb-service:27017
```

---

## API Documentation

### Base URL
```
http://localhost:5000  (local)
http://<LoadBalancer-IP>  (Kubernetes)
```

### Endpoints

#### 1. Health Check

**GET** `/health`

Returns basic health status.

Response:
```json
{
  "status": "healthy",
  "timestamp": "2024-01-15T10:30:00.000000"
}
```

---

#### 2. Readiness Probe

**GET** `/health/ready`

Checks MongoDB connectivity. Used for readiness probe.

Response:
```json
{
  "status": "ready",
  "timestamp": "2024-01-15T10:30:00.000000"
}
```

---

#### 3. Get Statistics

**GET** `/api/stats`

Returns application statistics.

Response:
```json
{
  "total_users": 42,
  "database": "app_db",
  "timestamp": "2024-01-15T10:30:00.000000"
}
```

---

#### 4. Create User

**POST** `/api/users`

Create a new user.

Request:
```json
{
  "name": "John Doe",
  "email": "john@example.com",
  "phone": "+1-234-567-8901"
}
```

Response (201):
```json
{
  "_id": "507f1f77bcf86cd799439011",
  "name": "John Doe",
  "email": "john@example.com",
  "phone": "+1-234-567-8901",
  "created_at": "2024-01-15T10:30:00.000000",
  "updated_at": "2024-01-15T10:30:00.000000"
}
```

Errors:
- `400`: Missing required fields
- `409`: Email already exists

---

#### 5. List Users

**GET** `/api/users?page=1&per_page=10`

List all users with pagination.

Query Parameters:
- `page` (int): Page number (default: 1)
- `per_page` (int): Records per page (default: 10)

Response:
```json
{
  "data": [
    {
      "_id": "507f1f77bcf86cd799439011",
      "name": "John Doe",
      "email": "john@example.com",
      "phone": "+1-234-567-8901",
      "created_at": "2024-01-15T10:30:00.000000",
      "updated_at": "2024-01-15T10:30:00.000000"
    }
  ],
  "pagination": {
    "page": 1,
    "per_page": 10,
    "total": 42,
    "pages": 5
  }
}
```

---

#### 6. Get User

**GET** `/api/users/{user_id}`

Get a specific user by ID.

Parameters:
- `user_id` (string): MongoDB ObjectId

Response:
```json
{
  "_id": "507f1f77bcf86cd799439011",
  "name": "John Doe",
  "email": "john@example.com",
  "phone": "+1-234-567-8901",
  "created_at": "2024-01-15T10:30:00.000000",
  "updated_at": "2024-01-15T10:30:00.000000"
}
```

Errors:
- `404`: User not found

---

#### 7. Update User

**PUT** `/api/users/{user_id}`

Update user information.

Request (any or all fields):
```json
{
  "name": "Jane Doe",
  "email": "jane@example.com",
  "phone": "+1-555-555-5555"
}
```

Response:
```json
{
  "_id": "507f1f77bcf86cd799439011",
  "name": "Jane Doe",
  "email": "jane@example.com",
  "phone": "+1-555-555-5555",
  "created_at": "2024-01-15T10:30:00.000000",
  "updated_at": "2024-01-15T10:30:01.000000"
}
```

Errors:
- `400`: Invalid request body
- `404`: User not found
- `409`: Email already exists

---

#### 8. Delete User

**DELETE** `/api/users/{user_id}`

Delete a user.

Response (200):
```json
{
  "message": "User deleted successfully"
}
```

Errors:
- `404`: User not found

---

### Error Responses

All errors return appropriate HTTP status codes with error messages:

```json
{
  "error": "Description of the error"
}
```

Common error codes:
- `400`: Bad Request (invalid JSON, missing fields)
- `404`: Not Found (endpoint or resource not found)
- `409`: Conflict (duplicate email)
- `500`: Internal Server Error (server-side issue)
- `503`: Service Unavailable (MongoDB not ready)

---

## Advanced Topics

### Scaling Configuration

Edit the deployment to change replica counts:

```bash
# Edit deployment
kubectl edit deployment flask-app -n flask-app

# Edit HPA
kubectl edit hpa flask-app-hpa -n flask-app

# Manual scaling
kubectl scale deployment flask-app --replicas=5 -n flask-app
```

### Updating Application Code

1. Update code in `app/main.py`
2. Rebuild image: `docker build -t flask-mongodb-app:v2 -f Dockerfile .`
3. Push to registry: `docker push your-registry/flask-mongodb-app:v2`
4. Update deployment image tag in `kubernetes/flask/01-flask-deployment.yaml`
5. Apply: `kubectl apply -f kubernetes/flask/01-flask-deployment.yaml`

Rolling update will automatically replace pods.

### Backup and Restore

**Backup MongoDB data**:
```bash
# Create backup
kubectl exec mongodb-0 -n flask-app -- \
  mongodump -u admin -p $MONGO_PASSWORD --archive=/tmp/backup.archive
kubectl cp flask-app/mongodb-0:/tmp/backup.archive ./backup.archive
```

**Restore MongoDB data**:
```bash
kubectl cp ./backup.archive flask-app/mongodb-0:/tmp/backup.archive
kubectl exec mongodb-0 -n flask-app -- \
  mongorestore -u admin -p $MONGO_PASSWORD --archive=/tmp/backup.archive
```

---

## Production Considerations

1. **Use secret management**: HashiCorp Vault, AWS Secrets Manager, etc.
2. **Enable pod security policies**: Restrict pod capabilities
3. **Use network policies**: Control traffic between pods
4. **Enable audit logging**: Track all API calls
5. **Use private container registries**: Secure image storage
6. **Implement resource quotas**: Prevent resource exhaustion
7. **Use persistent backup**: Regular MongoDB backups
8. **Monitor and alert**: Prometheus, Grafana, AlertManager
9. **Use ingress controller**: For advanced routing (Nginx, Traefik)
10. **Implement service mesh**: Istio for traffic management, security

---

## License

MIT License

## Author

Your Name / Team Name

---

**Last Updated**: January 2024
**Kubernetes Version**: 1.21+
**MongoDB Version**: 7.0
**Python Version**: 3.11
