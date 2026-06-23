#!/bin/bash

# Split Proxy EC2 Deployment Script
# Run this on the proxy EC2 instance after SSH

set -e

echo "=== Split Proxy EC2 Deployment ==="
echo ""

# Check environment variables
if [ -z "$SPLIT_API_KEY" ]; then
    echo "❌ Error: SPLIT_API_KEY environment variable not set"
    echo "Run: export SPLIT_API_KEY=your_api_key"
    exit 1
fi

if [ -z "$SPLIT_CLIENT_KEYS" ]; then
    echo "⚠️  Warning: SPLIT_CLIENT_KEYS not set, using default 'test-token-local'"
    SPLIT_CLIENT_KEYS="test-token-local"
fi

echo "✅ Environment variables configured"
echo ""

# Install Docker
echo "📦 Installing Docker..."
sudo yum update -y
sudo yum install -y docker
sudo service docker start
sudo usermod -a -G docker ec2-user
echo "✅ Docker installed"
echo ""

# Pull Split Proxy image
echo "📥 Pulling Split Proxy image..."
docker pull splitsoftware/split-proxy:latest
echo "✅ Image pulled"
echo ""

# Run Split Proxy container
echo "🚀 Starting Split Proxy..."
docker run -d \
  --name split-proxy \
  --restart unless-stopped \
  -p 3000:3000 \
  -p 3010:3010 \
  -e SPLIT_PROXY_APIKEY="${SPLIT_API_KEY}" \
  -e SPLIT_PROXY_CLIENT_APIKEYS="${SPLIT_CLIENT_KEYS}" \
  splitsoftware/split-proxy:latest

echo ""
echo "✅ Split Proxy deployed and running on ports 3000 and 3010"
echo ""
echo "Verification:"
echo "  docker ps"
echo "  docker logs split-proxy"
echo ""
echo "Next steps:"
echo "  1. Get PRIVATE IP: hostname -I"
echo "  2. Note this IP for weather app configuration"
echo "  3. Ensure security group allows port 3000 from weather app SG"
echo ""
