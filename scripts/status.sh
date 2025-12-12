#!/bin/bash

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

NAMESPACE="flask-app"

echo -e "${BLUE}================================${NC}"
echo -e "${BLUE}Flask MongoDB K8s Status Check${NC}"
echo -e "${BLUE}================================${NC}\n"

# Check namespace
echo -e "${YELLOW}1. Namespace Status:${NC}"
if kubectl get namespace $NAMESPACE &> /dev/null; then
    echo -e "${GREEN}✓ Namespace exists${NC}"
else
    echo -e "${RED}✗ Namespace not found${NC}"
    exit 1
fi

# Check MongoDB StatefulSet
echo -e "\n${YELLOW}2. MongoDB Status:${NC}"
MONGO_READY=$(kubectl get statefulset mongodb -n $NAMESPACE -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
MONGO_DESIRED=$(kubectl get statefulset mongodb -n $NAMESPACE -o jsonpath='{.spec.replicas}' 2>/dev/null)
if [ "$MONGO_READY" == "$MONGO_DESIRED" ] && [ -n "$MONGO_READY" ]; then
    echo -e "${GREEN}✓ MongoDB is ready ($MONGO_READY/$MONGO_DESIRED replicas)${NC}"
else
    echo -e "${RED}✗ MongoDB is not ready (Ready: $MONGO_READY, Desired: $MONGO_DESIRED)${NC}"
fi

# Check Flask Deployment
echo -e "\n${YELLOW}3. Flask Deployment Status:${NC}"
FLASK_READY=$(kubectl get deployment flask-app -n $NAMESPACE -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
FLASK_DESIRED=$(kubectl get deployment flask-app -n $NAMESPACE -o jsonpath='{.spec.replicas}' 2>/dev/null)
if [ "$FLASK_READY" == "$FLASK_DESIRED" ] && [ -n "$FLASK_READY" ]; then
    echo -e "${GREEN}✓ Flask app is ready ($FLASK_READY/$FLASK_DESIRED replicas)${NC}"
else
    echo -e "${YELLOW}⚠ Flask app replicas: Ready $FLASK_READY/$FLASK_DESIRED${NC}"
fi

# Check Services
echo -e "\n${YELLOW}4. Services:${NC}"
kubectl get svc -n $NAMESPACE --no-headers

# Check Pods
echo -e "\n${YELLOW}5. Pods Status:${NC}"
kubectl get pods -n $NAMESPACE --no-headers

# Check HPA
echo -e "\n${YELLOW}6. HPA Status:${NC}"
kubectl get hpa -n $NAMESPACE

# Check for errors in recent pods
echo -e "\n${YELLOW}7. Recent Pod Events:${NC}"
kubectl get events -n $NAMESPACE --sort-by='.lastTimestamp' | tail -10

# Check resource usage
echo -e "\n${YELLOW}8. Resource Usage:${NC}"
kubectl top nodes 2>/dev/null || echo "Metrics server not available"
kubectl top pods -n $NAMESPACE 2>/dev/null || echo "Metrics server not available"

# Test API connectivity
echo -e "\n${YELLOW}9. Testing API Connectivity:${NC}"
FLASK_POD=$(kubectl get pod -l app=flask-app -n $NAMESPACE -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
if [ -n "$FLASK_POD" ]; then
    echo -e "Testing health endpoint on pod: $FLASK_POD"
    kubectl exec -it $FLASK_POD -n $NAMESPACE -- curl -s http://localhost:5000/health | python -m json.tool 2>/dev/null || echo "Failed to reach health endpoint"
else
    echo -e "${RED}✗ No Flask pods found${NC}"
fi

echo -e "\n${BLUE}================================${NC}"
echo -e "${BLUE}Status check completed${NC}"
echo -e "${BLUE}================================${NC}\n"
