# Quick Start Guide

## 5-Minute Quick Start

### Local Development (Docker Compose)

```bash
# 1. Navigate to project
cd flask-mongodb-k8s

# 2. Start services
docker-compose up -d

# 3. Wait for MongoDB to be ready
docker-compose logs -f mongodb | grep "waiting for connections"

# 4. Test API
curl http://localhost:5000/health

# 5. Create a user
curl -X POST http://localhost:5000/api/users \
  -H "Content-Type: application/json" \
  -d '{"name":"John Doe","email":"john@example.com"}'

# 6. Stop services
docker-compose down
```

---

## Kubernetes Deployment (20 minutes)

### Prerequisites

```bash
# Check Kubernetes is running
kubectl cluster-info

# Verify metrics server (for autoscaling)
kubectl get deployment metrics-server -n kube-system

# If missing, install:
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

### Deploy

```bash
# 1. Make scripts executable
chmod +x scripts/*.sh tests/*.sh

# 2. Build Docker image
docker build -t flask-mongodb-app:latest -f Dockerfile .

# 3. Deploy
./scripts/deploy.sh

# 4. Wait for deployment (watch logs)
./scripts/status.sh
```

### Access Application

```bash
# Port forward for local access
kubectl port-forward svc/flask-service 5000:5000 -n flask-app

# Test in another terminal
curl http://localhost:5000/api/stats
```

### Verify Everything Works

```bash
# Run all tests
./tests/k8s-verify.sh
./tests/api-test.sh http://localhost:5000
```

### Cleanup

```bash
./scripts/cleanup.sh
```

---

## Project Structure Overview

```
flask-mongodb-k8s/
├── app/                          # Flask application
│   ├── main.py                  # API endpoints
│   ├── requirements.txt          # Dependencies
│   └── .env.example              # Environment template
│
├── kubernetes/                   # Kubernetes manifests
│   ├── mongodb/                 # MongoDB deployment
│   ├── flask/                   # Flask deployment
│   └── *.yaml                   # ConfigMaps, Secrets, Namespace
│
├── scripts/                      # Deployment & utility scripts
│   ├── deploy.sh                # Main deployment
│   ├── cleanup.sh               # Remove all resources
│   ├── status.sh                # Check status
│   └── load-test.sh             # Test autoscaling
│
├── tests/                        # Test scripts
│   ├── api-test.sh              # API testing
│   ├── mongodb-test.sh          # DB testing
│   └── k8s-verify.sh            # K8s verification
│
├── Dockerfile                    # Production image
├── docker-compose.yml            # Local dev setup
├── README.md                     # Full documentation
├── DESIGN.md                     # Architecture details
└── DEPLOYMENT.md                 # Deployment guide
```

---

## Key Commands

### Development

```bash
# Start local environment
docker-compose up -d

# View logs
docker-compose logs -f flask-app
docker-compose logs -f mongodb

# Stop services
docker-compose down
```

### Deployment

```bash
# Deploy
./scripts/deploy.sh

# Check status
./scripts/status.sh

# Cleanup
./scripts/cleanup.sh
```

### Testing

```bash
# Verify Kubernetes setup
./tests/k8s-verify.sh

# Test API endpoints (requires port-forward first)
./tests/api-test.sh http://localhost:5000

# Test MongoDB
./tests/mongodb-test.sh

# Load test for autoscaling
./scripts/load-test.sh 120
```

### Kubernetes Operations

```bash
# View all resources
kubectl get all -n flask-app

# View pods
kubectl get pods -n flask-app --watch

# View logs
kubectl logs deployment/flask-app -n flask-app -f

# Port forward
kubectl port-forward svc/flask-service 5000:5000 -n flask-app

# Access MongoDB shell
kubectl exec -it mongodb-0 -n flask-app -- \
  mongosh -u admin -p <password> --authenticationDatabase admin

# Check autoscaling
kubectl get hpa -n flask-app --watch

# Check resource usage
kubectl top pods -n flask-app
kubectl top nodes
```

---

## API Quick Reference

```bash
# Base URL
BASE_URL="http://localhost:5000"

# Health check
curl $BASE_URL/health

# Get stats
curl $BASE_URL/api/stats

# Create user
curl -X POST $BASE_URL/api/users \
  -H "Content-Type: application/json" \
  -d '{"name":"John","email":"john@example.com","phone":"+1-234-567-8901"}'

# List users
curl "$BASE_URL/api/users?page=1&per_page=5"

# Get user
curl $BASE_URL/api/users/{user_id}

# Update user
curl -X PUT $BASE_URL/api/users/{user_id} \
  -H "Content-Type: application/json" \
  -d '{"phone":"+1-555-555-5555"}'

# Delete user
curl -X DELETE $BASE_URL/api/users/{user_id}
```

---

## Troubleshooting

### Pod won't start
```bash
kubectl describe pod <pod-name> -n flask-app
kubectl logs <pod-name> -n flask-app
```

### Can't connect to MongoDB
```bash
kubectl exec -it <flask-pod> -n flask-app -- \
  nc -zv mongodb-0.mongodb-service.flask-app.svc.cluster.local 27017
```

### HPA not scaling
```bash
kubectl get hpa flask-app-hpa -n flask-app
kubectl describe hpa flask-app-hpa -n flask-app
kubectl top pods -n flask-app
```

### LoadBalancer stuck on "pending"
```bash
# Use port-forward instead
kubectl port-forward svc/flask-loadbalancer 80:80 -n flask-app
```

---

## Next Steps

1. **Understand the architecture**: Read [DESIGN.md](DESIGN.md)
2. **Learn deployment details**: Read [DEPLOYMENT.md](DEPLOYMENT.md)
3. **Full documentation**: Read [README.md](README.md)
4. **Explore the code**: Check [app/main.py](app/main.py)
5. **Customize**: Modify application logic as needed

---

## Getting Help

- Check logs: `kubectl logs -f deployment/flask-app -n flask-app`
- Run tests: `./tests/k8s-verify.sh`
- Check status: `./scripts/status.sh`
- Read docs: `README.md`, `DESIGN.md`, `DEPLOYMENT.md`

---

**Happy Deploying! 🚀**
