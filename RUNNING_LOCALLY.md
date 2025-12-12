# Running the Flask + MongoDB Application Locally

## ✅ Current Status

Your application is **RUNNING** successfully!

- **Flask API**: Running on `http://localhost:8000`
- **MongoDB**: Running locally via Homebrew
- **Status**: ✅ Connected and ready to use

## 📍 Quick Access

Open these in your browser or terminal:

### Health Checks
```bash
curl http://localhost:8000/health
curl http://localhost:8000/health/ready
```

### API Statistics
```bash
curl http://localhost:8000/api/stats
```

## 🚀 Available API Endpoints

### Create a User
```bash
curl -X POST http://localhost:8000/api/users \
  -H "Content-Type: application/json" \
  -d '{
    "name": "John Doe",
    "email": "john@example.com"
  }'
```

### List All Users
```bash
curl http://localhost:8000/api/users
```

### Get a Specific User
```bash
curl http://localhost:8000/api/users/<user_id>
```

### Update a User
```bash
curl -X PUT http://localhost:8000/api/users/<user_id> \
  -H "Content-Type: application/json" \
  -d '{
    "name": "Jane Doe",
    "email": "jane@example.com"
  }'
```

### Delete a User
```bash
curl -X DELETE http://localhost:8000/api/users/<user_id>
```

## 💾 MongoDB Connection

**Connection String**: `mongodb://admin:password@localhost:27017/app_db?authSource=admin`

**Credentials**:
- Username: `admin`
- Password: `password`

**Access MongoDB Shell**:
```bash
mongosh --authenticationDatabase admin --username admin --password password
```

## 📊 Example Workflow

```bash
# 1. Check health
curl http://localhost:8000/health

# 2. Create a user
RESPONSE=$(curl -s -X POST http://localhost:8000/api/users \
  -H "Content-Type: application/json" \
  -d '{
    "name": "Alice Johnson",
    "email": "alice@example.com"
  }')

echo $RESPONSE | python3 -m json.tool

# 3. List all users
curl http://localhost:8000/api/users | python3 -m json.tool

# 4. Get stats
curl http://localhost:8000/api/stats | python3 -m json.tool
```

## 🔧 Troubleshooting

### Port 8000 Already In Use
```bash
lsof -i :8000
kill -9 <PID>
```

### MongoDB Not Running
```bash
brew services start mongodb/brew/mongodb-community
brew services restart mongodb/brew/mongodb-community
```

### Flask App Not Starting
```bash
# Check if dependencies are installed
cd /Users/abhinandanjain/Desktop/Assignment/flask-mongodb-k8s
./venv/bin/pip list | grep -E "flask|pymongo"

# Reinstall if needed
./venv/bin/pip install -r app/requirements.txt
```

### MongoDB Authentication Issues
```bash
# Check MongoDB status
mongosh --authenticationDatabase admin --username admin --password password --eval "db.runCommand({ping:1})"
```

## 📁 Project Structure

```
flask-mongodb-k8s/
├── app/
│   ├── main.py ..................... Flask application (port 8000)
│   ├── wsgi.py ..................... WSGI entry point
│   ├── requirements.txt ............ Dependencies
│   └── .env.example ................ Environment template
├── venv/ ............................ Python virtual environment
├── kubernetes/ ...................... K8s manifests (for production)
├── scripts/ ......................... Automation scripts
├── tests/ ........................... Test scripts
└── README.md ....................... Full documentation
```

## 🎯 Next Steps

### Option 1: Test the API
Follow the examples above to test all endpoints

### Option 2: Deploy to Kubernetes
When ready for production:
```bash
./scripts/deploy.sh
```

### Option 3: Run Tests
```bash
./tests/k8s-verify.sh          # K8s verification
./tests/api-test.sh http://localhost:8000  # API tests
./tests/mongodb-test.sh        # Database tests
```

## 📚 Documentation

- **Full Guide**: See `README.md`
- **Architecture**: See `ARCHITECTURE.md`
- **Design Decisions**: See `DESIGN.md`
- **Kubernetes Deployment**: See `DEPLOYMENT.md`
- **Quick Start**: See `QUICKSTART.md`

## ✨ What's Working

✅ Flask REST API running on port 8000
✅ MongoDB connected and authenticated
✅ All CRUD operations functional
✅ Health checks responding
✅ Database persistence working
✅ CORS enabled for cross-origin requests

---

**Start testing now!**

```bash
# Test the API
curl http://localhost:8000/health | python3 -m json.tool
```

Happy coding! 🎉
