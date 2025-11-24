import type { NextApiRequest, NextApiResponse } from 'next';
import { ethers } from 'ethers';
import fs from 'fs';
import path from 'path';

const RPC_URL = process.env.NEXT_PUBLIC_RPC_URL || 'http://3.226.97.70:8545';
const REGISTRY_ADDRESS = process.env.NEXT_PUBLIC_TLD_REGISTRY || '0x0000000000000000000000000000000000001337';

const REGISTRY_ABI = [
  'function getTldByLabel(string) view returns (tuple(uint256 tldId, string label, string category, address masterOwner, uint256 maxFranchises, uint256 franchisesIssued, bool active, bool premium))',
  'function getFranchiseStats(uint256) view returns (uint256 issued, uint256 max, uint256 available, bool canIssue)',
];

// Load enhanced TLD data with contract addresses
function loadTLDData() {
  try {
    const explorerConfigPath = path.join(process.cwd(), '..', 'explorer', 'config', 'tlds-with-contracts.json');
    const regularConfigPath = path.join(process.cwd(), '..', 'config', 'tlds.json');
    
    if (fs.existsSync(explorerConfigPath)) {
      return JSON.parse(fs.readFileSync(explorerConfigPath, 'utf-8'));
    } else if (fs.existsSync(regularConfigPath)) {
      return JSON.parse(fs.readFileSync(regularConfigPath, 'utf-8'));
    }
    return [];
  } catch (error) {
    console.error('Error loading TLD data:', error);
    return [];
  }
}

export default async function handler(
  req: NextApiRequest,
  res: NextApiResponse
) {
  if (req.method !== 'GET') {
    return res.status(405).json({ error: 'Method not allowed' });
  }

  try {
    const { category, status, premium } = req.query;

    // Start with config data
    let tlds = loadTLDData();

    // Filter by category
    if (category && category !== 'all') {
      tlds = tlds.filter(tld => tld.category === category);
    }

    // Filter by status
    if (status && status !== 'all') {
      tlds = tlds.filter(tld => tld.status === status);
    }

    // Filter by premium
    if (premium === 'true') {
      tlds = tlds.filter(tld => tld.premium === true);
    }

    // Try to enrich with on-chain data if contracts are deployed
    if (REGISTRY_ADDRESS !== '0x0000000000000000000000000000000000000000') {
      try {
        const provider = new ethers.JsonRpcProvider(RPC_URL);
        const registry = new ethers.Contract(REGISTRY_ADDRESS, REGISTRY_ABI, provider);

        const enrichedTlds = await Promise.all(
          tlds.map(async (tld) => {
            try {
              const onChainData = await registry.getTldByLabel(tld.label);
              const stats = await registry.getFranchiseStats(onChainData.tldId);

              return {
                ...tld,
                onChain: {
                  tldId: onChainData.tldId.toString(),
                  masterOwner: onChainData.masterOwner,
                  franchisesIssued: stats.issued.toString(),
                  franchisesAvailable: stats.available.toString(),
                  canIssue: stats.canIssue,
                  active: onChainData.active,
                },
              };
            } catch (error) {
              // TLD not yet on-chain, return config data only
              return tld;
            }
          })
        );

        return res.status(200).json({
          success: true,
          count: enrichedTlds.length,
          tlds: enrichedTlds,
        });
      } catch (error) {
        console.error('On-chain data fetch failed:', error);
        // Fall through to return config-only data
      }
    }

    // Return config-only data
    return res.status(200).json({
      success: true,
      count: tlds.length,
      tlds,
      note: 'Showing configuration data only. Deploy contracts to see live on-chain data.',
    });
  } catch (error) {
    console.error('API error:', error);
    return res.status(500).json({ error: 'Internal server error' });
  }
}
