#!/bin/bash

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
NAMESPACE="flask-app"
FLASK_IMAGE="flask-mongodb-app:latest"
REGISTRY="${REGISTRY:-localhost:5000}"

echo -e "${BLUE}================================${NC}"
echo -e "${BLUE}Flask MongoDB K8s Deployment${NC}"
echo -e "${BLUE}================================${NC}\n"

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check prerequisites
echo -e "${YELLOW}Checking prerequisites...${NC}"

if ! command_exists kubectl; then
    echo -e "${RED}✗ kubectl is not installed${NC}"
    exit 1
fi
echo -e "${GREEN}✓ kubectl is installed${NC}"

if ! command_exists docker; then
    echo -e "${RED}✗ docker is not installed${NC}"
    exit 1
fi
echo -e "${GREEN}✓ docker is installed${NC}"

# Get kubeconfig context
CURRENT_CONTEXT=$(kubectl config current-context)
echo -e "${GREEN}✓ Current kubectl context: $CURRENT_CONTEXT${NC}\n"

# Step 1: Create namespace
echo -e "${YELLOW}Step 1: Creating namespace...${NC}"
kubectl apply -f kubernetes/00-namespace.yaml
if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Namespace created successfully${NC}\n"
else
    echo -e "${RED}✗ Failed to create namespace${NC}"
    exit 1
fi

# Step 2: Apply ConfigMap and Secrets
echo -e "${YELLOW}Step 2: Applying ConfigMaps and Secrets...${NC}"
kubectl apply -f kubernetes/01-configmap-secrets.yaml
if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ ConfigMaps and Secrets created successfully${NC}\n"
else
    echo -e "${RED}✗ Failed to create ConfigMaps and Secrets${NC}"
    exit 1
fi

# Step 3: Apply MongoDB initialization script
echo -e "${YELLOW}Step 3: Applying MongoDB initialization script...${NC}"
kubectl apply -f kubernetes/mongodb/02-mongodb-init-script.yaml
if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ MongoDB init script applied successfully${NC}\n"
else
    echo -e "${RED}✗ Failed to apply MongoDB init script${NC}"
    exit 1
fi

# Step 4: Deploy MongoDB StatefulSet
echo -e "${YELLOW}Step 4: Deploying MongoDB StatefulSet...${NC}"
kubectl apply -f kubernetes/mongodb/01-mongodb-statefulset.yaml
if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ MongoDB StatefulSet deployed successfully${NC}\n"
else
    echo -e "${RED}✗ Failed to deploy MongoDB StatefulSet${NC}"
    exit 1
fi

# Step 5: Wait for MongoDB to be ready
echo -e "${YELLOW}Step 5: Waiting for MongoDB to be ready (max 5 minutes)...${NC}"
kubectl wait --for=condition=ready pod -l app=mongodb -n $NAMESPACE --timeout=300s
if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ MongoDB is ready${NC}\n"
else
    echo -e "${RED}✗ MongoDB failed to become ready${NC}"
    exit 1
fi

# Step 6: Build Flask Docker image (if running locally)
echo -e "${YELLOW}Step 6: Building Flask Docker image...${NC}"
docker build -t $FLASK_IMAGE -f Dockerfile .
if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Flask Docker image built successfully: $FLASK_IMAGE${NC}\n"
else
    echo -e "${RED}✗ Failed to build Flask Docker image${NC}"
    exit 1
fi

# Step 7: Push image to registry (if using remote registry)
if [ "$REGISTRY" != "localhost:5000" ]; then
    echo -e "${YELLOW}Step 7: Pushing Docker image to registry...${NC}"
    docker tag $FLASK_IMAGE $REGISTRY/$FLASK_IMAGE
    docker push $REGISTRY/$FLASK_IMAGE
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Docker image pushed successfully${NC}\n"
    else
        echo -e "${RED}✗ Failed to push Docker image${NC}"
        exit 1
    fi
fi

# Step 8: Deploy Flask application
echo -e "${YELLOW}Step 8: Deploying Flask application...${NC}"
kubectl apply -f kubernetes/flask/01-flask-deployment.yaml
if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Flask application deployed successfully${NC}\n"
else
    echo -e "${RED}✗ Failed to deploy Flask application${NC}"
    exit 1
fi

# Step 9: Wait for Flask deployment to be ready
echo -e "${YELLOW}Step 9: Waiting for Flask pods to be ready (max 5 minutes)...${NC}"
kubectl wait --for=condition=available --timeout=300s deployment/flask-app -n $NAMESPACE
if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Flask application is ready${NC}\n"
else
    echo -e "${RED}✗ Flask application failed to become ready${NC}"
    exit 1
fi

# Step 10: Display deployment information
echo -e "${BLUE}================================${NC}"
echo -e "${GREEN}Deployment Completed Successfully!${NC}"
echo -e "${BLUE}================================${NC}\n"

echo -e "${YELLOW}Services in namespace '$NAMESPACE':${NC}"
kubectl get svc -n $NAMESPACE

echo -e "\n${YELLOW}Deployments:${NC}"
kubectl get deployments -n $NAMESPACE

echo -e "\n${YELLOW}StatefulSets:${NC}"
kubectl get statefulsets -n $NAMESPACE

echo -e "\n${YELLOW}Pods:${NC}"
kubectl get pods -n $NAMESPACE

echo -e "\n${YELLOW}HPA Status:${NC}"
kubectl get hpa -n $NAMESPACE

echo -e "\n${BLUE}========== Access Information ==========${NC}"
echo -e "${YELLOW}Namespace:${NC} $NAMESPACE"
echo -e "${YELLOW}Flask Service:${NC} flask-service:5000 (internal)"
echo -e "${YELLOW}Flask LoadBalancer:${NC} flask-loadbalancer (external)"

# Get LoadBalancer IP/hostname
LB_IP=$(kubectl get svc flask-loadbalancer -n $NAMESPACE -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null)
LB_HOST=$(kubectl get svc flask-loadbalancer -n $NAMESPACE -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null)

if [ -n "$LB_IP" ]; then
    echo -e "${GREEN}✓ LoadBalancer IP: http://$LB_IP${NC}"
elif [ -n "$LB_HOST" ]; then
    echo -e "${GREEN}✓ LoadBalancer Hostname: http://$LB_HOST${NC}"
else
    echo -e "${YELLOW}! LoadBalancer IP/hostname pending (this is normal in some environments)${NC}"
fi

echo -e "\n${BLUE}========== Useful Commands ==========${NC}"
echo "# View Flask logs"
echo "kubectl logs -f deployment/flask-app -n $NAMESPACE"
echo ""
echo "# Port forward to Flask service"
echo "kubectl port-forward svc/flask-service 5000:5000 -n $NAMESPACE"
echo ""
echo "# Connect to MongoDB"
echo "kubectl exec -it mongodb-0 -n $NAMESPACE -- mongosh -u admin -p"
echo ""
echo "# Check HPA metrics"
echo "kubectl get hpa flask-app-hpa -n $NAMESPACE --watch"
echo ""
echo "# Scale deployment manually"
echo "kubectl scale deployment flask-app --replicas=5 -n $NAMESPACE"
echo -e "${BLUE}=====================================${NC}\n"
