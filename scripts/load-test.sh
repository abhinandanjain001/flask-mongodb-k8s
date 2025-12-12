#!/bin/bash

# Script to run load test for autoscaling demonstration
# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

NAMESPACE="flask-app"
DURATION=${1:-60}  # Duration in seconds (default: 60)

echo -e "${BLUE}================================${NC}"
echo -e "${BLUE}Load Test for Autoscaling${NC}"
echo -e "${BLUE}================================${NC}\n"

# Get LoadBalancer IP or use port-forward
echo -e "${YELLOW}Setting up access to Flask service...${NC}"

# Try to get LoadBalancer IP
LB_IP=$(kubectl get svc flask-loadbalancer -n $NAMESPACE -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null)
LB_HOST=$(kubectl get svc flask-loadbalancer -n $NAMESPACE -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null)

if [ -n "$LB_IP" ]; then
    ENDPOINT="http://$LB_IP"
    echo -e "${GREEN}✓ Using LoadBalancer IP: $ENDPOINT${NC}"
elif [ -n "$LB_HOST" ]; then
    ENDPOINT="http://$LB_HOST"
    echo -e "${GREEN}✓ Using LoadBalancer hostname: $ENDPOINT${NC}"
else
    echo -e "${YELLOW}! LoadBalancer not ready, using port-forward${NC}"
    kubectl port-forward svc/flask-service 5000:5000 -n $NAMESPACE &>/dev/null &
    PF_PID=$!
    sleep 2
    ENDPOINT="http://localhost:5000"
    echo -e "${GREEN}✓ Using port-forward: $ENDPOINT${NC}"
fi

echo -e "\n${YELLOW}Starting load test for ${DURATION} seconds...${NC}"
echo -e "${YELLOW}Sending requests to: $ENDPOINT${NC}\n"

# Check if endpoint is reachable
if ! curl -s "$ENDPOINT/health" > /dev/null; then
    echo -e "${RED}✗ Cannot reach endpoint: $ENDPOINT${NC}"
    [ -n "$PF_PID" ] && kill $PF_PID 2>/dev/null
    exit 1
fi

echo -e "${GREEN}✓ Endpoint is reachable${NC}\n"

# Function to run load test
run_load_test() {
    local endpoint=$1
    local duration=$2
    local request_count=0
    local success_count=0
    local error_count=0
    local start_time=$(date +%s)
    local total_time=0
    local min_time=999999
    local max_time=0
    
    echo -e "${YELLOW}Metrics during load test:${NC}"
    echo "---"
    
    while true; do
        current_time=$(date +%s)
        elapsed=$((current_time - start_time))
        
        if [ $elapsed -ge $duration ]; then
            break
        fi
        
        # Send multiple concurrent requests
        for i in {1..5}; do
            (
                response_time=$(curl -s -w "%{time_total}" -o /dev/null "$endpoint/api/stats" 2>/dev/null)
                if [ $? -eq 0 ]; then
                    ((success_count++))
                    total_time=$(echo "$total_time + $response_time" | bc 2>/dev/null || echo $total_time)
                    
                    if (( $(echo "$response_time < $min_time" | bc -l) )); then
                        min_time=$response_time
                    fi
                    if (( $(echo "$response_time > $max_time" | bc -l) )); then
                        max_time=$response_time
                    fi
                else
                    ((error_count++))
                fi
                ((request_count++))
            ) &
        done
        
        # Show HPA metrics every 10 seconds
        if [ $((elapsed % 10)) -eq 0 ]; then
            echo -e "\n${BLUE}Time: ${elapsed}s / ${duration}s${NC}"
            echo "Requests: $request_count | Success: $success_count | Errors: $error_count"
            
            # Show pod count
            POD_COUNT=$(kubectl get pods -l app=flask-app -n $NAMESPACE --no-headers 2>/dev/null | wc -l)
            echo "Current replicas: $POD_COUNT"
            
            # Show HPA metrics
            HPA_INFO=$(kubectl get hpa flask-app-hpa -n $NAMESPACE -o jsonpath='{.status.currentReplicas},{.status.desiredReplicas},{.status.currentMetrics}' 2>/dev/null)
            echo "HPA: $HPA_INFO"
        fi
        
        sleep 1
    done
}

# Run the load test
run_load_test "$ENDPOINT" "$DURATION"

echo -e "\n${BLUE}================================${NC}"
echo -e "${YELLOW}Load test completed!${NC}"
echo -e "${BLUE}================================${NC}\n"

# Final metrics
echo -e "${YELLOW}Final Metrics:${NC}"
kubectl get hpa flask-app-hpa -n $NAMESPACE
echo ""
echo -e "${YELLOW}Current Pod Count:${NC}"
kubectl get pods -l app=flask-app -n $NAMESPACE --no-headers | wc -l
echo ""
echo -e "${YELLOW}Pod Details:${NC}"
kubectl get pods -l app=flask-app -n $NAMESPACE --no-headers

# Cleanup port-forward if used
if [ -n "$PF_PID" ]; then
    kill $PF_PID 2>/dev/null
fi

echo -e "\n${GREEN}✓ Load test completed${NC}\n"
