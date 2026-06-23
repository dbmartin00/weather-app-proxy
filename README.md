# Split Proxy Demo

Demonstration of Split/Harness FME proxy architecture with a weather dashboard that switches themes via feature flags.

## Project Overview

```
User → Weather App (Node.js/Express) → Split Proxy (Docker) → Harness FME Cloud
        ↓
   Themed UI based on ui_mode flag
   (on = dark mode, off = light mode)
```

## What's Inside

### `weather-app/`
Complete weather dashboard application with:
- Node.js Express server
- Split SDK configured for proxy mode
- HTML frontend with light/dark themes
- Mock weather data
- Real-time timestamp display
- Auto-refresh every 10 seconds

### Key Files
- `weather-app/server.js` - Express app with Split SDK
- `weather-app/public/index.html` - Frontend with theme switching
- `weather-app/deploy-proxy.sh` - Deploy Split Proxy to EC2
- `weather-app/deploy-app.sh` - Deploy weather app to EC2
- `weather-app/start-local.sh` - Quick start for local testing
- `DEPLOYMENT_GUIDE.md` - Complete deployment instructions

## Quick Start

### Local Testing

```bash
cd weather-app

# Configure API key
cp .env.example .env
# Edit .env and set SPLIT_API_KEY

# Start proxy and get instructions
./start-local.sh

# In another terminal, start the app
npm start

# Visit http://localhost:8080
```

### EC2 Deployment

See [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) for complete instructions.

**Summary:**
1. Create `ui_mode` feature flag in Harness
2. Launch two EC2 instances (proxy + app)
3. Run `deploy-proxy.sh` on proxy instance
4. Run `deploy-app.sh` on app instance
5. Upload app files and configure
6. Test at `http://<APP_PUBLIC_IP>`

## Features

- ☀️ **Light Mode** - Clean, bright theme (default)
- 🌙 **Dark Mode** - Easy on the eyes theme
- ⏰ **Live Timestamp** - Prominent, always-visible timestamp
- 🌡️ **Weather Data** - Current conditions + 3-day forecast
- 🔄 **Auto-Refresh** - Updates every 10 seconds
- 🎛️ **Feature Flag** - Instant theme switching via Harness UI
- 🔌 **Proxy Architecture** - SDK connects to proxy, not CDN directly

## Architecture Benefits

**Why use a proxy?**
- **Performance** - Cached feature flag data, reduced latency
- **Consistency** - All app instances share same proxy state
- **Efficiency** - Single proxy syncs with Harness, not every SDK
- **Scalability** - Proxy can serve many apps/instances

**Why separate EC2 instances?**
- **Isolation** - Proxy as shared service for multiple apps
- **Security** - Proxy in private subnet (optional)
- **Scaling** - Scale app and proxy independently
- **Realism** - Production-like architecture

## Technology Stack

- **Backend:** Node.js 20 + Express 5
- **Frontend:** Vanilla HTML/CSS/JavaScript (no framework)
- **Feature Flags:** Harness FME (Split SDK)
- **Proxy:** Split Evaluator (Docker)
- **Deployment:** AWS EC2 (Amazon Linux 2023)
- **Process Management:** systemd (weather app), Docker (proxy)

## Documentation

- [weather-app/README.md](weather-app/README.md) - App-specific docs
- [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) - Full deployment guide
- [Harness Proxy Docs](https://developer.harness.io/docs/feature-management-experimentation/sdks-and-infrastructure/optional-infra/split-proxy/)

## API Endpoints

### Weather App

- `GET /` - Web UI
- `GET /health` - Health check
- `GET /api/weather?userId=<id>` - Weather data with flag evaluation

### Split Proxy

- `GET /health` - Proxy health check
- `GET /api` - Split Evaluator API (used by SDK)

## Monitoring

```bash
# Weather app logs
sudo journalctl -u weather-app -f

# Proxy logs
docker logs -f split-proxy

# Test endpoints
curl http://localhost/health
curl http://localhost:3000/health
```

## Troubleshooting

Common issues and solutions in [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md#troubleshooting).

**Quick checks:**
- Verify `ui_mode` flag exists in Harness UI
- Check security groups allow required ports
- Confirm API key is correct in `.env`
- Ensure proxy is running: `docker ps`
- Check app service: `sudo systemctl status weather-app`

## Development

### Add New Feature Flags

1. Create flag in Harness UI
2. Update `server.js` to evaluate the flag:
   ```javascript
   const treatment = client.getTreatmentWithConfig(userId, 'new_flag_name');
   ```
3. Add flag logic to frontend
4. Deploy changes

### Customize Weather Data

Edit `WEATHER_DATA` constant in `server.js`.

### Modify Themes

Edit CSS in `public/index.html`:
- `.light-mode` class for light theme
- `.dark-mode` class for dark theme

## Next Steps

- [ ] Add HTTPS with ALB + ACM certificate
- [ ] Implement Auto Scaling for weather app
- [ ] Move proxy to private subnet
- [ ] Add CloudWatch dashboards
- [ ] Integrate real weather API (OpenWeatherMap)
- [ ] Add user authentication
- [ ] Implement per-user feature targeting
- [ ] Add more feature flags (units toggle, refresh rate, etc.)

## License

MIT
