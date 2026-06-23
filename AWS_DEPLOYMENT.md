# AWS Deployment Guide - Split Proxy + Weather App

## Quick Deployment Steps

### Phase 1: Launch EC2 Instances

**Proxy Instance:**
- AMI: Amazon Linux 2023
- Type: t3.micro
- Security Group: 
  - Port 3000 (from weather app SG)
  - Port 22 (from your IP)

**Weather App Instance:**
- AMI: Amazon Linux 2023
- Type: t3.small
- Security Group:
  - Port 80 (from 0.0.0.0/0)
  - Port 22 (from your IP)

### Phase 2: Deploy Split Proxy

```bash
# SSH to proxy instance
ssh -i your-key.pem ec2-user@<PROXY_PUBLIC_IP>

# Upload deploy script
# (from local: scp -i your-key.pem deploy-proxy.sh ec2-user@<PROXY_PUBLIC_IP>:~/)

# Set environment variables
export SPLIT_API_KEY="28bddhnjht06lvi8e5aa9rkmv5glsc40ltaa"
export SPLIT_CLIENT_KEYS="test-token-local"

# Run deployment
bash deploy-proxy.sh

# Verify
docker ps
docker logs split-proxy

# Note the PRIVATE IP
hostname -I
# Example: 172.31.x.x
```

### Phase 3: Deploy Weather App

```bash
# SSH to app instance
ssh -i your-key.pem ec2-user@<APP_PUBLIC_IP>

# Upload deploy script
# (from local: scp -i your-key.pem deploy-app.sh ec2-user@<APP_PUBLIC_IP>:~/)

# Run setup
bash deploy-app.sh

# Upload app files from local machine
exit
cd /Users/davidmartin/node-workspace/proxy-demo/weather-app
scp -i your-key.pem server.js package.json ec2-user@<APP_PUBLIC_IP>:/opt/weather-app/
scp -i your-key.pem -r public ec2-user@<APP_PUBLIC_IP>:/opt/weather-app/

# SSH back in
ssh -i your-key.pem ec2-user@<APP_PUBLIC_IP>
cd /opt/weather-app

# Create .env file
cat > .env <<EOF
SPLIT_API_KEY=28bddhnjht06lvi8e5aa9rkmv5glsc40ltaa
SPLIT_PROXY_URL=http://<PROXY_PRIVATE_IP>:3000
SPLIT_AUTH_TOKEN=test-token-local
PORT=80
NODE_ENV=production
EOF

# Install and start
npm install --production
sudo systemctl start weather-app

# Verify
sudo systemctl status weather-app
curl http://localhost/health
sudo journalctl -u weather-app -f
```

### Phase 4: Test

1. **Visit:** `http://<APP_PUBLIC_IP>`
2. **Verify:**
   - Page loads with weather dashboard
   - Timestamp updates every second
   - Theme shows current flag state
3. **Toggle flag in Harness UI**
4. **Wait 1-2 minutes**
5. **See theme change automatically** (no page refresh!)

### Troubleshooting

**App can't reach proxy:**
```bash
# From app instance
curl http://<PROXY_PRIVATE_IP>:3000/health
```

**Check proxy logs:**
```bash
ssh ec2-user@<PROXY_PUBLIC_IP>
docker logs split-proxy | tail -50
```

**Check app logs:**
```bash
ssh ec2-user@<APP_PUBLIC_IP>
sudo journalctl -u weather-app -f
```

**Restart services:**
```bash
# Proxy
docker restart split-proxy

# App
sudo systemctl restart weather-app
```

### Environment Variables Reference

**Proxy (.env not needed, set in shell):**
- `SPLIT_API_KEY` - Your Default workspace Prod-Default SDK key
- `SPLIT_CLIENT_KEYS` - Comma-separated client keys (default: test-token-local)

**Weather App (.env required):**
- `SPLIT_API_KEY` - Same as proxy
- `SPLIT_PROXY_URL` - http://PROXY_PRIVATE_IP:3000
- `SPLIT_AUTH_TOKEN` - Client key from SPLIT_CLIENT_KEYS
- `PORT` - 80 for HTTP
- `NODE_ENV` - production

### Architecture

```
User Browser
    ↓ HTTP
Weather App EC2 (Node.js + Express)
    ↓ HTTP (private subnet)
Split Proxy EC2 (Docker)
    ↓ HTTPS (polling ~60s)
Harness FME Cloud
```

**Real-time updates:**
1. Flag changes in Harness
2. Proxy polls and detects change (~60s)
3. Node.js SDK polls proxy and gets update (~60s)
4. SDK fires SDK_UPDATE event
5. Server broadcasts via SSE to all browsers
6. Browser re-fetches treatment and updates UI
7. **Total delay: 1-2 minutes** (acceptable for demo)

### Current Configuration

- **Workspace:** Default
- **Environment:** Prod-Default
- **Flag:** ui_mode
- **Treatments:** off (light mode), on (dark mode)
- **SDK Key:** 28bddhnjht06lvi8e5aa9rkmv5glsc40ltaa
- **Client Key:** test-token-local

### Security Notes

- Proxy only accessible from app instance (security group restriction)
- App publicly accessible on port 80
- API keys in environment variables (not committed to git)
- For production: use AWS Secrets Manager or Parameter Store
