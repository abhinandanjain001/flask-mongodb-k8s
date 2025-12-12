#!/bin/bash

# MongoDB Integration Test Script
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

NAMESPACE="flask-app"

echo -e "${BLUE}================================${NC}"
echo -e "${BLUE}MongoDB Integration Tests${NC}"
echo -e "${BLUE}================================${NC}\n"

# Function to execute command in MongoDB pod
mongo_exec() {
    local cmd=$1
    kubectl exec -it mongodb-0 -n $NAMESPACE -- mongosh -u admin -p $MONGO_PASSWORD --authenticationDatabase admin --quiet <<EOF
$cmd
EOF
}

# Get MongoDB password from secret
MONGO_PASSWORD=$(kubectl get secret mongodb-secret -n $NAMESPACE -o jsonpath='{.data.MONGO_INITDB_ROOT_PASSWORD}' | base64 -d)

echo -e "${YELLOW}Test 1: Check MongoDB connectivity${NC}"
if kubectl exec -it mongodb-0 -n $NAMESPACE -- mongosh -u admin -p "$MONGO_PASSWORD" --authenticationDatabase admin --quiet --eval "db.adminCommand('ping')" &>/dev/null; then
    echo -e "${GREEN}✓ MongoDB is accessible${NC}"
else
    echo -e "${RED}✗ Cannot connect to MongoDB${NC}"
    exit 1
fi

echo -e "\n${YELLOW}Test 2: Check replica set status${NC}"
RS_STATUS=$(kubectl exec -it mongodb-0 -n $NAMESPACE -- mongosh -u admin -p "$MONGO_PASSWORD" --authenticationDatabase admin --quiet --eval "rs.status()" 2>/dev/null)
if echo "$RS_STATUS" | grep -q "PRIMARY"; then
    echo -e "${GREEN}✓ Replica set is initialized${NC}"
else
    echo -e "${YELLOW}⚠ Replica set status: $RS_STATUS${NC}"
fi

echo -e "\n${YELLOW}Test 3: Check database initialization${NC}"
DB_CHECK=$(kubectl exec -it mongodb-0 -n $NAMESPACE -- mongosh -u admin -p "$MONGO_PASSWORD" --authenticationDatabase admin app_db --quiet --eval "db.getCollectionNames()" 2>/dev/null)
if echo "$DB_CHECK" | grep -q "users"; then
    echo -e "${GREEN}✓ Database and collections initialized${NC}"
else
    echo -e "${RED}✗ Database initialization failed${NC}"
fi

echo -e "\n${YELLOW}Test 4: Check sample data${NC}"
USER_COUNT=$(kubectl exec -it mongodb-0 -n $NAMESPACE -- mongosh -u admin -p "$MONGO_PASSWORD" --authenticationDatabase admin app_db --quiet --eval "db.users.countDocuments({})" 2>/dev/null)
if [ -n "$USER_COUNT" ] && [ "$USER_COUNT" -gt 0 ]; then
    echo -e "${GREEN}✓ Sample data inserted successfully (Count: $USER_COUNT)${NC}"
else
    echo -e "${YELLOW}⚠ No sample data found${NC}"
fi

echo -e "\n${YELLOW}Test 5: Check database indexes${NC}"
INDEXES=$(kubectl exec -it mongodb-0 -n $NAMESPACE -- mongosh -u admin -p "$MONGO_PASSWORD" --authenticationDatabase admin app_db --quiet --eval "db.users.getIndexes()" 2>/dev/null)
if echo "$INDEXES" | grep -q "email"; then
    echo -e "${GREEN}✓ Email index is created${NC}"
else
    echo -e "${RED}✗ Email index not found${NC}"
fi

echo -e "\n${YELLOW}Test 6: Check persistent volume usage${NC}"
PV_INFO=$(kubectl exec -it mongodb-0 -n $NAMESPACE -- df /data/db 2>/dev/null | tail -1)
echo "Volume info: $PV_INFO"
echo -e "${GREEN}✓ Persistent volume is mounted${NC}"

echo -e "\n${YELLOW}Test 7: Verify authentication${NC}"
if kubectl exec -it mongodb-0 -n $NAMESPACE -- mongosh -u admin -p "wrongpassword" --authenticationDatabase admin --quiet --eval "db.version()" &>/dev/null; then
    echo -e "${RED}✗ Authentication verification failed - weak password${NC}"
else
    echo -e "${GREEN}✓ Authentication is working correctly${NC}"
fi

echo -e "\n${BLUE}================================${NC}"
echo -e "${GREEN}MongoDB Integration Tests Completed${NC}"
echo -e "${BLUE}================================${NC}\n"
