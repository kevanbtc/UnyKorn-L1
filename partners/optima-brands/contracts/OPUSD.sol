// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Permit.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Pausable.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title OPUSD - Optima USD Stablecoin
 * @notice Fully reserved e-money stablecoin (1:1 USD peg) for Optima International Brands
 * @dev ERC-20 stablecoin with compliance gates, mint/burn controls, and proof-of-reserves
 * 
 * Issuer: Optima Financial
 * Treasury: Optima Global Holdings
 * Built on: Unykorn L1 (ChainID 1337)
 */
contract OPUSD is ERC20, ERC20Permit, ERC20Pausable, AccessControl {
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    bytes32 public constant COMPLIANCE_ROLE = keccak256("COMPLIANCE_ROLE");

    // Compliance registry from OptimaGlobal.ai infrastructure
    address public complianceRegistry;
    
    // Vault proof NFT for reserves attestation
    address public vaultProofContract;
    
    // Redemption fee (10 basis points = 0.1%)
    uint256 public redemptionFeeBps = 10;
    address public feeCollector;
    
    // Circuit breakers
    uint256 public dailyMintLimit = 1_000_000 * 10**6; // $1M default
    uint256 public dailyBurnLimit = 1_000_000 * 10**6; // $1M default
    uint256 public lastMintReset;
    uint256 public lastBurnReset;
    uint256 public todayMintVolume;
    uint256 public todayBurnVolume;
    
    // Blacklist
    mapping(address => bool) public blacklisted;
    
    // Events
    event Minted(address indexed to, uint256 amount, bytes32 depositRef);
    event Burned(address indexed from, uint256 amount, uint256 fee, bytes32 redemptionRef);
    event Blacklisted(address indexed account);
    event Unblacklisted(address indexed account);
    event ComplianceRegistryUpdated(address indexed newRegistry);
    event VaultProofUpdated(address indexed newVaultProof);
    event RedemptionFeeUpdated(uint256 newFeeBps);
    event CircuitBreakerUpdated(uint256 newDailyMintLimit, uint256 newDailyBurnLimit);
    
    constructor(
        address admin,
        address _complianceRegistry,
        address _feeCollector
    ) ERC20("Optima USD", "OPUSD") ERC20Permit("Optima USD") {
        require(admin != address(0), "Invalid admin");
        require(_complianceRegistry != address(0), "Invalid compliance registry");
        require(_feeCollector != address(0), "Invalid fee collector");
        
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(MINTER_ROLE, admin);
        _grantRole(PAUSER_ROLE, admin);
        _grantRole(COMPLIANCE_ROLE, admin);
        
        complianceRegistry = _complianceRegistry;
        feeCollector = _feeCollector;
        lastMintReset = block.timestamp;
        lastBurnReset = block.timestamp;
    }
    
    // ========== MINTING FUNCTIONS ==========
    
    /**
     * @notice Mint OPUSD (only MintController after custodian deposit)
     * @param to Recipient address
     * @param amount Amount to mint (6 decimals)
     * @param depositRef Reference to custodian deposit
     */
    function mint(
        address to,
        uint256 amount,
        bytes32 depositRef
    ) external onlyRole(MINTER_ROLE) whenNotPaused {
        require(to != address(0), "Invalid recipient");
        require(amount > 0, "Amount must be positive");
        require(!blacklisted[to], "Recipient blacklisted");
        
        // Check circuit breaker
        _resetDailyLimitsIfNeeded();
        require(todayMintVolume + amount <= dailyMintLimit, "Daily mint limit exceeded");
        
        todayMintVolume += amount;
        _mint(to, amount);
        
        emit Minted(to, amount, depositRef);
    }
    
    /**
     * @notice Burn OPUSD for redemption
     * @param amount Amount to burn
     * @param redemptionRef Reference for off-chain redemption
     */
    function burn(
        uint256 amount,
        bytes32 redemptionRef
    ) external whenNotPaused {
        require(amount > 0, "Amount must be positive");
        require(!blacklisted[msg.sender], "Account blacklisted");
        require(balanceOf(msg.sender) >= amount, "Insufficient balance");
        
        // Check circuit breaker
        _resetDailyLimitsIfNeeded();
        require(todayBurnVolume + amount <= dailyBurnLimit, "Daily burn limit exceeded");
        
        // Calculate redemption fee (0.1%)
        uint256 fee = (amount * redemptionFeeBps) / 10000;
        uint256 netAmount = amount - fee;
        
        todayBurnVolume += amount;
        
        // Burn full amount, transfer fee to collector
        _burn(msg.sender, amount);
        if (fee > 0) {
            _mint(feeCollector, fee);
        }
        
        emit Burned(msg.sender, netAmount, fee, redemptionRef);
    }
    
    // ========== TRANSFER OVERRIDES (COMPLIANCE) ==========
    
    /**
     * @notice Override transfer with compliance checks
     */
    function transfer(address to, uint256 amount) public override whenNotPaused returns (bool) {
        require(!blacklisted[msg.sender], "Sender blacklisted");
        require(!blacklisted[to], "Recipient blacklisted");
        
        // Check compliance registry
        if (complianceRegistry != address(0)) {
            require(_isCompliant(msg.sender), "Sender not compliant");
            require(_isCompliant(to), "Recipient not compliant");
        }
        
        return super.transfer(to, amount);
    }
    
    /**
     * @notice Override transferFrom with compliance checks
     */
    function transferFrom(address from, address to, uint256 amount) public override whenNotPaused returns (bool) {
        require(!blacklisted[from], "Sender blacklisted");
        require(!blacklisted[to], "Recipient blacklisted");
        
        // Check compliance registry
        if (complianceRegistry != address(0)) {
            require(_isCompliant(from), "Sender not compliant");
            require(_isCompliant(to), "Recipient not compliant");
        }
        
        return super.transferFrom(from, to, amount);
    }
    
    // ========== COMPLIANCE FUNCTIONS ==========
    
    /**
     * @notice Check if address is compliant
     */
    function _isCompliant(address account) internal view returns (bool) {
        // Call ComplianceRegistry.isCompliant()
        (bool success, bytes memory data) = complianceRegistry.staticcall(
            abi.encodeWithSignature("isCompliant(address)", account)
        );
        
        if (!success || data.length == 0) {
            return false;
        }
        
        return abi.decode(data, (bool));
    }
    
    /**
     * @notice Blacklist address
     */
    function blacklist(address account) external onlyRole(COMPLIANCE_ROLE) {
        require(account != address(0), "Invalid account");
        blacklisted[account] = true;
        emit Blacklisted(account);
    }
    
    /**
     * @notice Remove address from blacklist
     */
    function unblacklist(address account) external onlyRole(COMPLIANCE_ROLE) {
        blacklisted[account] = false;
        emit Unblacklisted(account);
    }
    
    // ========== ADMIN FUNCTIONS ==========
    
    /**
     * @notice Update compliance registry
     */
    function setComplianceRegistry(address newRegistry) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newRegistry != address(0), "Invalid registry");
        complianceRegistry = newRegistry;
        emit ComplianceRegistryUpdated(newRegistry);
    }
    
    /**
     * @notice Update vault proof contract
     */
    function setVaultProofContract(address newVaultProof) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newVaultProof != address(0), "Invalid vault proof");
        vaultProofContract = newVaultProof;
        emit VaultProofUpdated(newVaultProof);
    }
    
    /**
     * @notice Update redemption fee
     */
    function setRedemptionFee(uint256 newFeeBps) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newFeeBps <= 100, "Fee too high"); // Max 1%
        redemptionFeeBps = newFeeBps;
        emit RedemptionFeeUpdated(newFeeBps);
    }
    
    /**
     * @notice Update circuit breaker limits
     */
    function setCircuitBreakers(
        uint256 newDailyMintLimit,
        uint256 newDailyBurnLimit
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        dailyMintLimit = newDailyMintLimit;
        dailyBurnLimit = newDailyBurnLimit;
        emit CircuitBreakerUpdated(newDailyMintLimit, newDailyBurnLimit);
    }
    
    /**
     * @notice Pause contract (emergency)
     */
    function pause() external onlyRole(PAUSER_ROLE) {
        _pause();
    }
    
    /**
     * @notice Unpause contract
     */
    function unpause() external onlyRole(PAUSER_ROLE) {
        _unpause();
    }
    
    // ========== INTERNAL FUNCTIONS ==========
    
    /**
     * @notice Reset daily limits if 24 hours passed
     */
    function _resetDailyLimitsIfNeeded() internal {
        if (block.timestamp >= lastMintReset + 1 days) {
            todayMintVolume = 0;
            lastMintReset = block.timestamp;
        }
        
        if (block.timestamp >= lastBurnReset + 1 days) {
            todayBurnVolume = 0;
            lastBurnReset = block.timestamp;
        }
    }
    
    /**
     * @notice Override decimals to 6 (standard for USD stablecoins)
     */
    function decimals() public pure override returns (uint8) {
        return 6;
    }
    
    /**
     * @notice Required override for multiple inheritance
     */
    function _update(address from, address to, uint256 value) internal override(ERC20, ERC20Pausable) {
        super._update(from, to, value);
    }
}
