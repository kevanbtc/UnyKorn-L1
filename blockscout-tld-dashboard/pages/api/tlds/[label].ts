import type { NextApiRequest, NextApiResponse } from 'next';
import { ethers } from 'ethers';
import tldConfig from '../../../config/tlds.json';

const RPC_URL = process.env.NEXT_PUBLIC_RPC_URL || 'https://rpc.unykorn.org';
const REGISTRY_ADDRESS = process.env.NEXT_PUBLIC_TLD_REGISTRY || '0x0000000000000000000000000000000000000000';

const REGISTRY_ABI = [
  'function getTldByLabel(string) view returns (tuple(uint256 tldId, string label, string category, address masterOwner, uint256 maxFranchises, uint256 franchisesIssued, bool active, bool premium))',
  'function getFranchiseStats(uint256) view returns (uint256 issued, uint256 max, uint256 available, bool canIssue)',
];

export default async function handler(
  req: NextApiRequest,
  res: NextApiResponse
) {
  if (req.method !== 'GET') {
    return res.status(405).json({ error: 'Method not allowed' });
  }

  const { label } = req.query;

  if (!label || typeof label !== 'string') {
    return res.status(400).json({ error: 'Invalid TLD label' });
  }

  try {
    // Find TLD in config
    const tldFromConfig = tldConfig.find(t => t.label === label);

    if (!tldFromConfig) {
      return res.status(404).json({ error: 'TLD not found' });
    }

    // Try to get on-chain data
    if (REGISTRY_ADDRESS !== '0x0000000000000000000000000000000000000000') {
      try {
        const provider = new ethers.JsonRpcProvider(RPC_URL);
        const registry = new ethers.Contract(REGISTRY_ADDRESS, REGISTRY_ABI, provider);

        const onChainData = await registry.getTldByLabel(label);
        const stats = await registry.getFranchiseStats(onChainData.tldId);

        return res.status(200).json({
          success: true,
          tld: {
            ...tldFromConfig,
            onChain: {
              tldId: onChainData.tldId.toString(),
              masterOwner: onChainData.masterOwner,
              franchisesIssued: stats.issued.toString(),
              franchisesAvailable: stats.available.toString(),
              canIssue: stats.canIssue,
              active: onChainData.active,
            },
          },
        });
      } catch (error) {
        // TLD not yet on-chain, return config data only
      }
    }

    // Return config-only data
    return res.status(200).json({
      success: true,
      tld: tldFromConfig,
      note: 'Showing configuration data only. Deploy contracts to see live on-chain data.',
    });
  } catch (error) {
    console.error('API error:', error);
    return res.status(500).json({ error: 'Internal server error' });
  }
}
