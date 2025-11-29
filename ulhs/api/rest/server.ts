import express from 'express';
import { ethers } from 'ethers';
import UnykornLiquiditySDK from '../../sdk/index';

const app = express();
app.use(express.json());

// Initialize provider and SDK
const provider = new ethers.JsonRpcProvider(process.env.RPC_URL || 'https://rpc.unykorn.org');
const sdk = new UnykornLiquiditySDK(
  provider,
  process.env.HUB_REGISTRY_ADDRESS || '',
  process.env.ASSET_REGISTRY_ADDRESS || '',
  process.env.POF_REGISTRY_ADDRESS || '',
  process.env.COMPLIANCE_REGISTRY_ADDRESS || ''
);

// Middleware to extract signer from Authorization header
const authMiddleware = (req: any, res: any, next: any) => {
  const authHeader = req.headers.authorization;
  if (authHeader) {
    const privateKey = authHeader.replace('Bearer ', '');
    const wallet = new ethers.Wallet(privateKey, provider);
    req.signer = wallet;
  }
  next();
};

// Hub endpoints
app.get('/api/hubs', async (req, res) => {
  try {
    const hubs = await sdk.getHubs();
    res.json({ success: true, data: hubs });
  } catch (error: any) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/api/hubs/:address', async (req, res) => {
  try {
    const hub = await sdk.getHub(req.params.address);
    res.json({ success: true, data: hub });
  } catch (error: any) {
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/api/hubs/:hubAddress/liquidity/:assetAddress', async (req, res) => {
  try {
    const liquidity = await sdk.getHubLiquidity(req.params.hubAddress, req.params.assetAddress);
    res.json({ success: true, data: { liquidity: liquidity.toString() } });
  } catch (error: any) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Spoke endpoints
app.get('/api/spokes/:hubAddress', async (req, res) => {
  try {
    const spokes = await sdk.getSpokes(req.params.hubAddress);
    res.json({ success: true, data: spokes });
  } catch (error: any) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Asset endpoints
app.get('/api/assets', async (req, res) => {
  try {
    const assets = await sdk.getAssets();
    res.json({ success: true, data: assets });
  } catch (error: any) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// User endpoints
app.get('/api/user/:spokeAddress/:userAddress', async (req, res) => {
  try {
    const accountData = await sdk.getUserAccountData(req.params.spokeAddress, req.params.userAddress);
    res.json({ success: true, data: accountData });
  } catch (error: any) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Proof-of-Funds endpoints
app.get('/api/pof/:assetAddress', async (req, res) => {
  try {
    const pof = await sdk.getProofOfFunds(req.params.assetAddress);
    res.json({ success: true, data: pof });
  } catch (error: any) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Compliance endpoints
app.get('/api/compliance/:userAddress', async (req, res) => {
  try {
    const canSupply = await sdk.canSupply(req.params.userAddress);
    const canBorrow = await sdk.canBorrow(req.params.userAddress);
    res.json({ success: true, data: { canSupply, canBorrow } });
  } catch (error: any) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Supply endpoint
app.post('/api/supply', authMiddleware, async (req: any, res) => {
  try {
    if (!req.signer) {
      return res.status(401).json({ success: false, error: 'Authentication required' });
    }
    
    const { spokeAddress, assetAddress, amount } = req.body;
    const tx = await sdk.connect(req.signer).supply(
      spokeAddress,
      assetAddress,
      ethers.parseUnits(amount, 18)
    );
    res.json({ success: true, data: { txHash: tx.hash } });
  } catch (error: any) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Borrow endpoint
app.post('/api/borrow', authMiddleware, async (req: any, res) => {
  try {
    if (!req.signer) {
      return res.status(401).json({ success: false, error: 'Authentication required' });
    }
    
    const { spokeAddress, hubAddress, assetAddress, amount } = req.body;
    const tx = await sdk.connect(req.signer).borrow(
      spokeAddress,
      hubAddress,
      assetAddress,
      ethers.parseUnits(amount, 18)
    );
    res.json({ success: true, data: { txHash: tx.hash } });
  } catch (error: any) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Repay endpoint
app.post('/api/repay', authMiddleware, async (req: any, res) => {
  try {
    if (!req.signer) {
      return res.status(401).json({ success: false, error: 'Authentication required' });
    }
    
    const { spokeAddress, hubAddress, assetAddress, amount } = req.body;
    const tx = await sdk.connect(req.signer).repay(
      spokeAddress,
      hubAddress,
      assetAddress,
      ethers.parseUnits(amount, 18)
    );
    res.json({ success: true, data: { txHash: tx.hash } });
  } catch (error: any) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Withdraw endpoint
app.post('/api/withdraw', authMiddleware, async (req: any, res) => {
  try {
    if (!req.signer) {
      return res.status(401).json({ success: false, error: 'Authentication required' });
    }
    
    const { spokeAddress, assetAddress, amount } = req.body;
    const tx = await sdk.connect(req.signer).withdraw(
      spokeAddress,
      assetAddress,
      ethers.parseUnits(amount, 18)
    );
    res.json({ success: true, data: { txHash: tx.hash } });
  } catch (error: any) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Flash loan endpoint
app.post('/api/flash', authMiddleware, async (req: any, res) => {
  try {
    if (!req.signer) {
      return res.status(401).json({ success: false, error: 'Authentication required' });
    }
    
    const { hubAddress, receiverAddress, assetAddress, amount, params } = req.body;
    const tx = await sdk.connect(req.signer).executeFlashLoan(
      hubAddress,
      receiverAddress,
      assetAddress,
      ethers.parseUnits(amount, 18),
      params || '0x'
    );
    res.json({ success: true, data: { txHash: tx.hash } });
  } catch (error: any) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Health check
app.get('/health', (req, res) => {
  res.json({ success: true, message: 'ULHS REST API operational' });
});

// Start server
const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
  console.log(`🚀 ULHS REST API running on port ${PORT}`);
});
