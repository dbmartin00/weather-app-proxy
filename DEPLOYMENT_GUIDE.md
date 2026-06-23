# Split Proxy + Weather App - Complete Deployment Guide

## Overview

This project demonstrates Split/Harness FME proxy architecture with a Node.js weather app that switches between light and dark themes based on the `ui_mode` feature flag.

**Architecture:** Two separate EC2 instances
- Instance 1: Split Proxy (Docker container)
- Instance 2: Weather App (Express server)

## Phase 1: Create Feature Flag in Harness

Before deployment, create the feature flag:

1. Log into Harness FME dashboard
2. Navigate to Feature Flags
3. Create new flag:
   - **Name:** `ui_mode`
   - **Type:** Boolean
   - **Default treatment:** `off` (light mode)
   - **On treatment:** `on` (dark mode)
4. Configure targeting:
   - All users: 50/50 split (or specific user IDs)
5. Save and activate

## Phase 2: Local Testing (Recommended)

Test everything locally before deploying to EC2.

### Step 1: Start Local Proxy

```bash
docker run -d \
  --name split-proxy-local \
  -p 3000:7548 \
  -e SPLIT_EVALUATOR_API_KEY=<YOUR_API_KEY> \
  -e SPLIT_EVALUATOR_AUTH_TOKEN=test-token \
  -e SPLIT_EVALUATOR_SERVER_PORT=7548 \
  -e SPLIT_EVALUATOR_LOG_LEVEL=debug \
  splitsoftware/split-evaluator:latest
```

**Verify proxy:**
```bash
curl http://localhost:3000/health
```

### Step 2: Configure Weather App

```bash
cd weather-app
cp .env.example .env
```

Edit `.env`:
```
SPLIT_API_KEY=your_harness_fme_api_key
SPLIT_PROXY_URL=http://localhost:3000
PORT=8080
NODE_ENV=development
```

### Step 3: Run Weather App

```bash
npm install
npm start
```

Visit: http://localhost:8080

**Expected behavior:**
- ⏰ Timestamp visible in top-right corner, updating live
- 🌡️ Weather dashboard with mock data
- 🎨 Theme (light or dark) based on `ui_mode` flag
- 🔄 Auto-refresh every 10 seconds

### Step 4: Test Flag Toggle

1. In Harness UI, toggle `ui_mode` flag
2. Wait ~30 seconds for proxy to sync
3. Wait for auto-refresh (10s) or refresh browser manually
4. Theme should change between light and dark

## Phase 3: EC2 Infrastructure Setup

### Create Security Groups

**Proxy Security Group:**
```
Inbound Rules:
- Port 3000: Custom TCP, Source: Weather App SG
- Port 22: SSH, Source: Your IP
```

**App Security Group:**
```
Inbound Rules:
- Port 80: HTTP, Source: 0.0.0.0/0
- Port 22: SSH, Source: Your IP
```

### Launch EC2 Instances

**Proxy Instance:**
- AMI: Amazon Linux 2023
- Instance Type: t3.micro
- Security Group: Proxy SG
- Storage: 8 GB GP3
- Key pair: Your existing key

**App Instance:**
- AMI: Amazon Linux 2023
- Instance Type: t3.small
- Security Group: App SG
- Storage: 8 GB GP3
- Key pair: Your existing key

## Phase 4: Deploy Proxy

### Connect to Proxy Instance

```bash
ssh -i your-key.pem ec2-user@<PROXY_PUBLIC_IP>
```

### Upload Deployment Script

From your local machine:
```bash
scp -i your-key.pem weather-app/deploy-proxy.sh ec2-user@<PROXY_PUBLIC_IP>:~/
```

### Run Deployment

```bash
# Set environment variables
export SPLIT_API_KEY="your_harness_fme_api_key"
export SPLIT_AUTH_TOKEN="$(openssl rand -hex 32)"

# Run deployment
bash deploy-proxy.sh
```

### Verify Proxy

```bash
# Check Docker container
docker ps

# Health check
curl http://localhost:3000/health

# View logs
docker logs split-proxy
```

### Note Private IP

```bash
hostname -I
# Example output: 172.31.45.123
```

**Save this IP** - you'll need it for app configuration.

## Phase 5: Deploy Weather App

### Connect to App Instance

```bash
ssh -i your-key.pem ec2-user@<APP_PUBLIC_IP>
```

### Upload Deployment Script

From your local machine:
```bash
scp -i your-key.pem weather-app/deploy-app.sh ec2-user@<APP_PUBLIC_IP>:~/
```

### Run Setup Script

```bash
bash deploy-app.sh
```

### Upload App Files

From your local machine:
```bash
scp -i your-key.pem -r weather-app/server.js weather-app/package.json weather-app/public ec2-user@<APP_PUBLIC_IP>:/opt/weather-app/
```

### Configure Environment

SSH back into the app instance:
```bash
ssh -i your-key.pem ec2-user@<APP_PUBLIC_IP>
cd /opt/weather-app
```

Create `.env`:
```bash
cat > .env <<EOF
SPLIT_API_KEY=your_harness_fme_api_key
SPLIT_PROXY_URL=http://<PROXY_PRIVATE_IP>:3000
PORT=80
NODE_ENV=production
EOF
```

**Replace `<PROXY_PRIVATE_IP>` with the IP from Phase 4.**

### Install Dependencies and Start

```bash
npm install --production
sudo systemctl start weather-app
```

### Verify App

```bash
# Check service status
sudo systemctl status weather-app

# Health check
curl http://localhost/health

# Test weather API
curl http://localhost/api/weather?userId=test-user

# View logs
sudo journalctl -u weather-app -f
```

## Phase 6: End-to-End Testing

### From App Instance (verify proxy connection)

```bash
curl http://<PROXY_PRIVATE_IP>:3000/health
```

Expected:
```json
{"status":"healthy","timestamp":"..."}
```

### From Browser (verify public access)

Visit: `http://<APP_PUBLIC_IP>`

**Checklist:**
- [ ] Page loads without errors
- [ ] Timestamp visible in top-right corner
- [ ] Timestamp updates every second
- [ ] Weather data displays correctly
- [ ] Theme matches `ui_mode` flag (light or dark)
- [ ] 3-day forecast renders properly

**Browser DevTools:**
- Open Console (F12)
- Check for Split SDK initialization logs
- Verify no JavaScript errors

### Test Feature Flag Toggle

1. Open Harness FME dashboard
2. Toggle `ui_mode` flag (off → on or on → off)
3. Wait ~30 seconds for proxy to sync with Harness
4. Browser auto-refreshes after 10 seconds
5. **Verify:** Theme changes between light and dark

### Test Multiple Users

```bash
# Different users may get different treatments
curl http://<APP_PUBLIC_IP>/api/weather?userId=user-1
curl http://<APP_PUBLIC_IP>/api/weather?userId=user-2
curl http://<APP_PUBLIC_IP>/api/weather?userId=user-3
```

Check if `uiMode` varies based on targeting rules.

## Monitoring & Logs

### Weather App Logs

```bash
# Real-time logs
sudo journalctl -u weather-app -f

# Last 100 lines
sudo journalctl -u weather-app -n 100

# Logs since 1 hour ago
sudo journalctl -u weather-app --since "1 hour ago"
```

### Proxy Logs

```bash
# Real-time logs
docker logs -f split-proxy

# Last 100 lines
docker logs --tail 100 split-proxy
```

### Restart Services

```bash
# Restart weather app
sudo systemctl restart weather-app

# Restart proxy
docker restart split-proxy
```

## Troubleshooting

### Issue: App can't reach proxy

**Symptoms:**
- Browser shows error
- Logs show "Failed to connect to proxy"

**Solution:**
```bash
# Check security group allows port 3000 from app instance
# Verify proxy is running
ssh ec2-user@<PROXY_PUBLIC_IP>
docker ps

# Test connectivity from app instance
ssh ec2-user@<APP_PUBLIC_IP>
curl http://<PROXY_PRIVATE_IP>:3000/health
```

### Issue: SDK initialization fails

**Symptoms:**
- App returns 500 errors
- Logs show "SDK ready timeout"

**Solution:**
```bash
# Verify API key is correct
cat /opt/weather-app/.env

# Check proxy logs for errors
docker logs split-proxy | grep ERROR

# Ensure proxy can reach Harness
docker exec split-proxy curl -I https://sdk.split.io
```

### Issue: Feature flag always returns default

**Symptoms:**
- Theme never changes
- `uiMode` always `off`

**Solution:**
```bash
# Check proxy sync status
docker logs split-proxy | grep "sync"

# Verify flag exists in Harness UI
# Ensure flag is activated (not just saved)
# Check targeting rules are configured

# Manual test
curl http://<PROXY_PRIVATE_IP>:3000/api
```

### Issue: Theme not changing after flag toggle

**Symptoms:**
- Flag toggled in Harness UI but theme stays same

**Solution:**
1. Wait 30-60 seconds for proxy to sync
2. Check browser auto-refresh is working (10s interval)
3. Manual refresh: F5 or Cmd+R
4. Verify treatment value is exactly `on` or `off` (case-sensitive)
5. Check browser console for errors

## Cleanup

### Stop Services

```bash
# Weather app
sudo systemctl stop weather-app

# Proxy
docker stop split-proxy
```

### Remove Services

```bash
# Weather app
sudo systemctl disable weather-app
sudo rm /etc/systemd/system/weather-app.service
sudo systemctl daemon-reload

# Proxy
docker rm split-proxy
```

### Terminate EC2 Instances

1. AWS Console → EC2 → Instances
2. Select both instances
3. Instance State → Terminate

## Next Steps

### Add HTTPS

1. Register domain or use Route 53
2. Create ALB (Application Load Balancer)
3. Request SSL certificate from ACM
4. Point ALB to weather app instance
5. Update security group: Allow 443 from ALB

### Add Monitoring

1. Enable CloudWatch Logs for systemd service
2. Create CloudWatch dashboard
3. Set up alarms for 5xx errors, high latency
4. Enable Container Insights for Docker proxy

### Scale Weather App

1. Create AMI from app instance
2. Create Launch Template
3. Create Auto Scaling Group
4. Add ALB for load balancing
5. Configure scaling policies

### Secure Proxy

1. Move proxy to private subnet
2. Use VPC endpoints for Harness connectivity
3. Rotate `SPLIT_AUTH_TOKEN` regularly
4. Enable CloudWatch Container Insights

## Support

**Proxy documentation:** https://developer.harness.io/docs/feature-management-experimentation/sdks-and-infrastructure/optional-infra/split-proxy/

**Split SDK docs:** https://help.split.io/hc/en-us/articles/360020448791-JavaScript-SDK

**Issues:** Check application logs and proxy logs for detailed error messages.
