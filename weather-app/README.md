# Weather App with Split Proxy

Feature flag demonstration showing Split/Harness FME proxy architecture with a weather dashboard that switches between light and dark themes.

## Architecture

```
User Browser → Weather App (EC2:80) → Split Proxy (EC2:3000) → Harness FME Cloud
                ↓
         Render with ui_mode flag
         (on = dark, off = light)
```

## Quick Start - Local Testing

### 1. Start Split Proxy Locally

```bash
docker run -d \
  --name split-proxy-local \
  -p 3000:7548 \
  -e SPLIT_EVALUATOR_API_KEY=your_api_key \
  -e SPLIT_EVALUATOR_AUTH_TOKEN=test-token \
  -e SPLIT_EVALUATOR_SERVER_PORT=7548 \
  -e SPLIT_EVALUATOR_LOG_LEVEL=debug \
  splitsoftware/split-evaluator:latest
```

### 2. Configure Weather App

```bash
cd weather-app
cp .env.example .env
# Edit .env and set your SPLIT_API_KEY
```

**.env:**
```
SPLIT_API_KEY=your_harness_fme_api_key
SPLIT_PROXY_URL=http://localhost:3000
PORT=8080
NODE_ENV=development
```

### 3. Install and Run

```bash
npm install
npm start
```

Visit: http://localhost:8080

### 4. Create Feature Flag in Harness

- Flag name: `ui_mode`
- Type: Boolean
- Treatments: `off` (light), `on` (dark)
- Default: `off`

## EC2 Deployment

### Prerequisites

- Two EC2 instances (Amazon Linux 2023)
  - **Proxy:** t3.micro
  - **App:** t3.small
- Security Groups:
  - Proxy: Port 3000 (from app SG), Port 22 (from your IP)
  - App: Port 80 (0.0.0.0/0), Port 22 (from your IP)

### Deploy Proxy (Instance 1)

```bash
# SSH to proxy instance
ssh -i your-key.pem ec2-user@<PROXY_PUBLIC_IP>

# Set environment variables
export SPLIT_API_KEY="your_api_key"
export SPLIT_AUTH_TOKEN="secure-random-token"

# Copy and run deployment script
# (upload deploy-proxy.sh first)
bash deploy-proxy.sh

# Verify
curl http://localhost:3000/health

# Note the PRIVATE IP
hostname -I
```

### Deploy App (Instance 2)

```bash
# SSH to app instance
ssh -i your-key.pem ec2-user@<APP_PUBLIC_IP>

# Run setup script
bash deploy-app.sh

# Exit and copy app files
exit
scp -i your-key.pem -r ./* ec2-user@<APP_PUBLIC_IP>:/opt/weather-app/

# SSH back in
ssh -i your-key.pem ec2-user@<APP_PUBLIC_IP>

# Create .env
cd /opt/weather-app
cat > .env <<EOF
SPLIT_API_KEY=your_api_key
SPLIT_PROXY_URL=http://<PROXY_PRIVATE_IP>:3000
PORT=80
NODE_ENV=production
EOF

# Install and start
npm install --production
sudo systemctl start weather-app

# Verify
sudo systemctl status weather-app
curl http://localhost/health
```

### Test

Visit: `http://<APP_PUBLIC_IP>`

## Features

- ☀️ Light mode (default)
- 🌙 Dark mode (via `ui_mode` flag)
- ⏰ Prominent real-time timestamp
- 🔄 Auto-refresh every 10 seconds
- 🌡️ Mock weather data with 3-day forecast

## API Endpoints

### `GET /health`
Health check

**Response:**
```json
{
  "status": "healthy",
  "timestamp": "2026-06-23T12:00:00.000Z"
}
```

### `GET /api/weather?userId=<id>`
Weather data with feature flag evaluation

**Response:**
```json
{
  "weather": {
    "location": "San Francisco, CA",
    "temperature": 72,
    "condition": "Partly Cloudy",
    "humidity": 65,
    "windSpeed": 8,
    "forecast": [...]
  },
  "uiMode": "on",
  "config": {},
  "timestamp": "2026-06-23T12:00:00.000Z"
}
```

## Troubleshooting

### App can't connect to proxy
- Check security group allows port 3000 from app instance
- Verify proxy is running: `docker ps`
- Check proxy logs: `docker logs split-proxy`

### SDK initialization fails
- Verify `SPLIT_API_KEY` is correct
- Check proxy health: `curl http://<PROXY_IP>:3000/health`
- Check app logs: `sudo journalctl -u weather-app -f`

### Feature flag not changing
- Verify flag exists in Harness UI
- Check treatment value is exactly `on` or `off` (case-sensitive)
- Wait ~30 seconds for proxy to sync
- Check proxy logs for sync errors

### Theme not updating
- Check browser console for errors
- Verify `/api/weather` returns correct `uiMode`
- Wait for auto-refresh (10 seconds) or refresh manually

## Monitoring

### App Logs
```bash
sudo journalctl -u weather-app -f
```

### Proxy Logs
```bash
docker logs -f split-proxy
```

### Restart Services
```bash
# Restart app
sudo systemctl restart weather-app

# Restart proxy
docker restart split-proxy
```

## Development

### Project Structure
```
weather-app/
├── server.js              # Express + Split SDK
├── package.json           # Dependencies
├── .env.example           # Config template
├── deploy-proxy.sh        # Proxy deployment
├── deploy-app.sh          # App deployment
└── public/
    └── index.html         # Frontend
```

### Mock Data
Edit `WEATHER_DATA` in `server.js` to customize weather information.

### Styling
All CSS is inline in `public/index.html`. Modify `.light-mode` and `.dark-mode` classes to customize themes.

## License

MIT
