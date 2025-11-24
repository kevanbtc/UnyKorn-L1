import type { NextApiRequest, NextApiResponse } from 'next';
import { ethers } from 'ethers';
import tldConfig from '../../config/tlds.json';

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

  try {
    const { category, status, premium } = req.query;

    // Start with config data
    let tlds = [...tldConfig];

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
