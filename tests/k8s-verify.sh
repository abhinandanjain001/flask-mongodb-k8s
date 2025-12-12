#!/bin/bash

# Kubernetes Deployment Verification Script
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

NAMESPACE="flask-app"

echo -e "${BLUE}================================${NC}"
echo -e "${BLUE}Kubernetes Deployment Verification${NC}"
echo -e "${BLUE}================================${NC}\n"

PASS=0
FAIL=0

test_check() {
    local name=$1
    local command=$2
    
    echo -e "${YELLOW}Checking: $name${NC}"
    if eval "$command" > /dev/null 2>&1; then
        echo -e "${GREEN}✓ PASS${NC}"
        ((PASS++))
    else
        echo -e "${RED}✗ FAIL${NC}"
        ((FAIL++))
    fi
}

# Namespace checks
test_check "Namespace exists" "kubectl get namespace $NAMESPACE"
test_check "ConfigMap flask-config exists" "kubectl get configmap flask-config -n $NAMESPACE"
test_check "ConfigMap mongodb-init-script exists" "kubectl get configmap mongodb-init-script -n $NAMESPACE"

# Secret checks
test_check "Secret mongodb-secret exists" "kubectl get secret mongodb-secret -n $NAMESPACE"
test_check "Secret flask-secret exists" "kubectl get secret flask-secret -n $NAMESPACE"

# Service checks
test_check "Service flask-service exists" "kubectl get svc flask-service -n $NAMESPACE"
test_check "Service flask-loadbalancer exists" "kubectl get svc flask-loadbalancer -n $NAMESPACE"
test_check "Service mongodb-service exists" "kubectl get svc mongodb-service -n $NAMESPACE"

# StatefulSet checks
test_check "MongoDB StatefulSet exists" "kubectl get statefulset mongodb -n $NAMESPACE"
test_check "MongoDB StatefulSet is ready" "[ \$(kubectl get statefulset mongodb -n $NAMESPACE -o jsonpath='{.status.readyReplicas}') -eq \$(kubectl get statefulset mongodb -n $NAMESPACE -o jsonpath='{.spec.replicas}') ]"

# Deployment checks
test_check "Flask Deployment exists" "kubectl get deployment flask-app -n $NAMESPACE"
test_check "Flask Deployment pods are running" "[ \$(kubectl get deployment flask-app -n $NAMESPACE -o jsonpath='{.status.readyReplicas}') -gt 0 ]"

# HPA checks
test_check "HPA exists" "kubectl get hpa flask-app-hpa -n $NAMESPACE"

# RBAC checks
test_check "ServiceAccount exists" "kubectl get sa flask-app-sa -n $NAMESPACE"
test_check "Role exists" "kubectl get role flask-app-role -n $NAMESPACE"
test_check "RoleBinding exists" "kubectl get rolebinding flask-app-rolebinding -n $NAMESPACE"

# PVC checks
test_check "MongoDB PVCs exist" "[ \$(kubectl get pvc -n $NAMESPACE -l app=mongodb | wc -l) -gt 1 ]"

# Pod checks
echo -e "\n${YELLOW}Pod Status:${NC}"
MONGO_PODS=$(kubectl get pods -l app=mongodb -n $NAMESPACE -o jsonpath='{.items[*].status.phase}' 2>/dev/null)
if [ "$MONGO_PODS" == "Running" ]; then
    echo -e "${GREEN}✓ MongoDB pods are running${NC}"
    ((PASS++))
else
    echo -e "${RED}✗ MongoDB pods not ready: $MONGO_PODS${NC}"
    ((FAIL++))
fi

FLASK_PODS=$(kubectl get pods -l app=flask-app -n $NAMESPACE -o jsonpath='{.items[*].status.phase}' 2>/dev/null | tr ' ' '\n' | sort | uniq -c | sort -rn)
if echo "$FLASK_PODS" | grep -q "Running"; then
    echo -e "${GREEN}✓ Flask pods are running${NC}"
    ((PASS++))
else
    echo -e "${RED}✗ Flask pods not ready${NC}"
    ((FAIL++))
fi

# Resource requests/limits check
echo -e "\n${YELLOW}Checking Resource Configuration:${NC}"

FLASK_CPU=$(kubectl get deployment flask-app -n $NAMESPACE -o jsonpath='{.spec.template.spec.containers[0].resources.requests.cpu}')
FLASK_MEM=$(kubectl get deployment flask-app -n $NAMESPACE -o jsonpath='{.spec.template.spec.containers[0].resources.requests.memory}')
echo "Flask Request: CPU=$FLASK_CPU, Memory=$FLASK_MEM"
if [ -n "$FLASK_CPU" ] && [ -n "$FLASK_MEM" ]; then
    echo -e "${GREEN}✓ Resource requests are configured${NC}"
    ((PASS++))
else
    echo -e "${RED}✗ Resource requests not configured${NC}"
    ((FAIL++))
fi

# Security context check
echo -e "\n${YELLOW}Checking Security Configuration:${NC}"
FLASK_USER=$(kubectl get deployment flask-app -n $NAMESPACE -o jsonpath='{.spec.template.spec.securityContext.runAsUser}')
if [ "$FLASK_USER" != "0" ]; then
    echo -e "${GREEN}✓ Non-root user configured: $FLASK_USER${NC}"
    ((PASS++))
else
    echo -e "${RED}✗ Running as root${NC}"
    ((FAIL++))
fi

MONGO_USER=$(kubectl get statefulset mongodb -n $NAMESPACE -o jsonpath='{.spec.template.spec.securityContext.runAsUser}')
if [ "$MONGO_USER" != "0" ]; then
    echo -e "${GREEN}✓ MongoDB non-root user configured: $MONGO_USER${NC}"
    ((PASS++))
else
    echo -e "${RED}✗ MongoDB running as root${NC}"
    ((FAIL++))
fi

# Probe configuration check
echo -e "\n${YELLOW}Checking Probe Configuration:${NC}"
LIVENESS_PROBE=$(kubectl get deployment flask-app -n $NAMESPACE -o jsonpath='{.spec.template.spec.containers[0].livenessProbe}')
if [ -n "$LIVENESS_PROBE" ]; then
    echo -e "${GREEN}✓ Liveness probe configured${NC}"
    ((PASS++))
else
    echo -e "${RED}✗ Liveness probe not configured${NC}"
    ((FAIL++))
fi

READINESS_PROBE=$(kubectl get deployment flask-app -n $NAMESPACE -o jsonpath='{.spec.template.spec.containers[0].readinessProbe}')
if [ -n "$READINESS_PROBE" ]; then
    echo -e "${GREEN}✓ Readiness probe configured${NC}"
    ((PASS++))
else
    echo -e "${RED}✗ Readiness probe not configured${NC}"
    ((FAIL++))
fi

echo -e "\n${BLUE}================================${NC}"
echo -e "${BLUE}Verification Summary${NC}"
echo -e "${BLUE}================================${NC}"
echo -e "${GREEN}Passed: $PASS${NC}"
echo -e "${RED}Failed: $FAIL${NC}"
echo -e "${BLUE}Total: $((PASS + FAIL))${NC}\n"

if [ $FAIL -eq 0 ]; then
    echo -e "${GREEN}✓ All checks passed!${NC}"
    exit 0
else
    echo -e "${RED}✗ Some checks failed${NC}"
    exit 1
fi
