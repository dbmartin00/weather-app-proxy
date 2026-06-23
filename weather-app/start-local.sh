#!/bin/bash

# Local Testing Quick Start Script
# Starts Split Proxy locally and provides instructions for running the app

set -e

echo "=== Split Proxy + Weather App - Local Testing ==="
echo ""

# Check if Docker is running
if ! docker info > /dev/null 2>&1; then
    echo "❌ Error: Docker is not running"
    echo "Please start Docker Desktop and try again"
    exit 1
fi

echo "✅ Docker is running"
echo ""

# Check if .env exists
if [ ! -f .env ]; then
    echo "⚠️  No .env file found"
    echo "Creating .env from template..."
    cp .env.example .env
    echo ""
    echo "📝 Please edit .env and set your SPLIT_API_KEY"
    echo "   Then run this script again"
    exit 0
fi

# Check if SPLIT_API_KEY is set in .env
if ! grep -q "SPLIT_API_KEY=.*[a-zA-Z0-9]" .env; then
    echo "❌ Error: SPLIT_API_KEY not set in .env"
    echo "Please edit .env and set your Harness FME API key"
    exit 1
fi

echo "✅ .env file configured"
echo ""

# Check if proxy is already running
if docker ps | grep -q split-proxy-local; then
    echo "⚠️  Split Proxy already running"
    echo "Use these commands to manage it:"
    echo "  docker logs -f split-proxy-local  # View logs"
    echo "  docker restart split-proxy-local  # Restart"
    echo "  docker stop split-proxy-local     # Stop"
    echo ""
else
    # Get API key from .env
    SPLIT_API_KEY=$(grep SPLIT_API_KEY .env | cut -d '=' -f2)

    echo "🚀 Starting Split Proxy..."
    docker run -d \
      --name split-proxy-local \
      -p 3000:7548 \
      -e SPLIT_EVALUATOR_API_KEY="${SPLIT_API_KEY}" \
      -e SPLIT_EVALUATOR_AUTH_TOKEN="test-token-local" \
      -e SPLIT_EVALUATOR_SERVER_PORT=7548 \
      -e SPLIT_EVALUATOR_LOG_LEVEL=debug \
      splitsoftware/split-evaluator:latest

    echo "✅ Split Proxy started"
    echo ""

    # Wait for proxy to be ready
    echo "⏳ Waiting for proxy to be ready..."
    sleep 5
fi

# Test proxy health
echo "🔍 Testing proxy health..."
if curl -sf http://localhost:3000/health > /dev/null; then
    echo "✅ Proxy is healthy"
else
    echo "⚠️  Proxy health check failed (it may still be starting up)"
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "✅ Setup complete! Now start the weather app:"
echo ""
echo "   npm start"
echo ""
echo "Then visit: http://localhost:8080"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Useful commands:"
echo "  docker logs -f split-proxy-local   # View proxy logs"
echo "  curl http://localhost:3000/health  # Check proxy health"
echo "  curl http://localhost:8080/health  # Check app health"
echo ""
echo "To stop the proxy:"
echo "  docker stop split-proxy-local"
echo ""
