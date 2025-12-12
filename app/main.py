"""
Flask application with MongoDB integration.
Supports CRUD operations for a User management system.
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
MONGO_URI = os.getenv('MONGODB_URI', 'mongodb://admin:password@localhost:27017/app_db?authSource=admin')
MONGO_DB_NAME = os.getenv('MONGODB_DB_NAME', 'app_db')
MONGO_COLLECTION = 'users'

# Initialize MongoDB client
mongo_client = None
try:
    mongo_client = MongoClient(
        MONGO_URI,
        serverSelectionTimeoutMS=5000,
        connectTimeoutMS=10000,
        retryWrites=True
    )
    # Test connection
    mongo_client.admin.command('ping')
    logger.info("✅ MongoDB connection established successfully")
except Exception as e:
    logger.warning(f"⚠️ MongoDB connection failed (will retry): {e}")
    mongo_client = None

def get_db():
    """Get MongoDB database instance."""
    if mongo_client is None:
        raise RuntimeError("MongoDB connection not available")
    return mongo_client[MONGO_DB_NAME]

def validate_request(*fields):
    """Decorator to validate required fields in request JSON."""
    def decorator(f):
        @wraps(f)
        def decorated_function(*args, **kwargs):
            data = request.get_json()
            if not data:
                return jsonify({'error': 'Request body must be JSON'}), 400
            
            missing_fields = [field for field in fields if field not in data]
            if missing_fields:
                return jsonify({'error': f'Missing fields: {", ".join(missing_fields)}'}), 400
            
            return f(*args, **kwargs)
        return decorated_function
    return decorator

# Health check endpoints
@app.route('/health', methods=['GET'])
def health():
    """Basic health check endpoint."""
    return jsonify({'status': 'healthy', 'timestamp': datetime.utcnow().isoformat()}), 200

@app.route('/health/ready', methods=['GET'])
def ready():
    """Readiness probe - checks MongoDB connectivity."""
    try:
        db = get_db()
        db.admin.command('ping')
        return jsonify({'status': 'ready', 'timestamp': datetime.utcnow().isoformat()}), 200
    except Exception as e:
        logger.error(f"Readiness check failed: {e}")
        return jsonify({'status': 'not ready', 'error': str(e)}), 503

# User CRUD endpoints
@app.route('/api/users', methods=['POST'])
@validate_request('name', 'email')
def create_user():
    """Create a new user."""
    try:
        data = request.get_json()
        db = get_db()
        collection = db[MONGO_COLLECTION]
        
        # Check if email already exists
        if collection.find_one({'email': data['email']}):
            return jsonify({'error': 'Email already exists'}), 409
        
        user_doc = {
            'name': data['name'],
            'email': data['email'],
            'phone': data.get('phone', ''),
            'created_at': datetime.utcnow(),
            'updated_at': datetime.utcnow()
        }
        
        result = collection.insert_one(user_doc)
        user_doc['_id'] = str(result.inserted_id)
        
        logger.info(f"User created: {user_doc['_id']}")
        return jsonify(user_doc), 201
    except Exception as e:
        logger.error(f"Error creating user: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/users', methods=['GET'])
def list_users():
    """Get all users with pagination."""
    try:
        page = request.args.get('page', 1, type=int)
        per_page = request.args.get('per_page', 10, type=int)
        
        db = get_db()
        collection = db[MONGO_COLLECTION]
        
        total = collection.count_documents({})
        skip = (page - 1) * per_page
        
        users = []
        for user in collection.find({}).skip(skip).limit(per_page):
            user['_id'] = str(user['_id'])
            users.append(user)
        
        return jsonify({
            'data': users,
            'pagination': {
                'page': page,
                'per_page': per_page,
                'total': total,
                'pages': (total + per_page - 1) // per_page
            }
        }), 200
    except Exception as e:
        logger.error(f"Error listing users: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/users/<user_id>', methods=['GET'])
def get_user(user_id):
    """Get a specific user by ID."""
    try:
        db = get_db()
        collection = db[MONGO_COLLECTION]
        
        user = collection.find_one({'_id': ObjectId(user_id)})
        if not user:
            return jsonify({'error': 'User not found'}), 404
        
        user['_id'] = str(user['_id'])
        return jsonify(user), 200
    except Exception as e:
        logger.error(f"Error getting user: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/users/<user_id>', methods=['PUT'])
def update_user(user_id):
    """Update a user."""
    try:
        data = request.get_json()
        if not data:
            return jsonify({'error': 'Request body must be JSON'}), 400
        
        db = get_db()
        collection = db[MONGO_COLLECTION]
        
        # Check if email is being changed and if new email exists
        if 'email' in data:
            existing = collection.find_one({'email': data['email'], '_id': {'$ne': ObjectId(user_id)}})
            if existing:
                return jsonify({'error': 'Email already exists'}), 409
        
        data['updated_at'] = datetime.utcnow()
        
        result = collection.update_one(
            {'_id': ObjectId(user_id)},
            {'$set': data}
        )
        
        if result.matched_count == 0:
            return jsonify({'error': 'User not found'}), 404
        
        user = collection.find_one({'_id': ObjectId(user_id)})
        user['_id'] = str(user['_id'])
        
        logger.info(f"User updated: {user_id}")
        return jsonify(user), 200
    except Exception as e:
        logger.error(f"Error updating user: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/users/<user_id>', methods=['DELETE'])
def delete_user(user_id):
    """Delete a user."""
    try:
        db = get_db()
        collection = db[MONGO_COLLECTION]
        
        result = collection.delete_one({'_id': ObjectId(user_id)})
        
        if result.deleted_count == 0:
            return jsonify({'error': 'User not found'}), 404
        
        logger.info(f"User deleted: {user_id}")
        return jsonify({'message': 'User deleted successfully'}), 200
    except Exception as e:
        logger.error(f"Error deleting user: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/stats', methods=['GET'])
def get_stats():
    """Get application statistics."""
    try:
        db = get_db()
        collection = db[MONGO_COLLECTION]
        
        total_users = collection.count_documents({})
        
        return jsonify({
            'total_users': total_users,
            'database': MONGO_DB_NAME,
            'timestamp': datetime.utcnow().isoformat()
        }), 200
    except Exception as e:
        logger.error(f"Error getting stats: {e}")
        return jsonify({'error': str(e)}), 500

@app.errorhandler(404)
def not_found(error):
    """Handle 404 errors."""
    return jsonify({'error': 'Endpoint not found'}), 404

@app.errorhandler(500)
def internal_error(error):
    """Handle 500 errors."""
    return jsonify({'error': 'Internal server error'}), 500

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=8000, debug=False)
