#!/bin/bash
set -e # Exit immediately if a command exits with a non-zero status

COMMAND=$1

case "$COMMAND" in
  setup)
    echo "Setting up environment..."
    docker --version || (echo "Docker is not installed." && exit 1)
    git --version || (echo "Git is not installed." && exit 1)
    mkdir -p temp
    docker pull node:20-alpine
    docker pull python:3.11-alpine
    docker pull redis:7-alpine
    echo "Setup complete."
    ;;
  
  build)
    echo "Building runners and API..."
    
    COMMIT=$(git rev-parse --short HEAD 2>/dev/null || echo "latest")
    
    docker build -t sandbox-python:latest -t sandbox-python:$COMMIT -f containers/python/Dockerfile .
    docker build -t sandbox-nodejs:latest -t sandbox-nodejs:$COMMIT -f containers/nodejs/Dockerfile .
    
    echo "Built images with tag: $COMMIT"
    ;;
    
  test)
    echo "Starting services for testing..."
    docker compose up --build -d
    sleep 3
    
    echo "Testing Python Runner:"
    curl -X POST http://localhost:3000/execute \
         -H 'Content-Type: application/json' \
         -d '{"language": "python", "code": "print(\"Hello World from Python!\")"}'
    
    echo -e "\n\n🧪 Testing Node.js Runner:"
    curl -X POST http://localhost:3000/execute \
         -H 'Content-Type: application/json' \
         -d '{"language": "nodejs", "code": "console.log(\"Hello World from Node!\")"}'
    echo -e "\nTests complete."
    ;;
    
  clean)
    echo "Cleaning up..."
    docker compose down -v
    rm -rf temp/*
    echo "Cleaned."
    ;;
    
  logs)
    echo "Tailing logs (highlighting ERROR & CRITICAL in red)..."
    docker compose logs -f | sed -e 's/ERROR/\'$'\e[1;31m&\e[0m/g' -e 's/CRITICAL/\'$'\e[1;31m&\e[0m/g'
    ;;
    
  *)
    echo "Usage: ./scripts/manage.sh {setup|build|test|clean|logs}"
    exit 1
    ;;
esac