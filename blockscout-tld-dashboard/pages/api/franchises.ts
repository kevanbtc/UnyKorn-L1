import type { NextApiRequest, NextApiResponse } from 'next';
import { ethers } from 'ethers';
import franchiseConfig from '../../config/franchises.json';

const RPC_URL = process.env.NEXT_PUBLIC_RPC_URL || 'https://rpc.unykorn.org';
const FRANCHISE_NFT_ADDRESS = process.env.NEXT_PUBLIC_FRANCHISE_NFT || '0x0000000000000000000000000000000000000000';

const FRANCHISE_ABI = [
  'function getFranchise(uint256) view returns (tuple(uint256 tldId, string region, string industry, address operator, uint256 franchisePrice, uint256 projectedYield, uint256 actualYield, address xContractAddress, bool frozen))',
  'function totalSupply() view returns (uint256)',
];

export default async function handler(
  req: NextApiRequest,
  res: NextApiResponse
) {
  if (req.method !== 'GET') {
    return res.status(405).json({ error: 'Method not allowed' });
  }

  try {
    const { tld, region } = req.query;

    // Start with config data
    let franchises = [...franchiseConfig];

    // Filter by TLD
    if (tld && tld !== 'all') {
      franchises = franchises.filter(f => f.tld === tld);
    }

    // Filter by region
    if (region) {
      franchises = franchises.filter(f => 
        f.region.toLowerCase().includes((region as string).toLowerCase())
      );
    }

    // Try to enrich with on-chain data if contracts are deployed
    if (FRANCHISE_NFT_ADDRESS !== '0x0000000000000000000000000000000000000000') {
      try {
        const provider = new ethers.JsonRpcProvider(RPC_URL);
        const franchiseNFT = new ethers.Contract(FRANCHISE_NFT_ADDRESS, FRANCHISE_ABI, provider);

        const totalSupply = await franchiseNFT.totalSupply();

        const enrichedFranchises = [];
        for (let i = 1; i <= Number(totalSupply); i++) {
          try {
            const onChainData = await franchiseNFT.getFranchise(i);
            
            // Try to match with config data
            const configFranchise = franchises.find(f => 
              f.region === onChainData.region && f.industry === onChainData.industry
            );

            enrichedFranchises.push({
              ...(configFranchise || {}),
              tokenId: i,
              onChain: {
                tldId: onChainData.tldId.toString(),
                region: onChainData.region,
                industry: onChainData.industry,
                operator: onChainData.operator,
                franchisePrice: ethers.formatEther(onChainData.franchisePrice),
                projectedYield: ethers.formatEther(onChainData.projectedYield),
                actualYield: ethers.formatEther(onChainData.actualYield),
                xContract: onChainData.xContractAddress,
                frozen: onChainData.frozen,
              },
            });
          } catch (error) {
            // Skip if franchise doesn't exist
            continue;
          }
        }

        return res.status(200).json({
          success: true,
          count: enrichedFranchises.length,
          franchises: enrichedFranchises,
        });
      } catch (error) {
        console.error('On-chain data fetch failed:', error);
        // Fall through to return config-only data
      }
    }

    // Return config-only data
    return res.status(200).json({
      success: true,
      count: franchises.length,
      franchises,
      note: 'Showing configuration data only. Deploy contracts to see live on-chain data.',
    });
  } catch (error) {
    console.error('API error:', error);
    return res.status(500).json({ error: 'Internal server error' });
  }
}
