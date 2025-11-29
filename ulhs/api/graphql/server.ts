import { ApolloServer } from '@apollo/server';
import { startStandaloneServer } from '@apollo/server/standalone';
import { readFileSync } from 'fs';
import { ethers } from 'ethers';
import UnykornLiquiditySDK from '../../sdk/index';

// Load GraphQL schema
const typeDefs = readFileSync('./schema.gql', 'utf-8');

// Initialize provider and SDK
const provider = new ethers.JsonRpcProvider(process.env.RPC_URL || 'https://rpc.unykorn.org');
const sdk = new UnykornLiquiditySDK(
  provider,
  process.env.HUB_REGISTRY_ADDRESS || '',
  process.env.ASSET_REGISTRY_ADDRESS || '',
  process.env.POF_REGISTRY_ADDRESS || '',
  process.env.COMPLIANCE_REGISTRY_ADDRESS || ''
);

// GraphQL resolvers
const resolvers = {
  Query: {
    hubs: async () => {
      return await sdk.getHubs();
    },
    
    hub: async (_: any, { address }: { address: string }) => {
      return await sdk.getHub(address);
    },
    
    spokes: async (_: any, { hubAddress }: { hubAddress: string }) => {
      return await sdk.getSpokes(hubAddress);
    },
    
    assets: async () => {
      return await sdk.getAssets();
    },
    
    asset: async (_: any, { address }: { address: string }) => {
      const assets = await sdk.getAssets();
      return assets.find(a => a.assetAddress.toLowerCase() === address.toLowerCase());
    },
    
    userPosition: async (_: any, { spokeAddress, userAddress }: { spokeAddress: string; userAddress: string }) => {
      const accountData = await sdk.getUserAccountData(spokeAddress, userAddress);
      return {
        user: userAddress,
        spoke: { address: spokeAddress },
        totalCollateralUSD: accountData.totalCollateralUSD.toString(),
        totalDebtUSD: accountData.totalDebtUSD.toString(),
        healthFactor: accountData.healthFactor.toString()
      };
    },
    
    proofOfFunds: async (_: any, { assetAddress }: { assetAddress: string }) => {
      return await sdk.getProofOfFunds(assetAddress);
    },
    
    userCompliance: async (_: any, { userAddress }: { userAddress: string }) => {
      const canSupply = await sdk.canSupply(userAddress);
      const canBorrow = await sdk.canBorrow(userAddress);
      return {
        user: userAddress,
        canSupply,
        canBorrow
      };
    }
  },
  
  Mutation: {
    supply: async (_: any, { spokeAddress, assetAddress, amount }: any, context: any) => {
      const signer = context.signer;
      if (!signer) throw new Error('Authentication required');
      
      const tx = await sdk.connect(signer).supply(spokeAddress, assetAddress, ethers.parseUnits(amount, 18));
      return tx.hash;
    },
    
    borrow: async (_: any, { spokeAddress, hubAddress, assetAddress, amount }: any, context: any) => {
      const signer = context.signer;
      if (!signer) throw new Error('Authentication required');
      
      const tx = await sdk.connect(signer).borrow(spokeAddress, hubAddress, assetAddress, ethers.parseUnits(amount, 18));
      return tx.hash;
    },
    
    repay: async (_: any, { spokeAddress, hubAddress, assetAddress, amount }: any, context: any) => {
      const signer = context.signer;
      if (!signer) throw new Error('Authentication required');
      
      const tx = await sdk.connect(signer).repay(spokeAddress, hubAddress, assetAddress, ethers.parseUnits(amount, 18));
      return tx.hash;
    },
    
    withdraw: async (_: any, { spokeAddress, assetAddress, amount }: any, context: any) => {
      const signer = context.signer;
      if (!signer) throw new Error('Authentication required');
      
      const tx = await sdk.connect(signer).withdraw(spokeAddress, assetAddress, ethers.parseUnits(amount, 18));
      return tx.hash;
    },
    
    executeFlashLoan: async (_: any, { hubAddress, receiverAddress, assetAddress, amount, params }: any, context: any) => {
      const signer = context.signer;
      if (!signer) throw new Error('Authentication required');
      
      const tx = await sdk.connect(signer).executeFlashLoan(hubAddress, receiverAddress, assetAddress, ethers.parseUnits(amount, 18), params);
      return tx.hash;
    }
  }
};

// Start Apollo Server
const server = new ApolloServer({
  typeDefs,
  resolvers,
});

(async () => {
  const { url } = await startStandaloneServer(server, {
    listen: { port: 4000 },
    context: async ({ req }) => {
      // Extract signer from Authorization header if present
      const authHeader = req.headers.authorization;
      if (authHeader) {
        const privateKey = authHeader.replace('Bearer ', '');
        const wallet = new ethers.Wallet(privateKey, provider);
        return { signer: wallet };
      }
      return {};
    },
  });
  
  console.log(`🚀 ULHS GraphQL API ready at ${url}`);
})();
