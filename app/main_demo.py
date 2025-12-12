"""
Flask application with MongoDB integration (DEMO MODE).
Runs without MongoDB for demonstration purposes.
"""
from flask import Flask, request, jsonify
from flask_cors import CORS
from pymongo import MongoClient
from pymongo.errors import ServerSelectionTimeoutError, OperationFailure
from bson.objectid import ObjectId
import os
import logging
from datetime import datetime
from functools import wraps

# Configuration
app = Flask(__name__)
CORS(app)

# Logging setup
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# MongoDB Configuration
MONGO_URI = os.getenv('MONGODB_URI', 'mongodb://admin:password@localhost:27017/app_db')
MONGO_DB_NAME = os.getenv('MONGODB_DB_NAME', 'app_db')
MONGO_COLLECTION = 'users'

# Initialize MongoDB client
mongo_client = None
try:
    mongo_client = MongoClient(
        MONGO_URI,
        serverSelectionTimeoutMS=2000,
        connectTimeoutMS=5000,
        retryWrites=True
    )
    # Test connection
    mongo_client.admin.command('ping')
    logger.info("✅ MongoDB connection established successfully")
except Exception as e:
    logger.warning(f"⚠️ MongoDB not available (running in demo mode): {e}")
    mongo_client = None

# In-memory storage for demo mode
demo_users = {
    "1": {"_id": "1", "name": "Alice Johnson", "email": "alice@example.com", "created_at": datetime.utcnow().isoformat(), "updated_at": datetime.utcnow().isoformat()},
    "2": {"_id": "2", "name": "Bob Smith", "email": "bob@example.com", "created_at": datetime.utcnow().isoformat(), "updated_at": datetime.utcnow().isoformat()},
}
user_counter = 3

def get_db():
    """Get MongoDB database instance."""
    if mongo_client is None:
        return None
    return mongo_client[MONGO_DB_NAME]

def validate_request(*fields):
    """Decorator to validate required fields in request JSON."""
    def decorator(func):
        @wraps(func)
        def wrapper(*args, **kwargs):
            if not request.is_json:
                return jsonify({"error": "Content-Type must be application/json"}), 400
            data = request.get_json()
            if data is None:
                return jsonify({"error": "Invalid JSON"}), 400
            for field in fields:
                if field not in data:
                    return jsonify({"error": f"Missing required field: {field}"}), 400
            return func(*args, **kwargs)
        return wrapper
    return decorator

# Health check endpoints
@app.route('/health', methods=['GET'])
def health():
    """Liveness probe - checks if app is running."""
    return jsonify({
        "status": "healthy",
        "app": "Flask + MongoDB API",
        "timestamp": datetime.utcnow().isoformat()
    }), 200

@app.route('/health/ready', methods=['GET'])
def readiness():
    """Readiness probe - checks if app is ready to serve requests."""
    if mongo_client is None:
        return jsonify({
            "status": "ready_demo",
            "message": "Running in demo mode (MongoDB not available)",
            "timestamp": datetime.utcnow().isoformat()
        }), 200
    
    try:
        mongo_client.admin.command('ping')
        return jsonify({
            "status": "ready",
            "database": "connected",
            "timestamp": datetime.utcnow().isoformat()
        }), 200
    except Exception as e:
        return jsonify({
            "status": "not_ready",
            "error": str(e),
            "timestamp": datetime.utcnow().isoformat()
        }), 503

@app.route('/api/stats', methods=['GET'])
def stats():
    """Get application statistics."""
    if mongo_client is None:
        user_count = len(demo_users)
        mode = "demo (no MongoDB)"
    else:
        try:
            db = get_db()
            user_count = db[MONGO_COLLECTION].count_documents({})
            mode = "production (MongoDB connected)"
        except Exception as e:
            user_count = 0
            mode = "error"
    
    return jsonify({
        "mode": mode,
        "total_users": user_count,
        "timestamp": datetime.utcnow().isoformat()
    }), 200

# CRUD Endpoints
@app.route('/api/users', methods=['POST'])
@validate_request('name', 'email')
def create_user():
    """Create a new user."""
    data = request.get_json()
    
    if mongo_client is not None:
        try:
            db = get_db()
            collection = db[MONGO_COLLECTION]
            
            # Check if email already exists
            if collection.find_one({"email": data['email']}):
                return jsonify({"error": "Email already exists"}), 409
            
            user = {
                "name": data['name'],
                "email": data['email'],
                "created_at": datetime.utcnow().isoformat(),
                "updated_at": datetime.utcnow().isoformat()
            }
            result = collection.insert_one(user)
            user['_id'] = str(result.inserted_id)
            return jsonify(user), 201
        except OperationFailure as e:
            if "E11000" in str(e):
                return jsonify({"error": "Email already exists"}), 409
            return jsonify({"error": str(e)}), 400
        except Exception as e:
            return jsonify({"error": str(e)}), 500
    else:
        # Demo mode
        global user_counter
        # Check if email already exists
        if any(u['email'] == data['email'] for u in demo_users.values()):
            return jsonify({"error": "Email already exists"}), 409
        
        user_id = str(user_counter)
        user = {
            "_id": user_id,
            "name": data['name'],
            "email": data['email'],
            "created_at": datetime.utcnow().isoformat(),
            "updated_at": datetime.utcnow().isoformat()
        }
        demo_users[user_id] = user
        user_counter += 1
        return jsonify(user), 201

@app.route('/api/users', methods=['GET'])
def list_users():
    """List all users with pagination."""
    page = request.args.get('page', 1, type=int)
    limit = request.args.get('limit', 10, type=int)
    
    if page < 1 or limit < 1:
        return jsonify({"error": "Invalid pagination parameters"}), 400
    
    if mongo_client is not None:
        try:
            db = get_db()
            collection = db[MONGO_COLLECTION]
            skip = (page - 1) * limit
            
            users = []
            for user in collection.find().skip(skip).limit(limit):
                user['_id'] = str(user['_id'])
                users.append(user)
            
            total = collection.count_documents({})
            return jsonify({
                "users": users,
                "page": page,
                "limit": limit,
                "total": total,
                "pages": (total + limit - 1) // limit
            }), 200
        except Exception as e:
            return jsonify({"error": str(e)}), 500
    else:
        # Demo mode
        all_users = list(demo_users.values())
        skip = (page - 1) * limit
        users = all_users[skip:skip + limit]
        total = len(all_users)
        
        return jsonify({
            "users": users,
            "page": page,
            "limit": limit,
            "total": total,
            "pages": (total + limit - 1) // limit
        }), 200

@app.route('/api/users/<user_id>', methods=['GET'])
def get_user(user_id):
    """Get a specific user by ID."""
    if mongo_client is not None:
        try:
            db = get_db()
            collection = db[MONGO_COLLECTION]
            
            try:
                oid = ObjectId(user_id)
            except:
                return jsonify({"error": "Invalid user ID format"}), 400
            
            user = collection.find_one({"_id": oid})
            if not user:
                return jsonify({"error": "User not found"}), 404
            
            user['_id'] = str(user['_id'])
            return jsonify(user), 200
        except Exception as e:
            return jsonify({"error": str(e)}), 500
    else:
        # Demo mode
        if user_id not in demo_users:
            return jsonify({"error": "User not found"}), 404
        return jsonify(demo_users[user_id]), 200

@app.route('/api/users/<user_id>', methods=['PUT'])
@validate_request('name', 'email')
def update_user(user_id):
    """Update a user."""
    data = request.get_json()
    
    if mongo_client is not None:
        try:
            db = get_db()
            collection = db[MONGO_COLLECTION]
            
            try:
                oid = ObjectId(user_id)
            except:
                return jsonify({"error": "Invalid user ID format"}), 400
            
            # Check if user exists
            user = collection.find_one({"_id": oid})
            if not user:
                return jsonify({"error": "User not found"}), 404
            
            # Check if new email already exists (and it's not the same user)
            existing = collection.find_one({
                "email": data['email'],
                "_id": {"$ne": oid}
            })
            if existing:
                return jsonify({"error": "Email already exists"}), 409
            
            update_data = {
                "name": data['name'],
                "email": data['email'],
                "updated_at": datetime.utcnow().isoformat()
            }
            
            collection.update_one({"_id": oid}, {"$set": update_data})
            updated_user = collection.find_one({"_id": oid})
            updated_user['_id'] = str(updated_user['_id'])
            return jsonify(updated_user), 200
        except Exception as e:
            return jsonify({"error": str(e)}), 500
    else:
        # Demo mode
        if user_id not in demo_users:
            return jsonify({"error": "User not found"}), 404
        
        # Check if email already exists (and it's not the same user)
        if any(u['email'] == data['email'] and u['_id'] != user_id for u in demo_users.values()):
            return jsonify({"error": "Email already exists"}), 409
        
        demo_users[user_id]['name'] = data['name']
        demo_users[user_id]['email'] = data['email']
        demo_users[user_id]['updated_at'] = datetime.utcnow().isoformat()
        return jsonify(demo_users[user_id]), 200

@app.route('/api/users/<user_id>', methods=['DELETE'])
def delete_user(user_id):
    """Delete a user."""
    if mongo_client is not None:
        try:
            db = get_db()
            collection = db[MONGO_COLLECTION]
            
            try:
                oid = ObjectId(user_id)
            except:
                return jsonify({"error": "Invalid user ID format"}), 400
            
            result = collection.delete_one({"_id": oid})
            if result.deleted_count == 0:
                return jsonify({"error": "User not found"}), 404
            
            return jsonify({"message": "User deleted successfully"}), 200
        except Exception as e:
            return jsonify({"error": str(e)}), 500
    else:
        # Demo mode
        if user_id not in demo_users:
            return jsonify({"error": "User not found"}), 404
        del demo_users[user_id]
        return jsonify({"message": "User deleted successfully"}), 200

# Error handlers
@app.errorhandler(404)
def not_found(error):
    """Handle 404 errors."""
    return jsonify({"error": "Endpoint not found"}), 404

@app.errorhandler(500)
def internal_error(error):
    """Handle 500 errors."""
    return jsonify({"error": "Internal server error"}), 500

if __name__ == '__main__':
    logger.info("🚀 Starting Flask + MongoDB API")
    logger.info(f"🔗 MongoDB Connection: {'connected' if mongo_client else 'demo mode (in-memory)'}")
    logger.info("📝 API available at http://localhost:5000")
    logger.info("📚 Endpoints:")
    logger.info("  GET  /health - Liveness check")
    logger.info("  GET  /health/ready - Readiness check")
    logger.info("  GET  /api/stats - Statistics")
    logger.info("  POST /api/users - Create user")
    logger.info("  GET  /api/users - List users")
    logger.info("  GET  /api/users/<id> - Get user")
    logger.info("  PUT  /api/users/<id> - Update user")
    logger.info("  DELETE /api/users/<id> - Delete user")
    
    app.run(host='0.0.0.0', port=5000, debug=False)
