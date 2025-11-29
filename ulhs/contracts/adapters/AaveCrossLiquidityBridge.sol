// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";

/**
 * @title AaveCrossLiquidityBridge
 * @notice Bidirectional liquidity bridge between ULHS and Aave
 * @dev Pull mode: Borrow from Aave into ULHS Hub
 *      Push mode: Supply ULHS assets to Aave for yield
 *      Flash loan arbitrage: Execute flash loans across both systems
 */
contract AaveCrossLiquidityBridge is
    UUPSUpgradeable,
    AccessControlUpgradeable,
    ReentrancyGuardUpgradeable,
    PausableUpgradeable
{
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");
    bytes32 public constant BRIDGE_MANAGER_ROLE = keccak256("BRIDGE_MANAGER_ROLE");

    /// @notice ULHS LiquidityHub address
    address public liquidityHub;

    /// @notice Aave Pool address
    address public aavePool;

    /// @notice Aave Connector address (for flash loans)
    address public aaveConnector;

    /// @notice Bridge liquidity data
    struct BridgeData {
        uint256 totalPushedToAave;      // Total ULHS → Aave
        uint256 totalPulledFromAave;    // Total Aave → ULHS
        uint256 currentAaveBalance;     // Current balance in Aave
        uint256 lastOperationTimestamp;
    }

    /// @notice Bridge data per asset
    mapping(address => BridgeData) public bridgeData;

    /// @notice Supported assets for bridging
    mapping(address => bool) public supportedAssets;

    /// @notice Maximum bridge amount per asset (safety limit)
    mapping(address => uint256) public maxBridgeAmount;

    /// @notice Flash loan receiver callback data
    struct FlashLoanParams {
        address receiver;
        bytes receiverData;
        uint8 operation; // 0 = arbitrage, 1 = refinance
    }

    event LiquidityPushed(
        address indexed asset,
        uint256 amount,
        uint256 aaveBalance
    );

    event LiquidityPulled(
        address indexed asset,
        uint256 amount,
        uint256 aaveBalance
    );

    event FlashLoanArbitrage(
        address indexed asset,
        uint256 amount,
        uint256 profit
    );

    event AssetSupported(address indexed asset, uint256 maxAmount);
    event MaxBridgeAmountUpdated(address indexed asset, uint256 maxAmount);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(
        address _liquidityHub,
        address _aavePool,
        address _aaveConnector,
        address _admin
    ) public initializer {
        __UUPSUpgradeable_init();
        __AccessControl_init();
        __ReentrancyGuard_init();
        __Pausable_init();

        liquidityHub = _liquidityHub;
        aavePool = _aavePool;
        aaveConnector = _aaveConnector;

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(UPGRADER_ROLE, _admin);
        _grantRole(OPERATOR_ROLE, _admin);
        _grantRole(BRIDGE_MANAGER_ROLE, _admin);
    }

    /**
     * @notice Push liquidity from ULHS to Aave (earn yield)
     * @dev Withdraws from Hub, supplies to Aave
     * @param asset Asset to bridge
     * @param amount Amount to push to Aave
     */
    function pushLiquidity(address asset, uint256 amount)
        external
        onlyRole(BRIDGE_MANAGER_ROLE)
        nonReentrant
        whenNotPaused
    {
        require(supportedAssets[asset], "Asset not supported");
        require(amount > 0, "Amount must be > 0");
        
        BridgeData storage data = bridgeData[asset];
        require(
            data.currentAaveBalance + amount <= maxBridgeAmount[asset],
            "Exceeds max bridge amount"
        );

        // Withdraw from ULHS Hub
        ILiquidityHub(liquidityHub).withdrawLiquidity(asset, amount, address(this));

        // Approve Aave Pool
        IERC20(asset).approve(aavePool, amount);

        // Supply to Aave
        IAavePool(aavePool).supply(asset, amount, address(this), 0);

        // Update bridge data
        data.totalPushedToAave += amount;
        data.currentAaveBalance += amount;
        data.lastOperationTimestamp = block.timestamp;

        emit LiquidityPushed(asset, amount, data.currentAaveBalance);
    }

    /**
     * @notice Pull liquidity from Aave to ULHS (inject liquidity)
     * @dev Withdraws from Aave, deposits to Hub
     * @param asset Asset to bridge
     * @param amount Amount to pull from Aave
     */
    function pullLiquidity(address asset, uint256 amount)
        external
        onlyRole(BRIDGE_MANAGER_ROLE)
        nonReentrant
        whenNotPaused
    {
        require(supportedAssets[asset], "Asset not supported");
        require(amount > 0, "Amount must be > 0");
        
        BridgeData storage data = bridgeData[asset];
        require(data.currentAaveBalance >= amount, "Insufficient Aave balance");

        // Withdraw from Aave
        uint256 withdrawn = IAavePool(aavePool).withdraw(asset, amount, address(this));

        // Approve ULHS Hub
        IERC20(asset).approve(liquidityHub, withdrawn);

        // Deposit to ULHS Hub
        ILiquidityHub(liquidityHub).depositLiquidity(asset, withdrawn);

        // Update bridge data
        data.totalPulledFromAave += withdrawn;
        data.currentAaveBalance -= withdrawn;
        data.lastOperationTimestamp = block.timestamp;

        emit LiquidityPulled(asset, withdrawn, data.currentAaveBalance);
    }

    /**
     * @notice Execute flash loan arbitrage across ULHS and Aave
     * @dev Borrows from Aave, executes arbitrage, repays with profit
     * @param asset Asset to flash loan
     * @param amount Flash loan amount
     * @param receiver Address to receive flash loan callback
     * @param receiverData Arbitrary data for receiver
     */
    function executeArbitrage(
        address asset,
        uint256 amount,
        address receiver,
        bytes calldata receiverData
    )
        external
        onlyRole(BRIDGE_MANAGER_ROLE)
        nonReentrant
        whenNotPaused
    {
        require(supportedAssets[asset], "Asset not supported");

        // Encode flash loan parameters
        FlashLoanParams memory params = FlashLoanParams({
            receiver: receiver,
            receiverData: receiverData,
            operation: 0 // arbitrage
        });

        // Execute flash loan via Aave Connector
        IAaveConnector(aaveConnector).executeFlashLoan(
            asset,
            amount,
            address(this),
            abi.encode(params)
        );

        emit FlashLoanArbitrage(asset, amount, 0); // Profit calculated in callback
    }

    /**
     * @notice Flash loan callback (called by Aave)
     * @dev Executes arbitrage logic and repays loan
     */
    function executeOperation(
        address[] calldata assets,
        uint256[] calldata amounts,
        uint256[] calldata premiums,
        address initiator,
        bytes calldata params
    ) external returns (bool) {
        require(msg.sender == aaveConnector, "Unauthorized caller");
        require(initiator == address(this), "Invalid initiator");

        FlashLoanParams memory flashParams = abi.decode(params, (FlashLoanParams));

        // Forward to receiver for arbitrage execution
        IArbitrageReceiver(flashParams.receiver).executeArbitrage(
            assets[0],
            amounts[0],
            flashParams.receiverData
        );

        // Approve repayment (amount + premium)
        uint256 amountOwed = amounts[0] + premiums[0];
        IERC20(assets[0]).approve(aaveConnector, amountOwed);

        return true;
    }

    /**
     * @notice Get bridge status for asset
     * @return data Bridge data struct
     */
    function getBridgeStatus(address asset)
        external
        view
        returns (BridgeData memory data)
    {
        data = bridgeData[asset];
    }

    /**
     * @notice Get net bridge position (positive = ULHS → Aave, negative = Aave → ULHS)
     * @return netPosition Net bridged amount
     */
    function getNetBridgePosition(address asset)
        external
        view
        returns (int256 netPosition)
    {
        BridgeData memory data = bridgeData[asset];
        netPosition = int256(data.totalPushedToAave) - int256(data.totalPulledFromAave);
    }

    /**
     * @notice Add supported asset for bridging
     */
    function addSupportedAsset(address asset, uint256 maxAmount)
        external
        onlyRole(OPERATOR_ROLE)
    {
        supportedAssets[asset] = true;
        maxBridgeAmount[asset] = maxAmount;
        emit AssetSupported(asset, maxAmount);
    }

    /**
     * @notice Update max bridge amount for asset
     */
    function setMaxBridgeAmount(address asset, uint256 maxAmount)
        external
        onlyRole(OPERATOR_ROLE)
    {
        require(supportedAssets[asset], "Asset not supported");
        maxBridgeAmount[asset] = maxAmount;
        emit MaxBridgeAmountUpdated(asset, maxAmount);
    }

    /**
     * @notice Emergency withdraw from Aave (return all to ULHS)
     */
    function emergencyWithdraw(address asset)
        external
        onlyRole(DEFAULT_ADMIN_ROLE)
        nonReentrant
    {
        BridgeData storage data = bridgeData[asset];
        if (data.currentAaveBalance == 0) return;

        uint256 withdrawn = IAavePool(aavePool).withdraw(
            asset,
            type(uint256).max, // Withdraw all
            address(this)
        );

        IERC20(asset).approve(liquidityHub, withdrawn);
        ILiquidityHub(liquidityHub).depositLiquidity(asset, withdrawn);

        data.currentAaveBalance = 0;
        data.lastOperationTimestamp = block.timestamp;
    }

    /**
     * @notice Pause contract
     */
    function pause() external onlyRole(OPERATOR_ROLE) {
        _pause();
    }

    /**
     * @notice Unpause contract
     */
    function unpause() external onlyRole(OPERATOR_ROLE) {
        _unpause();
    }

    /**
     * @dev Authorize upgrade (UUPS pattern)
     */
    function _authorizeUpgrade(address newImplementation)
        internal
        override
        onlyRole(UPGRADER_ROLE)
    {}
}

interface IERC20 {
    function approve(address spender, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

interface ILiquidityHub {
    function withdrawLiquidity(address asset, uint256 amount, address to) external;
    function depositLiquidity(address asset, uint256 amount) external;
}

interface IAavePool {
    function supply(address asset, uint256 amount, address onBehalfOf, uint16 referralCode) external;
    function withdraw(address asset, uint256 amount, address to) external returns (uint256);
}

interface IAaveConnector {
    function executeFlashLoan(
        address asset,
        uint256 amount,
        address receiver,
        bytes calldata params
    ) external;
}

interface IArbitrageReceiver {
    function executeArbitrage(
        address asset,
        uint256 amount,
        bytes calldata data
    ) external;
}
