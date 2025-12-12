#!/bin/bash

# MongoDB initialization script for Docker
db = db.getSiblingDB('admin');
db.createUser({
  user: 'admin',
  pwd: 'password',
  roles: ['root']
});

// Switch to app database
db = db.getSiblingDB('app_db');

// Create collections with schema validation
db.createCollection("users", {
  validator: {
    $jsonSchema: {
      bsonType: "object",
      required: ["name", "email"],
      properties: {
        _id: {bsonType: "objectId"},
        name: {
          bsonType: "string",
          description: "User full name"
        },
        email: {
          bsonType: "string",
          pattern: "^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$",
          description: "User email address"
        },
        phone: {
          bsonType: "string",
          description: "User phone number"
        },
        created_at: {bsonType: "date"},
        updated_at: {bsonType: "date"}
      }
    }
  }
});

// Create indexes
db.users.createIndex({email: 1}, {unique: true});
db.users.createIndex({created_at: 1});
db.users.createIndex({name: "text"});

print("Database initialization completed!");
