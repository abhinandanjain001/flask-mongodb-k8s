#!/bin/bash

# API Testing Script
# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Configuration
NAMESPACE="flask-app"
BASE_URL="${1:-http://localhost:5000}"
VERBOSE="${2:-false}"

# Test counters
PASS=0
FAIL=0

# Function to make API request
api_request() {
    local method=$1
    local endpoint=$2
    local data=$3
    local expected_status=$4
    
    if [ -n "$data" ]; then
        response=$(curl -s -w "\n%{http_code}" -X "$method" \
            -H "Content-Type: application/json" \
            -d "$data" \
            "$BASE_URL$endpoint")
    else
        response=$(curl -s -w "\n%{http_code}" -X "$method" \
            "$BASE_URL$endpoint")
    fi
    
    http_code=$(echo "$response" | tail -n1)
    body=$(echo "$response" | head -n-1)
    
    if [ "$http_code" == "$expected_status" ]; then
        echo "$body"
        return 0
    else
        echo "$body"
        return 1
    fi
}

# Function to test endpoint
test_endpoint() {
    local name=$1
    local method=$2
    local endpoint=$3
    local data=$4
    local expected_status=$5
    
    echo -e "\n${YELLOW}Testing: $name${NC}"
    echo "Method: $method, Endpoint: $endpoint"
    
    if [ "$VERBOSE" == "true" ]; then
        echo "Data: $data"
    fi
    
    response=$(api_request "$method" "$endpoint" "$data" "$expected_status")
    exit_code=$?
    
    if [ $exit_code -eq 0 ]; then
        echo -e "${GREEN}✓ PASS (HTTP $expected_status)${NC}"
        if [ "$VERBOSE" == "true" ]; then
            echo "Response: $response" | head -c 200
            echo "..."
        fi
        ((PASS++))
    else
        echo -e "${RED}✗ FAIL${NC}"
        echo "Response: $response"
        ((FAIL++))
    fi
}

echo -e "${BLUE}================================${NC}"
echo -e "${BLUE}Flask API Test Suite${NC}"
echo -e "${BLUE}================================${NC}\n"

# Check connectivity
echo -e "${YELLOW}Checking API endpoint: $BASE_URL${NC}"
if curl -s "$BASE_URL/health" > /dev/null; then
    echo -e "${GREEN}✓ API is reachable${NC}\n"
else
    echo -e "${RED}✗ API is not reachable${NC}"
    exit 1
fi

# Test 1: Health check
test_endpoint "Health Check" "GET" "/health" "" "200"

# Test 2: Readiness probe
test_endpoint "Readiness Probe" "GET" "/health/ready" "" "200"

# Test 3: Get stats
test_endpoint "Get Stats" "GET" "/api/stats" "" "200"

# Test 4: List users (should be empty initially)
test_endpoint "List Users (Empty)" "GET" "/api/users" "" "200"

# Test 5: Create user
USER_DATA='{"name":"Test User","email":"test@example.com","phone":"+1-234-567-8901"}'
CREATE_RESPONSE=$(api_request "POST" "/api/users" "$USER_DATA" "201")
test_endpoint "Create User" "POST" "/api/users" "$USER_DATA" "201"

# Extract user ID from response
USER_ID=$(echo "$CREATE_RESPONSE" | grep -o '"_id":"[^"]*' | cut -d'"' -f4)
echo -e "${BLUE}Created User ID: $USER_ID${NC}"

# Test 6: Get specific user
if [ -n "$USER_ID" ]; then
    test_endpoint "Get User" "GET" "/api/users/$USER_ID" "" "200"
fi

# Test 7: List users (should have 1)
test_endpoint "List Users (With Data)" "GET" "/api/users?page=1&per_page=10" "" "200"

# Test 8: Update user
UPDATE_DATA='{"phone":"+1-555-555-5555"}'
if [ -n "$USER_ID" ]; then
    test_endpoint "Update User" "PUT" "/api/users/$USER_ID" "$UPDATE_DATA" "200"
fi

# Test 9: Create duplicate email (should fail)
DUPLICATE_DATA='{"name":"Duplicate User","email":"test@example.com"}'
test_endpoint "Create Duplicate Email" "POST" "/api/users" "$DUPLICATE_DATA" "409"

# Test 10: Get non-existent user
test_endpoint "Get Non-existent User" "GET" "/api/users/000000000000000000000000" "" "404"

# Test 11: Delete user
if [ -n "$USER_ID" ]; then
    test_endpoint "Delete User" "DELETE" "/api/users/$USER_ID" "" "200"
fi

# Test 12: Verify deletion
if [ -n "$USER_ID" ]; then
    test_endpoint "Get Deleted User" "GET" "/api/users/$USER_ID" "" "404"
fi

# Test 13: Invalid JSON in request
test_endpoint "Invalid JSON" "POST" "/api/users" "invalid json" "400"

# Test 14: Missing required fields
INCOMPLETE_DATA='{"name":"Test User"}'
test_endpoint "Missing Required Field" "POST" "/api/users" "$INCOMPLETE_DATA" "400"

# Test 15: 404 Not Found
test_endpoint "Non-existent Endpoint" "GET" "/api/nonexistent" "" "404"

echo -e "\n${BLUE}================================${NC}"
echo -e "${BLUE}Test Summary${NC}"
echo -e "${BLUE}================================${NC}"
echo -e "${GREEN}Passed: $PASS${NC}"
echo -e "${RED}Failed: $FAIL${NC}"
echo -e "${BLUE}Total: $((PASS + FAIL))${NC}"

if [ $FAIL -eq 0 ]; then
    echo -e "\n${GREEN}✓ All tests passed!${NC}"
    exit 0
else
    echo -e "\n${RED}✗ Some tests failed${NC}"
    exit 1
fi
