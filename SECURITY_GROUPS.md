# Security Group Configuration

## Security Group 1: Split Proxy SG

**Name:** `split-proxy-sg`

weather-app-sg: sg-09805986151369e11

### Inbound Rules

| Type | Protocol | Port Range | Source | Description |
|------|----------|------------|--------|-------------|
| Custom TCP | TCP | 3000 | `weather-app-sg` | Allow weather app to access proxy API |
| Custom TCP | TCP | 3010 | `weather-app-sg` | Allow weather app to access proxy admin (optional) |
| SSH | TCP | 22 | Your IP / 0.0.0.0/0 | SSH access for management |

### Outbound Rules

| Type | Protocol | Port Range | Destination | Description |
|------|----------|------------|-------------|-------------|
| HTTPS | TCP | 443 | 0.0.0.0/0 | Allow proxy to reach Harness FME |
| HTTP | TCP | 80 | 0.0.0.0/0 | Allow yum updates |
| All traffic | All | All | 0.0.0.0/0 | (Default - can be more restrictive) |

---

## Security Group 2: Weather App SG

**Name:** `weather-app-sg`

split-proxy-sg: sg-0d194e2b0df560974

### Inbound Rules

| Type | Protocol | Port Range | Source | Description |
|------|----------|------------|--------|-------------|
| HTTP | TCP | 80 | 0.0.0.0/0 | Public web access |
| HTTPS | TCP | 443 | 0.0.0.0/0 | HTTPS (if adding SSL later) |
| SSH | TCP | 22 | Your IP / 0.0.0.0/0 | SSH access for management |

### Outbound Rules

| Type | Protocol | Port Range | Destination | Description |
|------|----------|------------|-------------|-------------|
| Custom TCP | TCP | 3000 | `split-proxy-sg` | Access Split Proxy |
| HTTPS | TCP | 443 | 0.0.0.0/0 | NPM package downloads |
| HTTP | TCP | 80 | 0.0.0.0/0 | Yum updates |
| All traffic | All | All | 0.0.0.0/0 | (Default - can be more restrictive) |

---

## AWS Console Setup Steps

### Step 1: Create Proxy Security Group

1. EC2 → Security Groups → Create Security Group
2. Name: `split-proxy-sg`
3. Description: `Security group for Split Proxy instance`
4. VPC: (your default VPC)
5. Add Inbound Rules:
   - **Type:** SSH, **Port:** 22, **Source:** My IP (or 0.0.0.0/0)
   - **Type:** Custom TCP, **Port:** 3000, **Source:** Custom (leave empty for now)
   - **Type:** Custom TCP, **Port:** 3010, **Source:** Custom (leave empty for now)
6. Outbound: Leave default (All traffic)
7. **Create**
8. **Note the Security Group ID** (e.g., sg-0123456789abcdef0)

### Step 2: Create App Security Group

1. EC2 → Security Groups → Create Security Group
2. Name: `weather-app-sg`
3. Description: `Security group for Weather App instance`
4. VPC: (your default VPC)
5. Add Inbound Rules:
   - **Type:** HTTP, **Port:** 80, **Source:** 0.0.0.0/0
   - **Type:** SSH, **Port:** 22, **Source:** My IP (or 0.0.0.0/0)
6. Add Outbound Rules:
   - **Type:** Custom TCP, **Port:** 3000, **Source:** Custom, enter `split-proxy-sg` by name or ID
   - **Type:** HTTPS, **Port:** 443, **Source:** 0.0.0.0/0
   - **Type:** HTTP, **Port:** 80, **Source:** 0.0.0.0/0
7. **Create**
8. **Note the Security Group ID** (e.g., sg-0fedcba9876543210)

### Step 3: Update Proxy Security Group

Now that the app SG exists, update the proxy SG:

1. Go back to `split-proxy-sg`
2. Edit Inbound Rules
3. For ports 3000 and 3010:
   - Change **Source** from Custom to the `weather-app-sg` security group (by name or ID)
4. Save rules

---

## CLI Commands (Alternative)

```bash
# Create Proxy Security Group
aws ec2 create-security-group \
  --group-name split-proxy-sg \
  --description "Security group for Split Proxy" \
  --vpc-id vpc-xxxxxx

# Note the GroupId returned (e.g., sg-proxy123)

# Create App Security Group
aws ec2 create-security-group \
  --group-name weather-app-sg \
  --description "Security group for Weather App" \
  --vpc-id vpc-xxxxxx

# Note the GroupId returned (e.g., sg-app456)

# Add rules to Proxy SG
aws ec2 authorize-security-group-ingress \
  --group-id sg-proxy123 \
  --protocol tcp --port 22 --cidr 0.0.0.0/0

aws ec2 authorize-security-group-ingress \
  --group-id sg-proxy123 \
  --protocol tcp --port 3000 --source-group sg-app456

aws ec2 authorize-security-group-ingress \
  --group-id sg-proxy123 \
  --protocol tcp --port 3010 --source-group sg-app456

# Add rules to App SG
aws ec2 authorize-security-group-ingress \
  --group-id sg-app456 \
  --protocol tcp --port 22 --cidr 0.0.0.0/0

aws ec2 authorize-security-group-ingress \
  --group-id sg-app456 \
  --protocol tcp --port 80 --cidr 0.0.0.0/0
```

---

## Quick Reference

**When launching EC2 instances:**

- **Proxy Instance:** Select `split-proxy-sg`
- **App Instance:** Select `weather-app-sg`

**Port Summary:**
- Port 80: Public HTTP access to weather app
- Port 3000: Internal proxy communication (app → proxy only)
- Port 22: SSH access for both instances

**Network Flow:**
```
Internet → Port 80 → Weather App
Weather App → Port 3000 → Split Proxy (private)
Split Proxy → Port 443 → Harness FME (internet)
```

**Security Notes:**
- Proxy is NOT publicly accessible (only from app SG)
- App IS publicly accessible (port 80)
- SSH is open (consider restricting to your IP only)
- For production: use bastion host, remove 0.0.0.0/0 SSH access
