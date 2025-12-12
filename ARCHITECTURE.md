# Architecture & Deployment Reference

## System Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                           KUBERNETES CLUSTER                                │
│                                                                             │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │                         NAMESPACE: flask-app                        │   │
│  │                                                                     │   │
│  │  ┌────────────────────────────────────────────────────────────┐    │   │
│  │  │                  NETWORK LAYER                             │    │   │
│  │  │                                                            │    │   │
│  │  │  ┌──────────────────────┐      ┌──────────────────────┐   │    │   │
│  │  │  │  LoadBalancer        │      │  ClusterIP Service   │   │    │   │
│  │  │  │  (External Access)   │      │  (Internal)          │   │    │   │
│  │  │  │  Port: 80 → 5000    │      │  Port: 5000 → 5000  │   │    │   │
│  │  │  └──────────┬───────────┘      └──────────┬───────────┘   │    │   │
│  │  │             │                             │              │    │   │
│  │  └─────────────┼─────────────────────────────┼──────────────┘    │   │
│  │                │                             │                  │   │
│  │  ┌─────────────▼──────────────────────────────▼──────────────┐   │   │
│  │  │              FLASK PODS (Deployment)                      │   │   │
│  │  │                                                           │   │   │
│  │  │  Pod1                   Pod2                   Pod3       │   │   │
│  │  │  ┌──────────────┐   ┌──────────────┐   ┌──────────────┐  │   │   │
│  │  │  │ Flask App    │   │ Flask App    │   │ Flask App    │  │   │   │
│  │  │  │ Container    │   │ Container    │   │ Container    │  │   │   │
│  │  │  │ (python:3.11)│   │ (python:3.11)│   │ (python:3.11)│  │   │   │
│  │  │  │              │   │              │   │              │  │   │   │
│  │  │  │ CPU: 100-500m│   │ CPU: 100-500m│   │ CPU: 100-500m│  │   │   │
│  │  │  │ Mem: 128-512Mi  │ Mem: 128-512Mi  │ Mem: 128-512Mi   │   │   │
│  │  │  │              │   │              │   │              │  │   │   │
│  │  │  │ Probes:      │   │ Probes:      │   │ Probes:      │  │   │   │
│  │  │  │ - Liveness   │   │ - Liveness   │   │ - Liveness   │  │   │   │
│  │  │  │ - Readiness  │   │ - Readiness  │   │ - Readiness  │  │   │   │
│  │  │  └──────┬───────┘   └──────┬───────┘   └──────┬───────┘  │   │   │
│  │  │         │                  │                  │          │   │   │
│  │  └─────────┼──────────────────┼──────────────────┼──────────┘   │   │
│  │            │                  │                  │              │   │
│  │  ┌─────────▼──────────────────▼──────────────────▼──────────┐   │   │
│  │  │  HorizontalPodAutoscaler (HPA)                          │   │   │
│  │  │  Min: 3 | Max: 10 | Target CPU: 70% | Target Mem: 80%│   │   │
│  │  └───────────────────────────────────────────────────────┘   │   │
│  │            │                                                  │   │
│  │  ┌─────────▼──────────────────────────────────────────────┐   │   │
│  │  │         MongoDB SERVICE (Headless)                     │   │   │
│  │  │     DNS: mongodb-service.flask-app.svc.cluster.local   │   │   │
│  │  │     mongodb-0.mongodb-service.flask-app.svc.cluster.local   │   │
│  │  └─────────┬──────────────────────────────────────────────┘   │   │
│  │            │                                                  │   │
│  │  ┌─────────▼──────────────────────────────────────────────┐   │   │
│  │  │     MONGODB POD (StatefulSet)                          │   │   │
│  │  │     mongodb-0                                         │   │   │
│  │  │                                                       │   │   │
│  │  │  Container (mongo:7.0)                              │   │   │
│  │  │  ├─ CPU: 250-500m                                   │   │   │
│  │  │  ├─ Memory: 256-512Mi                               │   │   │
│  │  │  ├─ Probes: Liveness & Readiness                    │   │   │
│  │  │  ├─ Auth: admin/password                            │   │   │
│  │  │  └─ Replica Set: rs0 (PRIMARY)                      │   │   │
│  │  │                                                       │   │   │
│  │  │  Volumes:                                            │   │   │
│  │  │  ├─ mongodb-storage (PVC 10Gi) → /data/db           │   │   │
│  │  │  └─ mongodb-config (PVC 1Gi) → /data/configdb       │   │   │
│  │  │                                                       │   │   │
│  │  └───────────────────────────────────────────────────────┘   │   │
│  │                                                               │   │
│  │  ┌────────────────────────────────────────────────────────┐   │   │
│  │  │         STORAGE LAYER                                 │   │   │
│  │  │                                                        │   │   │
│  │  │  PVC: mongodb-storage-mongodb-0 (10Gi)               │   │   │
│  │  │   └─► PV: StorageClass "standard"                    │   │   │
│  │  │                                                        │   │   │
│  │  │  PVC: mongodb-config-mongodb-0 (1Gi)                │   │   │
│  │  │   └─► PV: StorageClass "standard"                    │   │   │
│  │  │                                                        │   │   │
│  │  └────────────────────────────────────────────────────────┘   │   │
│  │                                                                │   │
│  │  ┌────────────────────────────────────────────────────────┐   │   │
│  │  │    CONFIGURATION LAYER                                │   │   │
│  │  │                                                        │   │   │
│  │  │  ConfigMap: flask-config                             │   │   │
│  │  │    - MONGODB_DB_NAME: app_db                         │   │   │
│  │  │    - FLASK_ENV: production                           │   │   │
│  │  │                                                        │   │   │
│  │  │  ConfigMap: mongodb-init-script                      │   │   │
│  │  │    - init-mongo.js (schema, indexes, data)           │   │   │
│  │  │                                                        │   │   │
│  │  │  Secret: mongodb-secret                              │   │   │
│  │  │    - MONGO_PASSWORD: ***                             │   │   │
│  │  │    - MONGODB_URI: mongodb://...                      │   │   │
│  │  │                                                        │   │   │
│  │  │  Secret: flask-secret                                │   │   │
│  │  │    - SECRET_KEY: ***                                 │   │   │
│  │  │                                                        │   │   │
│  │  └────────────────────────────────────────────────────────┘   │   │
│  │                                                                │   │
│  │  ┌────────────────────────────────────────────────────────┐   │   │
│  │  │    RBAC LAYER                                         │   │   │
│  │  │                                                        │   │   │
│  │  │  ServiceAccount: flask-app-sa                        │   │   │
│  │  │    └─► Role: flask-app-role                          │   │   │
│  │  │         ├─ pods: get, list                           │   │   │
│  │  │         └─ services: get, list                       │   │   │
│  │  │    └─► RoleBinding: flask-app-rolebinding            │   │   │
│  │  │                                                        │   │   │
│  │  └────────────────────────────────────────────────────────┘   │   │
│  │                                                                │   │
│  └────────────────────────────────────────────────────────────┘   │
│                                                                    │
└────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────────┐
│                          EXTERNAL ACCESS                                     │
│                                                                              │
│  Internet ──► LoadBalancer IP ──► Flask LoadBalancer Service                │
│                                    (Port 80 → 5000)                         │
│                                         ↓                                    │
│                                  ClusterIP Service                           │
│                                         ↓                                    │
│                                  Flask Deployment                           │
│                                  (Round-robin)                              │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Data Flow Diagram

```
USER REQUEST
    │
    ▼
┌─────────────────────────┐
│  LoadBalancer Service   │
│  (Port 80)              │
└────────────┬────────────┘
             │
    ┌────────┴────────┬───────────┬───────────┐
    │                 │           │           │
    ▼                 ▼           ▼           ▼
┌─────────┐       ┌─────────┐ ┌─────────┐ ┌─────────┐
│ Flask-1 │       │ Flask-2 │ │ Flask-3 │ │ Flask-N │
│ Pod 1   │       │ Pod 2   │ │ Pod 3   │ │ (Scaled)│
└────┬────┘       └────┬────┘ └────┬────┘ └────┬────┘
     │                 │           │           │
     └─────────────────┼───────────┼───────────┘
                       │
                  ┌────▼────┐
                  │ Validate │
                  │ Request  │
                  └────┬────┘
                       │
        ┌──────────────┼──────────────┐
        │              │              │
    CREATE         READ            UPDATE        DELETE
        │              │              │              │
        ▼              ▼              ▼              ▼
    ┌───────────────────────────────────────────────────┐
    │         MongoDB Query Execution                   │
    │                                                   │
    │  1. Authentication (admin user)                  │
    │  2. Schema Validation                            │
    │  3. Index Lookup                                 │
    │  4. Transaction (if applicable)                  │
    │  5. Write to Replica Set PRIMARY                │
    │  6. Replication to SECONDARY                     │
    │                                                   │
    └───────────────────┬────────────────────────────┘
                        │
        ┌───────────────┼───────────────┐
        │               │               │
    Data       Operation       Index
    Stored     Logged          Updated
        │               │               │
        ▼               ▼               ▼
    ┌─────────────────────────────────────┐
    │  Persistent Volumes (PVCs)          │
    │                                     │
    │  mongodb-storage-mongodb-0 (10Gi)   │
    │    └─► /data/db (persisted)        │
    │                                     │
    │  mongodb-config-mongodb-0 (1Gi)    │
    │    └─► /data/configdb (persisted)  │
    │                                     │
    └─────────────────────────────────────┘
        │
        ▼
    ┌─────────────────┐
    │   Response      │
    │   Generated     │
    │   JSON + HTTP   │
    │   Status Code   │
    └────────┬────────┘
             │
             ▼
    ┌──────────────────┐
    │  Return to User  │
    │  (through LB)    │
    └──────────────────┘
```

---

## Scaling Lifecycle

```
TIME    CPU    REPLICAS    STATUS
────────────────────────────────────────────────────
0-10s   15%    3           ✓ Normal operation
        |      [A][B][C]
        |
10-20s  25%    3           ✓ Slight increase in load
        |      [A][B][C]
        |
20-30s  45%    3           ⚠ Load increasing
        |      [A][B][C]
        |
30-40s  65%    3           ⚠ Still under 70% threshold
        |      [A][B][C]
        |
40-50s  78%    3→4         🔄 SCALE UP triggered
        |      [A][B][C][D]  (new pod launching)
        |
50-60s  50%    4           ✓ Balanced load
        |      [A][B][C][D]
        |
60-70s  52%    5           🔄 Additional scaling
        |      [A][B][C][D][E]
        |
70-80s  72%    5           ⚠ Peak load
        |      [A][B][C][D][E]
        |
80-120s 55%    5           ✓ Stable at higher load
        |      [A][B][C][D][E]
        |
120-180s 35%   5           ⏱ Waiting for stabilization window
         |     [A][B][C][D][E]  (300 seconds needed)
         |
180-240s 25%   5→4         🔄 SCALE DOWN begins
         |     [A][B][C][D]
         |
240-300s 18%   4→3         🔄 Continue scaling down
         |     [A][B][C]
         |
300+s   12%    3           ✓ Back to minimum replicas
         |     [A][B][C]

Scale Up Policy:
  ├─ Stabilization: 60 seconds
  ├─ Max increase: 100% per period (can double)
  └─ Period: 30 seconds

Scale Down Policy:
  ├─ Stabilization: 300 seconds (5 minutes)
  ├─ Max decrease: 50% per period (can halve)
  └─ Period: 60 seconds
```

---

## Deployment Sequence

```
PHASE 1: PREPARATION
├─ Check prerequisites (kubectl, docker, storage)
├─ Create project directories
├─ Build Docker image
└─ Prepare manifests

PHASE 2: NAMESPACE & CONFIGURATION
├─ Create namespace "flask-app"
├─ Apply ConfigMap "flask-config"
├─ Apply Secret "mongodb-secret"
├─ Apply Secret "flask-secret"
└─ Apply ConfigMap "mongodb-init-script"

PHASE 3: DATABASE SETUP
├─ Create Service "mongodb-service" (headless)
├─ Create StatefulSet "mongodb"
│  ├─ Create PVC "mongodb-storage-mongodb-0"
│  ├─ Create PVC "mongodb-config-mongodb-0"
│  ├─ Pull mongo:7.0 image
│  ├─ Launch Pod "mongodb-0"
│  └─ Wait for ready (health probe: RUNNING + Readiness)
├─ Initialize replica set
├─ Run schema validation
├─ Create indexes
└─ Insert sample data

PHASE 4: FLASK APPLICATION
├─ Create ServiceAccount "flask-app-sa"
├─ Create Role "flask-app-role"
├─ Create RoleBinding "flask-app-rolebinding"
├─ Create Service "flask-service" (ClusterIP)
├─ Create Service "flask-loadbalancer" (LoadBalancer)
├─ Create Deployment "flask-app"
│  ├─ Pull flask-mongodb-app:latest image
│  ├─ Launch Pod 1 "flask-app-xxxxx"
│  │  ├─ Mount /tmp volume
│  │  ├─ Set environment variables
│  │  ├─ Start Gunicorn server
│  │  ├─ Liveness probe (HTTP /health)
│  │  └─ Readiness probe (HTTP /health/ready)
│  ├─ Launch Pod 2 "flask-app-yyyyy"
│  └─ Launch Pod 3 "flask-app-zzzzz"
├─ All pods connected to MongoDB
└─ Wait for deployment ready (3/3 replicas running)

PHASE 5: AUTOSCALING
├─ Create HPA "flask-app-hpa"
│  ├─ Target CPU: 70%
│  ├─ Target Memory: 80%
│  ├─ Min replicas: 3
│  ├─ Max replicas: 10
│  ├─ Scale up: 100% per 30s
│  └─ Scale down: 50% per 60s (with 300s stabilization)
├─ Metrics server begins collecting metrics
└─ HPA starts monitoring and scaling

PHASE 6: VERIFICATION
├─ Check all resources: kubectl get all
├─ Verify pods running
├─ Test health endpoints
├─ Test API endpoints
├─ Verify database connectivity
├─ Check HPA status
└─ Run full test suite

STATUS: ✅ READY FOR PRODUCTION
```

---

## Pod Lifecycle During Rolling Update

```
INITIAL STATE:
Pod1 (Running) → Pod2 (Running) → Pod3 (Running)
3 available

UPDATE TRIGGERED (maxSurge=1, maxUnavailable=0):

Step 1: Launch NewPod1
├─ Pod1 (Running)
├─ Pod2 (Running)
├─ Pod3 (Running)
└─ NewPod1 (Launching)
   Status: 3 available (new pod not ready yet)

Step 2: NewPod1 becomes ready
├─ Pod1 (Running)
├─ Pod2 (Running)
├─ Pod3 (Running) → Start terminating
└─ NewPod1 (Ready)
   Status: 3 available (Pod3 in grace period)

Step 3: Pod3 terminated, launch NewPod2
├─ Pod1 (Running)
├─ Pod2 (Running)
└─ NewPod2 (Launching)
└─ NewPod1 (Ready)
   Status: 2 available

Step 4: Pod1 terminated, launch NewPod3
├─ Pod2 (Running)
└─ NewPod1 (Ready)
└─ NewPod3 (Launching)
└─ NewPod2 (Launching)
   Status: 1 available (temporary dip but brief)

Step 5: NewPod2 ready
├─ Pod2 (Running)
├─ NewPod1 (Ready)
├─ NewPod2 (Ready)
└─ NewPod3 (Launching)
   Status: 2 available

Step 6: Pod2 terminated, NewPod3 ready
├─ NewPod1 (Ready)
├─ NewPod2 (Ready)
└─ NewPod3 (Ready)
   Status: 3 available (all updated, zero downtime!)

RESULT: ✅ Zero downtime deployment complete
```

---

## Resource Allocation

```
NODE (4GB memory, 2 CPUs available)
├─────────────────────────────────────────────────
│
│  ┌─ RESERVED (kubelet, system pods)
│  │  ├─ Memory: 500Mi
│  │  └─ CPU: 200m
│  │
│  │  ┌─ Flask Pod 1
│  │  │  ├─ Request: 128Mi, 100m
│  │  │  ├─ Limit: 512Mi, 500m
│  │  │  └─ Actual: ~160Mi (with overhead)
│  │  │
│  │  ├─ Flask Pod 2
│  │  │  ├─ Request: 128Mi, 100m
│  │  │  ├─ Limit: 512Mi, 500m
│  │  │  └─ Actual: ~160Mi (with overhead)
│  │  │
│  │  ├─ Flask Pod 3
│  │  │  ├─ Request: 128Mi, 100m
│  │  │  ├─ Limit: 512Mi, 500m
│  │  │  └─ Actual: ~160Mi (with overhead)
│  │  │
│  │  ├─ MongoDB Pod
│  │  │  ├─ Request: 256Mi, 250m
│  │  │  ├─ Limit: 512Mi, 500m
│  │  │  └─ Actual: ~380Mi (with overhead)
│  │
│  └─ AVAILABLE: ~2.7GB, ~1.35 CPUs
│
├─────────────────────────────────────────────────
Total Used: ~1.3GB, ~650m CPU
Total Available: ~2.7GB, ~1.35 CPUs

Bin Packing:
✓ Efficiently scheduled
✓ No wasted resources
✓ Room for scaling to 4-5 more Flask pods
```

---

## Health Check Timeline

```
POD STARTUP:

0s   │ Container starts
     │ Entrypoint: gunicorn ...
     │
5s   │ Flask app initializes
     │ MongoDB connection pool created
     │
15s  │ Liveness probe STARTS (initialDelaySeconds: 30)
     │ (Pod marked as "Not Running" until liveness succeeds)
     │
     │ Readiness probe STARTS (initialDelaySeconds: 15)
     │ Checks: curl /health/ready → MongoDB ping
     │ (Pod not added to service until readiness succeeds)
     │
20s  │ Readiness probe succeeds
     │ Pod endpoints: ADDED to service
     │ ↓ Traffic can now be routed here
     │
30s  │ Liveness probe succeeds
     │ Pod status: RUNNING
     │ ↓ Container considered healthy
     │
Periodic checks every 10s (liveness) and 5s (readiness)

FAILURE SCENARIO:

POD CRASHING:
├─ Readiness probe fails (MongoDB unreachable)
│  └─ Endpoint REMOVED from service
│     ↓ No new traffic routed here
│
├─ Liveness probe fails 3 times in a row
│  └─ Container RESTARTED
│     ↓ Pod gets fresh start
│
├─ Repeated failures (pod restarting loop)
│  └─ Kubernetes marks pod as "CrashLoopBackOff"
│     ↓ Waits before retry, prevents log spam
```

---

This comprehensive architecture demonstrates enterprise-grade Kubernetes deployment patterns.
