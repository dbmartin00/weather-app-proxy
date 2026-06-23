#!/bin/bash

# AWS Deployment Script for Split Proxy + Weather App
# This script deploys both the proxy and weather app to EC2

set -e

echo "╔════════════════════════════════════════════════════════════╗"
echo "║  Split Proxy + Weather App - AWS Deployment               ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""

# Gather deployment information
echo "Please provide the following information:"
echo ""

read -p "Proxy instance public IP: " PROXY_PUBLIC_IP
read -p "Proxy SSH key path (e.g., ~/.ssh/proxy-key.pem): " PROXY_KEY
read -p "Weather app instance public IP: " APP_PUBLIC_IP
read -p "App SSH key path (e.g., ~/.ssh/app-key.pem): " APP_KEY

# Expand tilde
PROXY_KEY="${PROXY_KEY/#\~/$HOME}"
APP_KEY="${APP_KEY/#\~/$HOME}"

echo ""
echo "Configuration:"
echo "  Proxy IP: $PROXY_PUBLIC_IP"
echo "  Proxy Key: $PROXY_KEY"
echo "  App IP: $APP_PUBLIC_IP"
echo "  App Key: $APP_KEY"
echo ""

read -p "Does this look correct? (y/n): " CONFIRM
if [[ ! "$CONFIRM" =~ ^[Yy]$ ]]; then
    echo "Deployment cancelled."
    exit 1
fi

echo ""
echo "════════════════════════════════════════════════════════════"
echo "PHASE 1: Deploying Split Proxy"
echo "════════════════════════════════════════════════════════════"
echo ""

# Check if keys exist
if [ ! -f "$PROXY_KEY" ]; then
    echo "❌ Error: Proxy SSH key not found at $PROXY_KEY"
    exit 1
fi

if [ ! -f "$APP_KEY" ]; then
    echo "❌ Error: App SSH key not found at $APP_KEY"
    exit 1
fi

# Upload proxy deployment script
echo "📤 Uploading proxy deployment script..."
scp -i "$PROXY_KEY" -o StrictHostKeyChecking=no deploy-proxy.sh ec2-user@$PROXY_PUBLIC_IP:~/

# Deploy proxy
echo "🚀 Deploying proxy..."
ssh -i "$PROXY_KEY" -o StrictHostKeyChecking=no ec2-user@$PROXY_PUBLIC_IP << 'ENDSSH'
export SPLIT_API_KEY="28bddhnjht06lvi8e5aa9rkmv5glsc40ltaa"
export SPLIT_CLIENT_KEYS="test-token-local"
bash deploy-proxy.sh
echo ""
echo "Getting proxy private IP..."
PRIVATE_IP=$(hostname -I | awk '{print $1}')
echo "Proxy private IP: $PRIVATE_IP"
echo "$PRIVATE_IP" > ~/proxy-private-ip.txt
ENDSSH

# Get the proxy private IP
echo "📥 Getting proxy private IP..."
PROXY_PRIVATE_IP=$(ssh -i "$PROXY_KEY" -o StrictHostKeyChecking=no ec2-user@$PROXY_PUBLIC_IP "cat ~/proxy-private-ip.txt")

echo ""
echo "✅ Proxy deployed successfully!"
echo "   Private IP: $PROXY_PRIVATE_IP"

echo ""
echo "════════════════════════════════════════════════════════════"
echo "PHASE 2: Deploying Weather App"
echo "════════════════════════════════════════════════════════════"
echo ""

# Upload app deployment script
echo "📤 Uploading app deployment script..."
scp -i "$APP_KEY" -o StrictHostKeyChecking=no deploy-app.sh ec2-user@$APP_PUBLIC_IP:~/

# Run app setup
echo "🔧 Running app setup..."
ssh -i "$APP_KEY" -o StrictHostKeyChecking=no ec2-user@$APP_PUBLIC_IP << 'ENDSSH'
bash deploy-app.sh
ENDSSH

# Upload application files
echo "📤 Uploading application files..."
scp -i "$APP_KEY" -o StrictHostKeyChecking=no server.js package.json ec2-user@$APP_PUBLIC_IP:/opt/weather-app/
scp -i "$APP_KEY" -o StrictHostKeyChecking=no -r public ec2-user@$APP_PUBLIC_IP:/opt/weather-app/

# Create .env and start service
echo "⚙️  Configuring and starting weather app..."
ssh -i "$APP_KEY" -o StrictHostKeyChecking=no ec2-user@$APP_PUBLIC_IP << ENDSSH
cd /opt/weather-app

# Create .env file
cat > .env <<EOF
SPLIT_API_KEY=28bddhnjht06lvi8e5aa9rkmv5glsc40ltaa
SPLIT_PROXY_URL=http://$PROXY_PRIVATE_IP:3000
SPLIT_AUTH_TOKEN=test-token-local
PORT=80
NODE_ENV=production
EOF

# Install dependencies
echo "Installing npm packages..."
npm install --production

# Start service
echo "Starting weather app service..."
sudo systemctl start weather-app

# Wait a moment for service to start
sleep 3

# Check status
echo ""
echo "Service status:"
sudo systemctl status weather-app --no-pager | head -10

# Test health endpoint
echo ""
echo "Testing health endpoint..."
curl -s http://localhost/health || echo "Health check failed"
ENDSSH

echo ""
echo "✅ Weather app deployed successfully!"

echo ""
echo "╔════════════════════════════════════════════════════════════╗"
echo "║  Deployment Complete!                                      ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""
echo "🌐 Access your weather app at:"
echo "   http://$APP_PUBLIC_IP"
echo ""
echo "🔍 Verify deployment:"
echo "   curl http://$APP_PUBLIC_IP/health"
echo ""
echo "📊 View logs:"
echo "   Proxy:  ssh -i $PROXY_KEY ec2-user@$PROXY_PUBLIC_IP 'docker logs split-proxy'"
echo "   App:    ssh -i $APP_KEY ec2-user@$APP_PUBLIC_IP 'sudo journalctl -u weather-app -f'"
echo ""
echo "🎛️  Test feature flag:"
echo "   1. Visit http://$APP_PUBLIC_IP in browser"
echo "   2. Toggle 'ui_mode' flag in Harness UI"
echo "   3. Wait 1-2 minutes for SDK_UPDATE"
echo "   4. Watch theme change automatically!"
echo ""
