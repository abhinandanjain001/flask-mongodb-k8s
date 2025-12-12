# Design Decisions and Architecture Document

## Executive Summary

This document details the architectural decisions, design patterns, and technical choices made for the Flask + MongoDB Kubernetes application.

---

## 1. Technology Stack Selection

### Why Flask?
- **Lightweight**: Minimal dependencies, small container size
- **Flexible**: Easy to extend and customize
- **Production-ready**: Proven in production with Gunicorn
- **Ecosystem**: Rich third-party extensions available
- **Learning curve**: Suitable for demonstration projects

### Why MongoDB?
- **Flexible Schema**: Document-based, suitable for varied data
- **Scalability**: Built-in replication and sharding
- **JSON-native**: Natural fit with Flask
- **Replica Sets**: Enables transactions and high availability
- **Operations**: Mature ecosystem for K8s deployment

### Why Kubernetes?
- **Orchestration**: Automatic container placement and management
- **Scaling**: Built-in horizontal pod autoscaling
- **Self-healing**: Automatic pod restart and replacement
- **Declarative**: Infrastructure as code approach
- **Industry standard**: Wide adoption and community support

---

## 2. Architecture Pattern: Microservices

### Service Decomposition

```
┌──────────────────────────────────────────────┐
│        Flask Application Service             │
│  (Stateless, Horizontally Scalable)         │
└──────────────────────┬───────────────────────┘
                       │
                       ▼
           ┌───────────────────────┐
           │   MongoDB Service     │
           │ (Stateful, Replicated)│
           └───────────────────────┘
```

**Benefits**:
1. **Separation of concerns**: Application logic separate from data storage
2. **Independent scaling**: Each component scales independently
3. **Technology diversity**: Can use different tech stacks per service
4. **Fault isolation**: Failure in one service doesn't cascade

### Stateless vs Stateful

**Flask Application (Stateless)**:
- No stored session state
- Can be replicated without data consistency issues
- Scales horizontally easily
- Multiple replicas behind load balancer

**MongoDB (Stateful)**:
- Persistent data storage
- Replica set for data consistency
- StatefulSet ensures stable identity
- Managed via PersistentVolumeClaims

---

## 3. Deployment Strategy

### Why Docker?

```dockerfile
# Multi-stage build for optimization
FROM python:3.11-slim as builder
# [Build stage with dependencies]

FROM python:3.11-slim
# [Runtime stage with only necessities]
```

**Advantages**:
- **Reproducibility**: Same image runs anywhere
- **Security**: Non-root user, minimal dependencies
- **Performance**: Multi-stage build reduces image size
- **Consistency**: Dev/Test/Prod use identical images

### Image Optimization

```
Layer 1: Base image (python:3.11-slim)    ~125MB
Layer 2: Security setup (non-root user)   +1MB
Layer 3: Application dependencies         +50MB
Layer 4: Application code                 +5MB
─────────────────────────────────────────────────
Total: ~180MB (production-optimized)
```

### Build Approach

```
┌─────────────────────────────────────────────────┐
│            Local Development                    │
│  - Docker Compose with volume mounts           │
│  - Auto-reload on code changes                 │
│  - Integrated logging and debugging            │
└─────────────────────────────────────────────────┘
                      ▼
┌─────────────────────────────────────────────────┐
│          Build Docker Image                     │
│  - Multi-stage build                           │
│  - Security hardening                          │
│  - Size optimization                           │
└─────────────────────────────────────────────────┘
                      ▼
┌─────────────────────────────────────────────────┐
│       Push to Container Registry                │
│  - Docker Hub, ECR, GCR, etc.                  │
└─────────────────────────────────────────────────┘
                      ▼
┌─────────────────────────────────────────────────┐
│       Kubernetes Deployment                     │
│  - ImagePullPolicy: IfNotPresent               │
│  - Rolling update strategy                     │
└─────────────────────────────────────────────────┘
```

---

## 4. Kubernetes Resource Architecture

### Namespace Isolation

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: flask-app
```

**Benefits**:
- **Logical separation**: Related resources in one namespace
- **Security**: Separate RBAC policies
- **Cost tracking**: Easy to attribute costs
- **Multi-tenancy**: Support multiple environments

### Configuration Management

#### ConfigMaps vs Secrets

| Aspect | ConfigMap | Secret |
|--------|-----------|--------|
| **Use case** | Non-sensitive config | Sensitive credentials |
| **Encoding** | Plain text | Base64 |
| **Size limit** | 1MB | 1MB |
| **Encryption** | At rest (optional) | At rest (if enabled) |
| **Update strategy** | Pod restart needed | Pod restart needed |

**Our implementation**:

```yaml
# ConfigMap: Non-sensitive
flask-config:
  MONGODB_DB_NAME: "app_db"
  FLASK_ENV: "production"

# Secret: Sensitive
mongodb-secret:
  MONGO_INITDB_ROOT_PASSWORD: "SecurePassword123!"
  MONGODB_URI: "mongodb://user:pass@host:27017/db"
```

#### Environment Variable Injection

```yaml
env:
  # From ConfigMap
  - name: MONGODB_DB_NAME
    valueFrom:
      configMapKeyRef:
        name: flask-config
        key: MONGODB_DB_NAME
  
  # From Secret
  - name: MONGODB_URI
    valueFrom:
      secretKeyRef:
        name: mongodb-secret
        key: MONGODB_URI
  
  # From Pod Metadata
  - name: POD_NAME
    valueFrom:
      fieldRef:
        fieldPath: metadata.name
```

---

## 5. MongoDB Architecture: StatefulSet vs Deployment

### Why StatefulSet?

| Feature | Deployment | StatefulSet |
|---------|-----------|-------------|
| **Pod Identity** | Random | Ordinal (0, 1, 2) |
| **Hostname** | Random | Stable |
| **DNS** | Load-balanced | Direct access |
| **Volume Lifecycle** | Detached on deletion | Persisted |
| **Use case** | Stateless apps | Databases, message queues |

### StatefulSet Lifecycle

```
1. Create StatefulSet
   └─> Creates Service (headless)
   └─> Creates PVCs (ordinal: mongodb-0, mongodb-1, etc.)

2. Pod Startup (Ordered)
   └─> Create Pod mongodb-0
   └─> Bind PVC mongodb-storage-mongodb-0
   └─> Pod ready → Create Pod mongodb-1
   └─> And so on...

3. Replica Set Initialization
   mongodb-0 becomes PRIMARY
   mongodb-1, mongodb-2 become SECONDARY

4. Data Persistence
   ├─> Data in /data/db persisted on PVC
   ├─> Config in /data/configdb persisted on PVC
   └─> PVCs survive pod deletion
```

### Persistent Volume Strategy

```
┌─────────────────────────────────────────────┐
│     PersistentVolumeClaim (PVC)             │
│  (Request for storage with specific class)  │
└────────────────────┬────────────────────────┘
                     │
                     ▼
┌─────────────────────────────────────────────┐
│     PersistentVolume (PV)                   │
│  (Actual storage resource)                  │
└────────────────────┬────────────────────────┘
                     │
                     ▼
┌─────────────────────────────────────────────┐
│     StorageClass (standard)                 │
│  (Storage provisioning rules)               │
└─────────────────────────────────────────────┘
```

**Separation of concerns**:
- Pod doesn't know about physical storage
- Storage provisioned automatically
- Can migrate between storage backends

### Separate PVCs for Different Purposes

```yaml
# PVC 1: MongoDB data
mongodb-storage-mongodb-0:
  size: 10Gi
  mountPath: /data/db
  purpose: Persistent user data and indexes

# PVC 2: MongoDB config
mongodb-config-mongodb-0:
  size: 1Gi
  mountPath: /data/configdb
  purpose: Replication configuration, metadata
```

**Advantages**:
- **Different SLOs**: Data can have higher redundancy
- **Independent backup**: Can backup critical data separately
- **Scalability**: Can increase independently
- **Performance**: Separate disk I/O streams

---

## 6. Flask Deployment: Replication & Scaling

### Deployment vs StatefulSet for Flask

```
Use Deployment because:
✓ Stateless application
✓ Pod order doesn't matter
✓ Don't need stable hostnames
✓ Faster scaling
✓ Better for horizontal scaling
```

### Replica Configuration

```yaml
spec:
  replicas: 3
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1        # Up to 4 pods during update
      maxUnavailable: 0  # Always have 3 available
```

**Lifecycle during rolling update**:

```
Initial: [Pod1] [Pod2] [Pod3]
         ────────────────── 3 available

Step 1:  [Pod1] [Pod2] [Pod3] [NewPod1]
         ──────────────────────────────── 4 running, 3 available

Step 2:  [Pod1] [Pod2] [NewPod2]
         ─────────────────────────────── 3 running, 3 available

Step 3:  [Pod1] [NewPod3]
         ───────────────────────────────── 2 running, 2 available

Step 4:  [NewPod1] [NewPod2] [NewPod3]
         ───────────────────────────────── 3 available, zero downtime
```

### Pod Anti-Affinity

```yaml
affinity:
  podAntiAffinity:
    preferredDuringSchedulingIgnoredDuringExecution:
    - weight: 100
      podAffinityTerm:
        labelSelector:
          matchExpressions:
          - key: app
            operator: In
            values:
            - flask-app
        topologyKey: kubernetes.io/hostname
```

**Benefits**:
- Distributes pods across different nodes
- Improves fault tolerance (node failure impacts only 1 pod)
- Better resource utilization
- `preferred` = don't block scheduling if anti-affinity can't be met

---

## 7. Service Architecture

### Service Types

```
┌───────────────────────────────────────────────────┐
│              LoadBalancer                         │
│  (External access, cloud provider integration)    │
│  Port 80 → 5000 (Flask)                          │
└──────────────────┬────────────────────────────────┘
                   │
┌──────────────────┴────────────────────────────────┐
│              ClusterIP                            │
│  (Internal service discovery)                     │
│  DNS: flask-service.flask-app.svc.cluster.local  │
│  Port 5000 → 5000 (Flask pods)                   │
└──────────────────┬────────────────────────────────┘
                   │
        ┌──────────┴──────────┬──────────┐
        │                     │          │
        ▼                     ▼          ▼
    [Flask1]            [Flask2]    [Flask3]
```

### MongoDB Headless Service

```yaml
spec:
  clusterIP: None  # Makes it headless
  selector:
    app: mongodb
```

**Purpose**:
- Direct pod access without load balancing
- Each pod gets its own DNS entry
- Pod ordering matters (mongodb-0 is first)
- Required for StatefulSet communication

**DNS entries**:
```
mongodb-0.mongodb-service.flask-app.svc.cluster.local
mongodb-1.mongodb-service.flask-app.svc.cluster.local
mongodb-2.mongodb-service.flask-app.svc.cluster.local
mongodb-service.flask-app.svc.cluster.local (resolves to all)
```

---

## 8. Health Checks & Probes

### Liveness Probe

```yaml
livenessProbe:
  httpGet:
    path: /health
    port: 5000
  initialDelaySeconds: 30  # Wait for startup
  periodSeconds: 10        # Check every 10s
  timeoutSeconds: 5        # Wait 5s for response
  failureThreshold: 3      # 3 failures → kill pod
```

**Purpose**: Detect hung/deadlocked applications and restart them

**Implementation in app**:
```python
@app.route('/health', methods=['GET'])
def health():
    return jsonify({'status': 'healthy'}), 200
```

### Readiness Probe

```yaml
readinessProbe:
  httpGet:
    path: /health/ready
    port: 5000
  initialDelaySeconds: 15  # Wait longer for dependencies
  periodSeconds: 5         # Check more frequently
  timeoutSeconds: 5
  failureThreshold: 2      # 2 failures → remove from service
```

**Purpose**: Determine if pod is ready to serve traffic

**Implementation in app**:
```python
@app.route('/health/ready', methods=['GET'])
def ready():
    try:
        db = get_db()
        db.admin.command('ping')  # Check MongoDB
        return jsonify({'status': 'ready'}), 200
    except:
        return jsonify({'status': 'not ready'}), 503
```

### Probe Configuration Strategy

| Probe | Initial Delay | Period | Timeout | Threshold | Purpose |
|-------|---------------|--------|---------|-----------|---------|
| **Liveness** | 30s | 10s | 5s | 3 | Kill stuck pods |
| **Readiness** | 15s | 5s | 5s | 2 | Remove from load balancer |
| **MongoDB** | 15s | 10s | 5s | 3 | Check DB availability |

---

## 9. Autoscaling Strategy

### HorizontalPodAutoscaler (HPA)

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

**Scaling formula**:
```
current_replicas × (current_metric / target_metric) = desired_replicas
```

**Example - CPU-based scaling**:
```
Current: 3 replicas at 84% CPU (target 70%)
desired_replicas = 3 × (84 / 70) = 3.6 ≈ 4 replicas

If 4 replicas, each gets ~63% (84% / 4 = 21% per pod to 84% total)
4 replicas × 21% = 84% → still above 70%
Might scale to 5 replicas
```

### Scaling Behavior Configuration

```yaml
behavior:
  scaleUp:
    stabilizationWindowSeconds: 60
    policies:
    - type: Percent
      value: 100       # Can double pod count per period
      periodSeconds: 30
  scaleDown:
    stabilizationWindowSeconds: 300
    policies:
    - type: Percent
      value: 50        # Can halve pod count per period
      periodSeconds: 60
```

**Strategy rationale**:
1. **Scale up fast**: React quickly to traffic spikes
2. **Scale down slow**: Prevent thrashing on temporary spikes
3. **Stabilization windows**: Avoid rapid oscillation

### Scaling Workflow

```
T=0s   Normal load, 3 pods
       CPU average: 50%
       Status: OK

T=10s  Load increases
       CPU average: 75%
       HPA: Exceeds 70% target → SCALE UP

T=20s  HPA action triggers
       desired_replicas = 3 × (75 / 70) ≈ 3.2 → 4 pods
       New pod starts launching

T=35s  New pod becomes ready
       Load spreads across 4 pods
       CPU average: 56% (75% / 4 pods)
       Status: OK

T=120s Load decreases
       CPU average: 40%
       HPA: Below 70% target

T=300s Stabilization window passed
       HPA: SCALE DOWN to 3 pods
```

---

## 10. Resource Management

### Resource Requests vs Limits

```yaml
resources:
  requests:
    cpu: 100m          # Guaranteed minimum
    memory: 128Mi       # Guaranteed minimum
  limits:
    cpu: 500m           # Maximum allowed
    memory: 512Mi       # Maximum allowed
```

| Aspect | Request | Limit |
|--------|---------|-------|
| **Guarantees** | Minimum resources | Maximum resources |
| **Scheduling** | Scheduler ensures availability | No scheduling impact |
| **Exceeding** | Pod blocked by scheduler | Pod throttled/OOMKilled |
| **Billing** | Charged based on request | |

### Resource Calculation

```
Flask Pod:
  Base OS: ~50MB
  Python + dependencies: ~80MB
  Flask application: ~5MB
  Working memory: ~20MB
  ─────────────
  Total needed: ~155MB

Configured request: 128Mi  (practical minimum)
Configured limit: 512Mi    (safety margin)

HPA Trigger: 
  80% of 128Mi = 102.4Mi per pod
  At 80% memory: pod getting full
  HPA scales up
```

### Node Resource Management

```
Node capacity: 4GB memory, 2 CPUs
Reserved (kubelet, system): 500MB, 200m CPU

Available for pods: 3.5GB memory, 1.8 CPUs

Pod requirements:
  Pod1: 128Mi request → Scheduled
  Pod2: 128Mi request → Scheduled
  Pod3: 128Mi request → Scheduled
  Pod4: 128Mi request → Scheduled
  ...until available resources exhausted

Node pressure:
  memory.available < 100Mi → eviction triggered
  pods terminated if requests exceeded
```

---

## 11. Data Persistence & Volumes

### Volume Lifecycle

```
Create StatefulSet
        ↓
Create PVC (volumeClaimTemplates)
        ↓
Bind to PV (auto-provisioned)
        ↓
Pod starts, volume mounted
        ↓
Data written to volume
        ↓
Pod terminates
        ↓
Volume persists (data safe!)
        ↓
New pod starts
        ↓
Volume re-mounted (same data)
```

### Storage Class

```yaml
storageClassName: standard
```

Platform-specific behavior:
- **AWS**: EBS volumes (gp2)
- **GCP**: Persistent disks (standard)
- **Azure**: Standard managed disks
- **Minikube**: hostPath volumes

### Data Backup Strategy

```
Daily backup:
  1. mongodump from mongodb-0
  2. Store in external storage (S3, GCS, etc.)
  3. Retention: 30 days
  4. Recovery time: ~5 minutes

Point-in-time recovery:
  - MongoDB oplog (17GB retention)
  - Can restore to any point in last 24 hours
  - Requires replica set (✓ configured)
```

---

## 12. Security Architecture

### Security Layers

```
Layer 1: Network
├─ Services restrict access
├─ No direct external access to MongoDB
└─ LoadBalancer only for Flask

Layer 2: Authentication
├─ MongoDB: Username/password in Secret
├─ Flask: API key support (expandable)
└─ kubectl: RBAC policies

Layer 3: Authorization
├─ RBAC: ServiceAccount + Role + RoleBinding
├─ MongoDB: User roles
└─ Flask: Endpoint access control

Layer 4: Container
├─ Non-root user (uid: 1000)
├─ Read-only root filesystem (where possible)
└─ Capability dropping (drop ALL)

Layer 5: Data
├─ Secrets in K8s Secret (can be encrypted at rest)
├─ TLS for MongoDB connections (future)
└─ Data encryption at rest (future)
```

### RBAC Implementation

```yaml
ServiceAccount: flask-app-sa
    ↓
Role: flask-app-role
  - Rules: pods.get, pods.list, services.get
    ↓
RoleBinding: flask-app-rolebinding
  - Links ServiceAccount to Role
```

### Non-Root User

```dockerfile
# Create user with UID 1000
RUN useradd -m -u 1000 appuser
USER appuser

# Prevents privilege escalation
# Container can't perform privileged operations
```

---

## 13. Monitoring & Observability

### Health Endpoint Strategy

```python
# Fast health check (for liveness)
@app.route('/health')
def health():
    return {'status': 'healthy'}  # O(1) operation

# Full readiness check
@app.route('/health/ready')
def ready():
    db.admin.command('ping')  # Checks dependencies
    # Ensures pod only receives traffic when ready

# Application metrics
@app.route('/api/stats')
def stats():
    return {
        'total_users': db.users.count(),
        'uptime': ...,
        'database': os.getenv('MONGODB_DB_NAME')
    }
```

### Logging Strategy

```
Application logs → Container stdout/stderr
                        ↓
Kubernetes captures logs
                        ↓
kubectl logs → Pod logs
        ↓
Log aggregation platform (ELK, Splunk, etc.)
        ↓
Dashboards, Alerting, Analysis
```

### Metrics Collection

```
Kubernetes metrics-server collects:
  - CPU usage per pod/node
  - Memory usage per pod/node
  - Pod restart count
  - ...

HPA consumes these metrics for scaling decisions
Prometheus scrapes via /metrics endpoint (future)
```

---

## 14. Development Workflow

### Local Development (Docker Compose)

```
1. Code change
   ↓
2. Docker Compose detects volume change
   ↓
3. Python reloads (development mode)
   ↓
4. Test in browser/curl
   ↓
5. Commit and push
```

### Production Deployment

```
1. Git push to main branch
   ↓
2. CI/CD pipeline triggers (optional)
   ↓
3. Tests run
   ↓
4. Docker build and push
   ↓
5. kubectl apply deployment with new image
   ↓
6. Rolling update begins
   ↓
7. Old pods gradually replaced
   ↓
8. New version serving traffic
```

---

## 15. Cost Optimization

### Resource Efficiency

| Optimization | Impact | Effort |
|--------------|--------|--------|
| Multi-stage Docker build | -20% image size | Low |
| Resource requests | Efficient bin packing | Low |
| HPA scaling | -40-60% compute | Medium |
| Pod disruption budgets | Stable costing | Medium |
| Reserved instances | -30% costs | High |

### Scaling Limits

```yaml
minReplicas: 3      # Never go below (availability)
maxReplicas: 10     # Cap costs
```

Prevents unbounded scaling from runaway load.

---

## Conclusion

This architecture balances:
- **Availability**: Multi-pod deployments, health checks
- **Scalability**: HPA, StatefulSets for databases
- **Reliability**: Persistent volumes, replica sets
- **Security**: RBAC, non-root users, secrets management
- **Observability**: Health endpoints, logging
- **Cost**: Resource limits, HPA, efficient images

The design follows Kubernetes best practices and is suitable for both learning and production deployments.
