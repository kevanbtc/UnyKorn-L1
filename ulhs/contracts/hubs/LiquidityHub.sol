// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/security/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/security/PausableUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title LiquidityHub
 * @notice Global liquidity pool manager for the Unykorn Liquidity Hub System
 * @dev Manages cross-spoke liquidity, flash loans, and reserve allocations
 * 
 * Architecture:
 * - Each Hub represents a liquidity pool (e.g., ULH-Stable, ULH-Prime, ULH-Celtic)
 * - Hubs allocate credit lines to Spokes (client-specific borrowing engines)
 * - Supports flash liquidity (uncollateralized credit with same-block repayment)
 * - UUPS upgradeable pattern for governance-controlled evolution
 */
contract LiquidityHub is 
    UUPSUpgradeable, 
    AccessControlUpgradeable, 
    ReentrancyGuardUpgradeable,
    PausableUpgradeable 
{
    using SafeERC20 for IERC20;

    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");
    bytes32 public constant SPOKE_ROLE = keccak256("SPOKE_ROLE");

    /// @notice Hub configuration parameters
    struct HubConfig {
        string name;                    // Hub display name (e.g., "Unykorn Stable Hub")
        address[] supportedAssets;      // Whitelisted assets for this Hub
        uint256 totalLiquidityCap;      // Maximum total liquidity across all assets
        uint256 flashLoanFeeBps;        // Flash loan fee in basis points (e.g., 9 = 0.09%)
        bool isActive;                  // Hub operational status
    }

    /// @notice Per-asset liquidity tracking within Hub
    struct AssetPool {
        uint256 totalSupply;            // Total assets deposited
        uint256 totalAllocated;         // Assets allocated to Spokes
        uint256 totalFlashBorrowed;     // Assets currently in flash loans
        uint256 supplyCap;              // Maximum supply for this asset
    }

    /// @notice Credit line allocation to Spoke contracts
    struct CreditLine {
        address spoke;                  // Spoke contract address
        uint256 limit;                  // Maximum credit available
        uint256 utilized;               // Currently borrowed amount
        bool isActive;                  // Credit line status
    }

    /// @dev Hub configuration storage
    HubConfig public hubConfig;

    /// @dev Asset => AssetPool
    mapping(address => AssetPool) public assetPools;

    /// @dev Spoke address => CreditLine
    mapping(address => CreditLine) public creditLines;

    /// @dev Array of all Spoke addresses with credit lines
    address[] public spokes;

    /// @notice Emitted when liquidity is deposited into Hub
    event LiquidityDeposited(address indexed asset, address indexed provider, uint256 amount);

    /// @notice Emitted when liquidity is withdrawn from Hub
    event LiquidityWithdrawn(address indexed asset, address indexed recipient, uint256 amount);

    /// @notice Emitted when credit is allocated to a Spoke
    event CreditAllocated(address indexed spoke, address indexed asset, uint256 amount);

    /// @notice Emitted when credit is returned from a Spoke
    event CreditReturned(address indexed spoke, address indexed asset, uint256 amount);

    /// @notice Emitted when flash loan is executed
    event FlashLoan(address indexed receiver, address indexed asset, uint256 amount, uint256 fee);

    /// @notice Emitted when Hub configuration is updated
    event HubConfigUpdated(string name, uint256 totalLiquidityCap, uint256 flashLoanFeeBps);

    /// @notice Emitted when credit line is created or updated
    event CreditLineUpdated(address indexed spoke, uint256 limit, bool isActive);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice Initialize the LiquidityHub contract
     * @param _name Hub display name
     * @param _admin Administrator address (receives DEFAULT_ADMIN_ROLE)
     * @param _totalLiquidityCap Maximum total liquidity cap
     * @param _flashLoanFeeBps Flash loan fee in basis points
     */
    function initialize(
        string memory _name,
        address _admin,
        uint256 _totalLiquidityCap,
        uint256 _flashLoanFeeBps
    ) public initializer {
        __UUPSUpgradeable_init();
        __AccessControl_init();
        __ReentrancyGuard_init();
        __Pausable_init();

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(OPERATOR_ROLE, _admin);

        hubConfig = HubConfig({
            name: _name,
            supportedAssets: new address[](0),
            totalLiquidityCap: _totalLiquidityCap,
            flashLoanFeeBps: _flashLoanFeeBps,
            isActive: true
        });

        emit HubConfigUpdated(_name, _totalLiquidityCap, _flashLoanFeeBps);
    }

    /**
     * @notice Deposit liquidity into Hub for a specific asset
     * @param asset Asset address to deposit
     * @param amount Amount to deposit
     */
    function deposit(
        address asset,
        uint256 amount
    ) external nonReentrant whenNotPaused {
        require(amount > 0, "LiquidityHub: zero amount");
        require(_isAssetSupported(asset), "LiquidityHub: asset not supported");

        AssetPool storage pool = assetPools[asset];
        require(
            pool.totalSupply + amount <= pool.supplyCap,
            "LiquidityHub: supply cap exceeded"
        );

        IERC20(asset).safeTransferFrom(msg.sender, address(this), amount);
        pool.totalSupply += amount;

        emit LiquidityDeposited(asset, msg.sender, amount);
    }

    /**
     * @notice Withdraw liquidity from Hub
     * @param asset Asset address to withdraw
     * @param amount Amount to withdraw
     * @param recipient Recipient address
     */
    function withdraw(
        address asset,
        uint256 amount,
        address recipient
    ) external nonReentrant onlyRole(OPERATOR_ROLE) {
        require(amount > 0, "LiquidityHub: zero amount");
        require(recipient != address(0), "LiquidityHub: zero address");

        AssetPool storage pool = assetPools[asset];
        uint256 available = pool.totalSupply - pool.totalAllocated - pool.totalFlashBorrowed;
        require(available >= amount, "LiquidityHub: insufficient liquidity");

        pool.totalSupply -= amount;
        IERC20(asset).safeTransfer(recipient, amount);

        emit LiquidityWithdrawn(asset, recipient, amount);
    }

    /**
     * @notice Allocate credit to a Spoke contract
     * @dev Only callable by Spoke contracts with SPOKE_ROLE
     * @param asset Asset to allocate
     * @param amount Amount to allocate
     */
    function allocateCreditToSpoke(
        address asset,
        uint256 amount
    ) external nonReentrant onlyRole(SPOKE_ROLE) {
        CreditLine storage credit = creditLines[msg.sender];
        require(credit.isActive, "LiquidityHub: credit line inactive");
        require(
            credit.utilized + amount <= credit.limit,
            "LiquidityHub: credit limit exceeded"
        );

        AssetPool storage pool = assetPools[asset];
        uint256 available = pool.totalSupply - pool.totalAllocated - pool.totalFlashBorrowed;
        require(available >= amount, "LiquidityHub: insufficient liquidity");

        pool.totalAllocated += amount;
        credit.utilized += amount;

        IERC20(asset).safeTransfer(msg.sender, amount);

        emit CreditAllocated(msg.sender, asset, amount);
    }

    /**
     * @notice Return credit from a Spoke contract
     * @dev Only callable by Spoke contracts with SPOKE_ROLE
     * @param asset Asset to return
     * @param amount Amount to return
     */
    function returnCreditFromSpoke(
        address asset,
        uint256 amount
    ) external nonReentrant onlyRole(SPOKE_ROLE) {
        CreditLine storage credit = creditLines[msg.sender];
        require(credit.utilized >= amount, "LiquidityHub: invalid return amount");

        AssetPool storage pool = assetPools[asset];

        IERC20(asset).safeTransferFrom(msg.sender, address(this), amount);

        pool.totalAllocated -= amount;
        credit.utilized -= amount;

        emit CreditReturned(msg.sender, asset, amount);
    }

    /**
     * @notice Execute flash loan
     * @param receiver Contract to receive flash loan
     * @param asset Asset to flash loan
     * @param amount Amount to flash loan
     * @param params Arbitrary data to pass to receiver
     */
    function executeFlashLoan(
        address receiver,
        address asset,
        uint256 amount,
        bytes calldata params
    ) external nonReentrant whenNotPaused {
        AssetPool storage pool = assetPools[asset];
        uint256 available = pool.totalSupply - pool.totalAllocated - pool.totalFlashBorrowed;
        require(available >= amount, "LiquidityHub: insufficient liquidity for flash loan");

        uint256 fee = (amount * hubConfig.flashLoanFeeBps) / 10000;
        uint256 balanceBefore = IERC20(asset).balanceOf(address(this));

        pool.totalFlashBorrowed += amount;
        IERC20(asset).safeTransfer(receiver, amount);

        // Execute flash loan callback
        require(
            IFlashLoanReceiver(receiver).executeOperation(
                asset,
                amount,
                fee,
                msg.sender,
                params
            ),
            "LiquidityHub: flash loan callback failed"
        );

        uint256 balanceAfter = IERC20(asset).balanceOf(address(this));
        require(
            balanceAfter >= balanceBefore + fee,
            "LiquidityHub: flash loan not repaid"
        );

        pool.totalFlashBorrowed -= amount;
        pool.totalSupply += fee; // Add fee to Hub liquidity

        emit FlashLoan(receiver, asset, amount, fee);
    }

    /**
     * @notice Add supported asset to Hub
     * @param asset Asset address
     * @param supplyCap Maximum supply cap for this asset
     */
    function addSupportedAsset(
        address asset,
        uint256 supplyCap
    ) external onlyRole(OPERATOR_ROLE) {
        require(asset != address(0), "LiquidityHub: zero address");
        require(!_isAssetSupported(asset), "LiquidityHub: asset already supported");

        hubConfig.supportedAssets.push(asset);
        assetPools[asset] = AssetPool({
            totalSupply: 0,
            totalAllocated: 0,
            totalFlashBorrowed: 0,
            supplyCap: supplyCap
        });
    }

    /**
     * @notice Create or update credit line for Spoke
     * @param spoke Spoke contract address
     * @param limit Credit limit
     * @param isActive Credit line status
     */
    function setCreditLine(
        address spoke,
        uint256 limit,
        bool isActive
    ) external onlyRole(OPERATOR_ROLE) {
        require(spoke != address(0), "LiquidityHub: zero address");

        if (creditLines[spoke].spoke == address(0)) {
            // New credit line
            spokes.push(spoke);
            creditLines[spoke] = CreditLine({
                spoke: spoke,
                limit: limit,
                utilized: 0,
                isActive: isActive
            });
            _grantRole(SPOKE_ROLE, spoke);
        } else {
            // Update existing credit line
            creditLines[spoke].limit = limit;
            creditLines[spoke].isActive = isActive;
        }

        emit CreditLineUpdated(spoke, limit, isActive);
    }

    /**
     * @notice Update Hub configuration
     * @param _totalLiquidityCap New total liquidity cap
     * @param _flashLoanFeeBps New flash loan fee
     */
    function updateHubConfig(
        uint256 _totalLiquidityCap,
        uint256 _flashLoanFeeBps
    ) external onlyRole(OPERATOR_ROLE) {
        require(_flashLoanFeeBps <= 1000, "LiquidityHub: fee too high"); // Max 10%

        hubConfig.totalLiquidityCap = _totalLiquidityCap;
        hubConfig.flashLoanFeeBps = _flashLoanFeeBps;

        emit HubConfigUpdated(hubConfig.name, _totalLiquidityCap, _flashLoanFeeBps);
    }

    /**
     * @notice Get available liquidity for an asset
     * @param asset Asset address
     * @return Available liquidity amount
     */
    function getAvailableLiquidity(address asset) external view returns (uint256) {
        AssetPool memory pool = assetPools[asset];
        return pool.totalSupply - pool.totalAllocated - pool.totalFlashBorrowed;
    }

    /**
     * @notice Get all Spokes with credit lines
     * @return Array of Spoke addresses
     */
    function getAllSpokes() external view returns (address[] memory) {
        return spokes;
    }

    /**
     * @notice Pause Hub operations
     */
    function pause() external onlyRole(OPERATOR_ROLE) {
        _pause();
    }

    /**
     * @notice Unpause Hub operations
     */
    function unpause() external onlyRole(OPERATOR_ROLE) {
        _unpause();
    }

    /**
     * @dev Check if asset is supported by Hub
     */
    function _isAssetSupported(address asset) internal view returns (bool) {
        for (uint256 i = 0; i < hubConfig.supportedAssets.length; i++) {
            if (hubConfig.supportedAssets[i] == asset) {
                return true;
            }
        }
        return false;
    }

    /**
     * @dev UUPS upgrade authorization
     */
    function _authorizeUpgrade(address newImplementation)
        internal
        override
        onlyRole(DEFAULT_ADMIN_ROLE)
    {}
}

/**
 * @title IFlashLoanReceiver
 * @notice Interface for flash loan callback
 */
interface IFlashLoanReceiver {
    /**
     * @notice Execute operation with flash loaned funds
     * @param asset Asset borrowed
     * @param amount Amount borrowed
     * @param fee Fee to repay
     * @param initiator Address that initiated the flash loan
     * @param params Arbitrary data passed from initiator
     * @return True if operation succeeded
     */
    function executeOperation(
        address asset,
        uint256 amount,
        uint256 fee,
        address initiator,
        bytes calldata params
    ) external returns (bool);
}
