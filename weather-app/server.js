const express = require('express');
const split = require('@splitsoftware/splitio');
const { SplitFactory } = split;
require('dotenv').config();

const app = express();
const PORT = process.env.PORT || 8080;

// Mock weather data
const WEATHER_DATA = {
  location: 'San Francisco, CA',
  temperature: 72,
  condition: 'Partly Cloudy',
  humidity: 65,
  windSpeed: 8,
  forecast: [
    { day: 'Monday', high: 75, low: 58, condition: 'Sunny' },
    { day: 'Tuesday', high: 73, low: 59, condition: 'Cloudy' },
    { day: 'Wednesday', high: 71, low: 57, condition: 'Rain' }
  ]
};

// Initialize Split SDK with proxy configuration
const factory = SplitFactory({
  core: {
    authorizationKey: process.env.SPLIT_API_KEY,
  },
  urls: {
    sdk: `${process.env.SPLIT_PROXY_URL}/api`,
    events: `${process.env.SPLIT_PROXY_URL}/api`,
    auth: `${process.env.SPLIT_PROXY_URL}/api`,
  },
  sync: {
    requestOptions: {
      headers: {
        'Authorization': `Bearer ${process.env.SPLIT_AUTH_TOKEN || 'test-token-local'}`
      }
    }
  },
  debug: process.env.NODE_ENV === 'development',
  streamingEnabled: true
});

const client = factory.client();

// Store SSE connections for broadcasting flag updates
const sseClients = new Set();

// Listen for SDK_UPDATE events and broadcast to all connected browsers
client.on(client.Event.SDK_UPDATE, () => {
  const timestamp = new Date().toISOString();

  // Get current treatment for ui_mode
  const treatment = client.getTreatment('default-user', 'ui_mode');

  console.log(`[${timestamp}] 🔄 SDK_UPDATE received`);
  console.log(`  Flag: ui_mode`);
  console.log(`  Treatment: ${treatment}`);
  console.log(`  Broadcasting to ${sseClients.size} client(s)`);

  // Broadcast to all connected SSE clients
  sseClients.forEach(clientRes => {
    clientRes.write(`data: ${JSON.stringify({ type: 'SDK_UPDATE', timestamp, flag: 'ui_mode', treatment })}\n\n`);
  });
});

// Serve static HTML
app.use(express.static('public'));

// SSE endpoint for real-time flag updates
app.get('/api/flag-updates', (req, res) => {
  // Set SSE headers
  res.setHeader('Content-Type', 'text/event-stream');
  res.setHeader('Cache-Control', 'no-cache');
  res.setHeader('Connection', 'keep-alive');

  // Send initial connection message
  res.write(`data: ${JSON.stringify({ type: 'CONNECTED', timestamp: new Date().toISOString() })}\n\n`);

  // Add client to set
  sseClients.add(res);
  console.log(`[${new Date().toISOString()}] SSE client connected. Total clients: ${sseClients.size}`);

  // Remove client on disconnect
  req.on('close', () => {
    sseClients.delete(res);
    console.log(`[${new Date().toISOString()}] SSE client disconnected. Total clients: ${sseClients.size}`);
  });
});

// Debug endpoint to list all available splits
app.get('/api/splits', async (req, res) => {
  try {
    await client.ready();
    const manager = factory.manager();
    const splits = manager.splits();
    const splitNames = splits.map(s => s.name);
    res.json({
      count: splitNames.length,
      splits: splitNames,
      allSplitDetails: splits
    });
  } catch (error) {
    console.error('Error listing splits:', error);
    res.status(500).json({ error: 'Failed to list splits' });
  }
});

// API endpoint for weather data with feature flag evaluation
app.get('/api/weather', async (req, res) => {
  try {
    // Ensure SDK is ready
    await client.ready();

    // Get ui_mode treatment
    const userId = req.query.userId || 'default-user';
    const treatment = client.getTreatmentWithConfig(userId, 'ui_mode');

    // Map treatments: 'on' = dark, 'off' or 'control' = light
    const uiMode = treatment.treatment === 'on' ? 'on' : 'off';

    const response = {
      weather: WEATHER_DATA,
      uiMode: uiMode,
      rawTreatment: treatment.treatment,
      config: treatment.config ? JSON.parse(treatment.config) : {},
      timestamp: new Date().toISOString()
    };

    console.log(`[${new Date().toISOString()}] User: ${userId}, Flag: ui_mode, Treatment: ${treatment.treatment} -> ${uiMode}`);
    res.json(response);
  } catch (error) {
    console.error('Error fetching treatment:', error);
    res.status(500).json({
      error: 'Failed to fetch weather data',
      uiMode: 'off', // Default to light mode
      weather: WEATHER_DATA,
      timestamp: new Date().toISOString()
    });
  }
});

// Health check endpoint
app.get('/health', (req, res) => {
  res.json({ status: 'healthy', timestamp: new Date().toISOString() });
});

app.listen(PORT, () => {
  console.log(`Weather app running on port ${PORT}`);
  console.log(`Proxy URL: ${process.env.SPLIT_PROXY_URL}`);
});

// Graceful shutdown
process.on('SIGTERM', () => {
  console.log('SIGTERM received, shutting down gracefully');
  client.destroy();
  process.exit(0);
});
