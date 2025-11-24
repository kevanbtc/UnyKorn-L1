# Unykorn TLD Dashboard

Beautiful, responsive dashboard for browsing Unykorn L1's TLD franchise economy.

## Features

- 🎨 Beautiful gradient UI matching Unykorn branding
- 📊 Real-time stats: TLDs, franchises, volume
- 🔍 Advanced filtering by category, status, premium
- 🌐 Live on-chain data integration via ethers.js
- 📱 Fully responsive design
- 🚀 Fast API endpoints for explorer integration

## Tech Stack

- **Next.js 14** - React framework with API routes
- **TypeScript** - Type safety
- **Tailwind CSS** - Styling
- **ethers.js v6** - Blockchain interactions
- **SWR** - Data fetching with caching

## Setup

### 1. Install Dependencies

```bash
cd blockscout-tld-dashboard
npm install
```

### 2. Configure Environment

Copy `.env.example` to `.env`:

```bash
cp .env.example .env
```

Update with deployed contract addresses:

```env
NEXT_PUBLIC_RPC_URL=https://rpc.unykorn.org
NEXT_PUBLIC_TLD_REGISTRY=0x... # After deployment
NEXT_PUBLIC_TLD_MASTER_NFT=0x...
NEXT_PUBLIC_FRANCHISE_NFT=0x...
NEXT_PUBLIC_SUBPASS_NFT=0x...
```

### 3. Run Development Server

```bash
npm run dev
```

Dashboard will be available at `http://localhost:3001`

## API Endpoints

### GET /api/tlds

Get all TLDs with optional filtering.

**Query Parameters:**
- `category` - Filter by category (tech, energy, sports, etc.)
- `status` - Filter by status (available, sold, reserved)
- `premium` - Filter premium TLDs (true/false)

**Response:**
```json
{
  "success": true,
  "count": 155,
  "tlds": [
    {
      "label": "ai",
      "category": "tech",
      "status": "available",
      "premium": true,
      "maxFranchises": 50,
      "description": "...",
      "onChain": {
        "tldId": "1",
        "masterOwner": "0x...",
        "franchisesIssued": "5",
        "franchisesAvailable": "45",
        "canIssue": true,
        "active": true
      }
    }
  ]
}
```

### GET /api/tlds/[label]

Get single TLD details.

**Example:** `/api/tlds/ai`

### GET /api/franchises

Get all franchises with optional filtering.

**Query Parameters:**
- `tld` - Filter by TLD label
- `region` - Filter by region

## Deployment

### Option 1: Docker (Recommended)

```bash
# Build image
docker build -t unykorn-tld-dashboard .

# Run container
docker run -p 3001:3001 \
  -e NEXT_PUBLIC_RPC_URL=https://rpc.unykorn.org \
  -e NEXT_PUBLIC_TLD_REGISTRY=0x... \
  unykorn-tld-dashboard
```

### Option 2: Docker Compose

```bash
# Update .env with contract addresses
docker-compose up -d
```

### Option 3: AWS EC2

```bash
# SSH to EC2 instance
ssh -i key.pem ubuntu@instance-ip

# Clone repo
git clone https://github.com/kevanbtc/UnyKorn-L1.git
cd UnyKorn-L1/blockscout-tld-dashboard

# Install dependencies
npm install

# Build production
npm run build

# Start with PM2
pm2 start npm --name tld-dashboard -- start
pm2 save
```

## Integration with Blockscout

### Method 1: Iframe Embed

Add to Blockscout custom pages:

```html
<iframe 
  src="http://localhost:3001" 
  width="100%" 
  height="800px" 
  frameborder="0"
></iframe>
```

### Method 2: Reverse Proxy

Configure nginx to serve dashboard at `/tld`:

```nginx
location /tld/ {
    proxy_pass http://localhost:3001/;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
}
```

### Method 3: Separate Subdomain

Point `tld.scan.unykorn.org` to dashboard:

```nginx
server {
    listen 80;
    server_name tld.scan.unykorn.org;

    location / {
        proxy_pass http://localhost:3001;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
}
```

## Customization

### Branding

Update colors in `tailwind.config.js`:

```javascript
colors: {
  'unykorn': {
    primary: '#6366f1',    // Indigo
    secondary: '#8b5cf6',  // Purple
    accent: '#ec4899',     // Pink
    dark: '#1e1b4b',       // Dark indigo
    light: '#f5f3ff',      // Light purple
  },
}
```

### Add Categories

Update `categories` array in `pages/index.tsx`:

```javascript
const categories = [
  'all', 'tech', 'energy', 'sports', 'finance', 
  'real-estate', 'healthcare', 'entertainment',
  'legal', 'education', 'gaming' // Add more
];
```

## Troubleshooting

### "Cannot read properties of undefined"

- Ensure config files exist: `config/tlds.json`, `config/franchises.json`
- Check they're copied correctly in Dockerfile

### API returns "config data only"

- Contracts not deployed yet, or
- Wrong contract addresses in `.env`

### CORS errors

- Next.js API routes include CORS headers automatically
- If issues persist, check `next.config.js` headers config

## Performance

- SWR caching reduces API calls
- 10s refresh interval for live data
- Lighthouse score: 95+ on all metrics

## Support

- **Docs:** `../docs/TLD_SYSTEM_ARCHITECTURE.md`
- **Deployment:** `../docs/TLD_DEPLOYMENT_GUIDE.md`
- **Explorer:** https://scan.unykorn.org

---

Built with ❤️ for Unykorn L1
