#!/bin/bash

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

NAMESPACE="flask-app"

echo -e "${BLUE}================================${NC}"
echo -e "${BLUE}Cleaning up Deployment${NC}"
echo -e "${BLUE}================================${NC}\n"

# Function to delete resources
delete_resources() {
    local resource_type=$1
    local pattern=$2
    
    echo -e "${YELLOW}Deleting $resource_type...${NC}"
    kubectl delete $resource_type -n $NAMESPACE -l "$pattern" --ignore-not-found=true
}

# Delete in order of dependency
echo -e "${YELLOW}Deleting Flask deployment and services...${NC}"
kubectl delete deployment flask-app -n $NAMESPACE --ignore-not-found=true
kubectl delete svc flask-service flask-loadbalancer -n $NAMESPACE --ignore-not-found=true
kubectl delete hpa flask-app-hpa -n $NAMESPACE --ignore-not-found=true

echo -e "${YELLOW}Waiting for Flask pods to terminate...${NC}"
kubectl wait --for=delete pod -l app=flask-app -n $NAMESPACE --timeout=60s 2>/dev/null || true

echo -e "${YELLOW}Deleting MongoDB StatefulSet...${NC}"
kubectl delete statefulset mongodb -n $NAMESPACE --ignore-not-found=true

echo -e "${YELLOW}Waiting for MongoDB pods to terminate...${NC}"
kubectl wait --for=delete pod -l app=mongodb -n $NAMESPACE --timeout=60s 2>/dev/null || true

echo -e "${YELLOW}Deleting MongoDB service...${NC}"
kubectl delete svc mongodb-service -n $NAMESPACE --ignore-not-found=true

echo -e "${YELLOW}Deleting PVCs...${NC}"
kubectl delete pvc -n $NAMESPACE --ignore-not-found=true

echo -e "${YELLOW}Deleting ConfigMaps and Secrets...${NC}"
kubectl delete configmap flask-config mongodb-init-script -n $NAMESPACE --ignore-not-found=true
kubectl delete secret mongodb-secret flask-secret -n $NAMESPACE --ignore-not-found=true

echo -e "${YELLOW}Deleting ServiceAccount and RBAC...${NC}"
kubectl delete serviceaccount flask-app-sa -n $NAMESPACE --ignore-not-found=true
kubectl delete role flask-app-role -n $NAMESPACE --ignore-not-found=true
kubectl delete rolebinding flask-app-rolebinding -n $NAMESPACE --ignore-not-found=true

echo -e "${YELLOW}Deleting namespace...${NC}"
kubectl delete namespace $NAMESPACE --ignore-not-found=true

echo -e "${YELLOW}Waiting for namespace to be deleted...${NC}"
kubectl wait --for=delete namespace/$NAMESPACE --timeout=60s 2>/dev/null || true

echo -e "${GREEN}Cleanup completed successfully!${NC}\n"

# Verify deletion
echo -e "${YELLOW}Verifying cleanup...${NC}"
if kubectl get namespace $NAMESPACE 2>/dev/null; then
    echo -e "${RED}✗ Namespace still exists${NC}"
else
    echo -e "${GREEN}✓ All resources deleted${NC}"
fi
