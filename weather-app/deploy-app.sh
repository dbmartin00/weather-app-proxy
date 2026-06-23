#!/bin/bash

# Weather App EC2 Deployment Script
# Run this on the weather app EC2 instance after SSH

set -e

echo "=== Weather App EC2 Deployment ==="
echo ""

# Install Node.js 20
echo "📦 Installing Node.js 20..."
curl -fsSL https://rpm.nodesource.com/setup_20.x | sudo bash -
sudo yum install -y nodejs
echo "✅ Node.js installed"
node --version
npm --version
echo ""

# Create app directory
echo "📁 Creating app directory..."
sudo mkdir -p /opt/weather-app
sudo chown ec2-user:ec2-user /opt/weather-app
echo "✅ Directory created: /opt/weather-app"
echo ""

# Create systemd service
echo "⚙️  Creating systemd service..."
sudo tee /etc/systemd/system/weather-app.service > /dev/null <<EOF
[Unit]
Description=Weather App with Split Feature Flags
After=network.target

[Service]
Type=simple
User=ec2-user
WorkingDirectory=/opt/weather-app
ExecStart=/usr/bin/node server.js
Restart=always
RestartSec=10
Environment=NODE_ENV=production

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable weather-app
echo "✅ Systemd service created and enabled"
echo ""

echo "✅ Setup complete!"
echo ""
echo "Next steps:"
echo "  1. Copy app files to /opt/weather-app/"
echo "     scp -r weather-app/* ec2-user@<PUBLIC_IP>:/opt/weather-app/"
echo ""
echo "  2. SSH back in and create .env file:"
echo "     cd /opt/weather-app"
echo "     cat > .env <<EOF"
echo "     SPLIT_API_KEY=your_api_key"
echo "     SPLIT_PROXY_URL=http://<PROXY_PRIVATE_IP>:3000"
echo "     PORT=80"
echo "     NODE_ENV=production"
echo "     EOF"
echo ""
echo "  3. Install dependencies:"
echo "     npm install --production"
echo ""
echo "  4. Start the service:"
echo "     sudo systemctl start weather-app"
echo ""
echo "  5. Verify:"
echo "     sudo systemctl status weather-app"
echo "     curl http://localhost/health"
echo ""
echo "  6. View logs:"
echo "     sudo journalctl -u weather-app -f"
echo ""
