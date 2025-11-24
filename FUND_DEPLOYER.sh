#!/bin/bash

echo "=== FUND DEPLOYER FROM VALIDATOR ==="
echo ""

# Get the deployer address from .env
DEPLOYER_ADDRESS=$(grep DEPLOYER_ADDRESS .env 2>/dev/null | cut -d '=' -f2)

if [ -z "$DEPLOYER_ADDRESS" ]; then
    echo "Error: DEPLOYER_ADDRESS not found in .env"
    echo "Run DEPLOY_ALL_CONTRACTS.ps1 first to generate deployer account"
    exit 1
fi

echo "Deployer Address: $DEPLOYER_ADDRESS"
echo "Funding with 1000 ETH..."
echo ""

# The validator's coinbase can sign transactions
# This would need to be executed ON the validator machine with access to the keys

cat << EOF > /tmp/fund_deployer.js
const Web3 = require('web3');
const web3 = new Web3('http://localhost:8545');

async function fund() {
    try {
        const accounts = await web3.eth.getAccounts();
        const validator = accounts[0]; // Coinbase/validator address
        
        console.log('Validator address:', validator);
        console.log('Deployer address:', '$DEPLOYER_ADDRESS');
        
        const balance = await web3.eth.getBalance(validator);
        console.log('Validator balance:', web3.utils.fromWei(balance, 'ether'), 'ETH');
        
        // Send 1000 ETH to deployer
        const tx = await web3.eth.sendTransaction({
            from: validator,
            to: '$DEPLOYER_ADDRESS',
            value: web3.utils.toWei('1000', 'ether'),
            gas: 21000
        });
        
        console.log('✓ Transfer successful!');
        console.log('Transaction hash:', tx.transactionHash);
        
        const newBalance = await web3.eth.getBalance('$DEPLOYER_ADDRESS');
        console.log('Deployer new balance:', web3.utils.fromWei(newBalance, 'ether'), 'ETH');
        
    } catch (error) {
        console.error('Error:', error.message);
        process.exit(1);
    }
}

fund();
EOF

echo "Uploading funding script to validator..."
scp -o StrictHostKeyChecking=no -i "C:/Users/Kevan/donk x/donkx-fastrun.pem" /tmp/fund_deployer.js ubuntu@3.226.97.70:/tmp/

echo "Installing web3 on validator..."
ssh -o StrictHostKeyChecking=no -i "C:/Users/Kevan/donk x/donkx-fastrun.pem" ubuntu@3.226.97.70 "cd /tmp && npm install web3 2>/dev/null"

echo "Executing funding transaction..."
ssh -o StrictHostKeyChecking=no -i "C:/Users/Kevan/donk x/donkx-fastrun.pem" ubuntu@3.226.97.70 "cd /tmp && node fund_deployer.js"

echo ""
echo "=== FUNDING COMPLETE ==="
