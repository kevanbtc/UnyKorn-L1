// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title StableCredit - Brand Store-Credit Tokens
 * @notice Non-tradable, brand-specific store credit (1:1 USD value)
 * @dev ERC-20 with transfer restrictions (allow-list only)
 * 
 * Use Cases:
 * - Loyalty programs (earn credits on purchases)
 * - Refunds (issue credits instead of cash)
 * - Gift cards (pre-loaded credits)
 * - Subscription prepayments
 * 
 * Built on: Unykorn L1 (ChainID 1337)
 * Parent: Optima International Brands
 */
contract StableCredit is ERC20, AccessControl {
    bytes32 public constant ISSUER_ROLE = keccak256("ISSUER_ROLE");
    bytes32 public constant COMPLIANCE_ROLE = keccak256("COMPLIANCE_ROLE");
    
    // Brand information
    string public brandName;
    string public brandWebsite;
    address public parentCompany; // Optima Global Holdings
    
    // Transfer restrictions
    mapping(address => bool) public allowList; // Customers who can hold/receive
    bool public allowListEnabled = true;
    
    // Expiration policy
    uint256 public expirationPeriod = 365 days; // Default: 12 months
    mapping(address => uint256) public lastActivityTimestamp;
    
    // Redemption tracking
    uint256 public totalRedeemed;
    mapping(address => uint256) public redeemedByAddress;
    
    // OPUSD conversion (if enabled)
    address public opusdContract;
    bool public opusdConversionEnabled = false;
    uint256 public conversionFeeBps = 200; // 2% fee to convert to OPUSD
    
    // Events
    event Issued(address indexed to, uint256 amount, string reason);
    event Redeemed(address indexed from, uint256 amount, bytes32 orderId);
    event ConvertedToOPUSD(address indexed from, uint256 creditsAmount, uint256 opusdAmount, uint256 fee);
    event AddedToAllowList(address indexed account);
    event RemovedFromAllowList(address indexed account);
    event ExpirationPeriodUpdated(uint256 newPeriod);
    event CreditsExpired(address indexed account, uint256 amount);
    
    constructor(
        string memory name_,
        string memory symbol_,
        string memory _brandName,
        string memory _brandWebsite,
        address admin,
        address _parentCompany
    ) ERC20(name_, symbol_) {
        require(admin != address(0), "Invalid admin");
        require(_parentCompany != address(0), "Invalid parent company");
        
        brandName = _brandName;
        brandWebsite = _brandWebsite;
        parentCompany = _parentCompany;
        
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(ISSUER_ROLE, admin);
        _grantRole(COMPLIANCE_ROLE, admin);
    }
    
    // ========== ISSUANCE FUNCTIONS ==========
    
    /**
     * @notice Issue store credits (loyalty, refunds, gift cards)
     * @param to Recipient (must be on allow-list)
     * @param amount Amount to issue (6 decimals)
     * @param reason Reason for issuance (e.g., "Loyalty 5%", "Refund Order #123")
     */
    function issue(
        address to,
        uint256 amount,
        string calldata reason
    ) external onlyRole(ISSUER_ROLE) {
        require(to != address(0), "Invalid recipient");
        require(amount > 0, "Amount must be positive");
        
        if (allowListEnabled) {
            require(allowList[to], "Recipient not on allow-list");
        }
        
        _mint(to, amount);
        lastActivityTimestamp[to] = block.timestamp;
        
        emit Issued(to, amount, reason);
    }
    
    /**
     * @notice Batch issue credits (e.g., monthly loyalty payout)
     */
    function batchIssue(
        address[] calldata recipients,
        uint256[] calldata amounts,
        string calldata reason
    ) external onlyRole(ISSUER_ROLE) {
        require(recipients.length == amounts.length, "Array length mismatch");
        require(recipients.length <= 100, "Batch too large");
        
        for (uint256 i = 0; i < recipients.length; i++) {
            require(recipients[i] != address(0), "Invalid recipient");
            require(amounts[i] > 0, "Amount must be positive");
            
            if (allowListEnabled) {
                require(allowList[recipients[i]], "Recipient not on allow-list");
            }
            
            _mint(recipients[i], amounts[i]);
            lastActivityTimestamp[recipients[i]] = block.timestamp;
            
            emit Issued(recipients[i], amounts[i], reason);
        }
    }
    
    // ========== REDEMPTION FUNCTIONS ==========
    
    /**
     * @notice Redeem credits for products (off-chain order processing)
     * @param amount Amount to redeem
     * @param orderId Reference to off-chain order
     */
    function redeem(
        uint256 amount,
        bytes32 orderId
    ) external {
        require(amount > 0, "Amount must be positive");
        require(balanceOf(msg.sender) >= amount, "Insufficient balance");
        
        _burn(msg.sender, amount);
        totalRedeemed += amount;
        redeemedByAddress[msg.sender] += amount;
        lastActivityTimestamp[msg.sender] = block.timestamp;
        
        emit Redeemed(msg.sender, amount, orderId);
    }
    
    /**
     * @notice Convert credits to OPUSD (if enabled)
     * @param amount Amount of credits to convert
     */
    function convertToOPUSD(uint256 amount) external {
        require(opusdConversionEnabled, "Conversion not enabled");
        require(opusdContract != address(0), "OPUSD contract not set");
        require(amount > 0, "Amount must be positive");
        require(balanceOf(msg.sender) >= amount, "Insufficient balance");
        
        // Calculate fee (2% default)
        uint256 fee = (amount * conversionFeeBps) / 10000;
        uint256 netAmount = amount - fee;
        
        // Burn credits
        _burn(msg.sender, amount);
        
        // Mint OPUSD (requires MINTER_ROLE on OPUSD contract)
        (bool success, ) = opusdContract.call(
            abi.encodeWithSignature(
                "mint(address,uint256,bytes32)",
                msg.sender,
                netAmount,
                keccak256(abi.encodePacked("CREDIT_CONVERSION", msg.sender, block.timestamp))
            )
        );
        require(success, "OPUSD mint failed");
        
        lastActivityTimestamp[msg.sender] = block.timestamp;
        
        emit ConvertedToOPUSD(msg.sender, amount, netAmount, fee);
    }
    
    // ========== TRANSFER RESTRICTIONS ==========
    
    /**
     * @notice Override transfer with allow-list check
     */
    function transfer(address to, uint256 amount) public override returns (bool) {
        if (allowListEnabled) {
            require(allowList[msg.sender] || allowList[to], "Transfer restricted");
        }
        
        bool success = super.transfer(to, amount);
        if (success) {
            lastActivityTimestamp[msg.sender] = block.timestamp;
            lastActivityTimestamp[to] = block.timestamp;
        }
        return success;
    }
    
    /**
     * @notice Override transferFrom with allow-list check
     */
    function transferFrom(address from, address to, uint256 amount) public override returns (bool) {
        if (allowListEnabled) {
            require(allowList[from] || allowList[to], "Transfer restricted");
        }
        
        bool success = super.transferFrom(from, to, amount);
        if (success) {
            lastActivityTimestamp[from] = block.timestamp;
            lastActivityTimestamp[to] = block.timestamp;
        }
        return success;
    }
    
    // ========== ALLOW-LIST MANAGEMENT ==========
    
    /**
     * @notice Add address to allow-list
     */
    function addToAllowList(address account) external onlyRole(COMPLIANCE_ROLE) {
        require(account != address(0), "Invalid account");
        allowList[account] = true;
        emit AddedToAllowList(account);
    }
    
    /**
     * @notice Batch add to allow-list
     */
    function batchAddToAllowList(address[] calldata accounts) external onlyRole(COMPLIANCE_ROLE) {
        require(accounts.length <= 100, "Batch too large");
        
        for (uint256 i = 0; i < accounts.length; i++) {
            require(accounts[i] != address(0), "Invalid account");
            allowList[accounts[i]] = true;
            emit AddedToAllowList(accounts[i]);
        }
    }
    
    /**
     * @notice Remove address from allow-list
     */
    function removeFromAllowList(address account) external onlyRole(COMPLIANCE_ROLE) {
        allowList[account] = false;
        emit RemovedFromAllowList(account);
    }
    
    /**
     * @notice Toggle allow-list enforcement
     */
    function setAllowListEnabled(bool enabled) external onlyRole(DEFAULT_ADMIN_ROLE) {
        allowListEnabled = enabled;
    }
    
    // ========== EXPIRATION MANAGEMENT ==========
    
    /**
     * @notice Check if credits are expired
     */
    function isExpired(address account) public view returns (bool) {
        if (balanceOf(account) == 0) return false;
        return block.timestamp > lastActivityTimestamp[account] + expirationPeriod;
    }
    
    /**
     * @notice Expire credits for inactive accounts
     */
    function expireCredits(address account) external onlyRole(ISSUER_ROLE) {
        require(isExpired(account), "Credits not expired");
        
        uint256 balance = balanceOf(account);
        _burn(account, balance);
        
        emit CreditsExpired(account, balance);
    }
    
    /**
     * @notice Update expiration period
     */
    function setExpirationPeriod(uint256 newPeriod) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newPeriod >= 90 days, "Period too short");
        require(newPeriod <= 730 days, "Period too long");
        expirationPeriod = newPeriod;
        emit ExpirationPeriodUpdated(newPeriod);
    }
    
    // ========== OPUSD CONVERSION CONFIG ==========
    
    /**
     * @notice Enable/disable OPUSD conversion
     */
    function setOPUSDConversion(
        address _opusdContract,
        bool enabled,
        uint256 feeBps
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(_opusdContract != address(0), "Invalid OPUSD contract");
        require(feeBps <= 500, "Fee too high"); // Max 5%
        
        opusdContract = _opusdContract;
        opusdConversionEnabled = enabled;
        conversionFeeBps = feeBps;
    }
    
    // ========== VIEW FUNCTIONS ==========
    
    /**
     * @notice Get credits remaining until expiration
     */
    function daysUntilExpiration(address account) external view returns (uint256) {
        if (balanceOf(account) == 0) return 0;
        
        uint256 expirationTime = lastActivityTimestamp[account] + expirationPeriod;
        if (block.timestamp >= expirationTime) return 0;
        
        return (expirationTime - block.timestamp) / 1 days;
    }
    
    /**
     * @notice Override decimals to 6 (standard for USD-value tokens)
     */
    function decimals() public pure override returns (uint8) {
        return 6;
    }
}
