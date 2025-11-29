// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/security/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title AaveConnector
 * @notice Integrates Unykorn L1 LiquidityHub with Aave v3 for external liquidity
 * @dev Allows Unykorn Hubs to:
 *      - Supply assets to Aave (earn yield on idle liquidity)
 *      - Borrow from Aave (access external liquidity pools)
 *      - Execute flash loans from Aave
 *      - Manage credit delegation
 * 
 * Architecture:
 * LiquidityHub → AaveConnector → Aave v3 Pool
 * 
 * Use Cases:
 * 1. Hub has excess USDC → Supply to Aave → Earn aUSDC yield
 * 2. Hub needs more USDC → Borrow from Aave → Allocate to Spokes
 * 3. Arbitrage: Flash loan from Aave → Execute on Unykorn → Repay
 * 4. Credit delegation: Institutional clients borrow directly from Aave
 * 
 * Security:
 * - Only OPERATOR_ROLE can execute Aave operations
 * - Credit delegation requires explicit approval
 * - Flash loans require callback verification
 */
contract AaveConnector is 
    UUPSUpgradeable, 
    AccessControlUpgradeable, 
    ReentrancyGuardUpgradeable 
{
    using SafeERC20 for IERC20;

    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");

    /// @notice Aave v3 Pool address (varies by chain)
    /// Ethereum mainnet: 0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2
    /// Polygon: 0x794a61358D6845594F94dc1DB02A252b5b4814aD
    address public aavePool;

    /// @notice Aave v3 Pool Data Provider
    address public aaveDataProvider;

    /// @notice LiquidityHub that owns this connector
    address public liquidityHub;

    /// @notice Total supplied per asset
    mapping(address => uint256) public totalSuppliedToAave;

    /// @notice Total borrowed per asset
    mapping(address => uint256) public totalBorrowedFromAave;

    event SuppliedToAave(address indexed asset, uint256 amount);
    event WithdrawnFromAave(address indexed asset, uint256 amount);
    event BorrowedFromAave(address indexed asset, uint256 amount);
    event RepaidToAave(address indexed asset, uint256 amount);
    event FlashLoanExecuted(address indexed asset, uint256 amount, uint256 premium);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(
        address _admin,
        address _aavePool,
        address _aaveDataProvider,
        address _liquidityHub
    ) public initializer {
        __UUPSUpgradeable_init();
        __AccessControl_init();
        __ReentrancyGuard_init();

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(OPERATOR_ROLE, _admin);

        aavePool = _aavePool;
        aaveDataProvider = _aaveDataProvider;
        liquidityHub = _liquidityHub;
    }

    /**
     * @notice Supply assets to Aave (earn yield on idle liquidity)
     * @param asset Token address to supply
     * @param amount Amount to supply
     * 
     * Example: Hub has 10M USDC idle → Supply to Aave → Earn aUSDC yield
     */
    function supplyToAave(
        address asset,
        uint256 amount
    ) external onlyRole(OPERATOR_ROLE) nonReentrant {
        require(amount > 0, "AaveConnector: zero amount");

        // Pull from LiquidityHub
        IERC20(asset).safeTransferFrom(liquidityHub, address(this), amount);

        // Approve Aave Pool
        IERC20(asset).safeApprove(aavePool, amount);

        // Supply to Aave
        IPool(aavePool).supply(asset, amount, address(this), 0);

        totalSuppliedToAave[asset] += amount;

        emit SuppliedToAave(asset, amount);
    }

    /**
     * @notice Withdraw assets from Aave
     * @param asset Token address to withdraw
     * @param amount Amount to withdraw (type(uint256).max for full balance)
     * @return Actual amount withdrawn
     */
    function withdrawFromAave(
        address asset,
        uint256 amount
    ) external onlyRole(OPERATOR_ROLE) nonReentrant returns (uint256) {
        // Withdraw from Aave (returns actual amount withdrawn)
        uint256 withdrawn = IPool(aavePool).withdraw(asset, amount, liquidityHub);

        totalSuppliedToAave[asset] -= withdrawn;

        emit WithdrawnFromAave(asset, withdrawn);
        return withdrawn;
    }

    /**
     * @notice Borrow assets from Aave
     * @param asset Token address to borrow
     * @param amount Amount to borrow
     * @param interestRateMode 1 = Stable, 2 = Variable
     * 
     * Example: Hub needs 5M USDC → Borrow from Aave → Allocate to Spokes
     */
    function borrowFromAave(
        address asset,
        uint256 amount,
        uint256 interestRateMode
    ) external onlyRole(OPERATOR_ROLE) nonReentrant {
        require(amount > 0, "AaveConnector: zero amount");
        require(interestRateMode == 1 || interestRateMode == 2, "Invalid rate mode");

        // Borrow from Aave (sends to this contract)
        IPool(aavePool).borrow(asset, amount, interestRateMode, 0, address(this));

        // Transfer to LiquidityHub
        IERC20(asset).safeTransfer(liquidityHub, amount);

        totalBorrowedFromAave[asset] += amount;

        emit BorrowedFromAave(asset, amount);
    }

    /**
     * @notice Repay borrowed assets to Aave
     * @param asset Token address to repay
     * @param amount Amount to repay
     * @param interestRateMode 1 = Stable, 2 = Variable
     */
    function repayToAave(
        address asset,
        uint256 amount,
        uint256 interestRateMode
    ) external onlyRole(OPERATOR_ROLE) nonReentrant {
        require(amount > 0, "AaveConnector: zero amount");

        // Pull from LiquidityHub
        IERC20(asset).safeTransferFrom(liquidityHub, address(this), amount);

        // Approve Aave Pool
        IERC20(asset).safeApprove(aavePool, amount);

        // Repay to Aave
        IPool(aavePool).repay(asset, amount, interestRateMode, address(this));

        totalBorrowedFromAave[asset] -= amount;

        emit RepaidToAave(asset, amount);
    }

    /**
     * @notice Execute flash loan from Aave
     * @param assets Array of asset addresses
     * @param amounts Array of amounts to flash loan
     * @param modes Interest rate modes (0 = no debt, 1 = stable, 2 = variable)
     * @param onBehalfOf Address to receive debt tokens (if modes != 0)
     * @param params Arbitrary data to pass to executeOperation callback
     * @param referralCode Aave referral code
     * 
     * Example: Flash loan 10M USDC → Arbitrage Unykorn markets → Repay + premium
     */
    function flashLoan(
        address[] calldata assets,
        uint256[] calldata amounts,
        uint256[] calldata modes,
        address onBehalfOf,
        bytes calldata params,
        uint16 referralCode
    ) external onlyRole(OPERATOR_ROLE) {
        IPool(aavePool).flashLoan(
            address(this),
            assets,
            amounts,
            modes,
            onBehalfOf,
            params,
            referralCode
        );
    }

    /**
     * @notice Aave flash loan callback (called by Aave Pool)
     * @dev This function MUST be implemented to receive flash loans
     */
    function executeOperation(
        address[] calldata assets,
        uint256[] calldata amounts,
        uint256[] calldata premiums,
        address initiator,
        bytes calldata params
    ) external returns (bool) {
        require(msg.sender == aavePool, "AaveConnector: unauthorized caller");
        require(initiator == address(this), "AaveConnector: unauthorized initiator");

        // TODO: Implement flash loan logic here
        // Example: Forward to LiquidityHub for arbitrage execution
        // ILiquidityHub(liquidityHub).executeFlashLoanCallback(assets, amounts, premiums, params);

        // Approve Aave Pool to pull back loan + premium
        for (uint256 i = 0; i < assets.length; i++) {
            uint256 amountOwing = amounts[i] + premiums[i];
            IERC20(assets[i]).safeApprove(aavePool, amountOwing);
            
            emit FlashLoanExecuted(assets[i], amounts[i], premiums[i]);
        }

        return true;
    }

    /**
     * @notice Get aToken balance for an asset
     * @param asset Token address
     * @return aToken balance (represents supplied amount + yield)
     */
    function getATokenBalance(address asset) external view returns (uint256) {
        (address aToken, , ) = IPoolDataProvider(aaveDataProvider).getReserveTokensAddresses(asset);
        return IERC20(aToken).balanceOf(address(this));
    }

    /**
     * @notice Get debt balance for an asset
     * @param asset Token address
     * @return Stable debt + variable debt
     */
    function getDebtBalance(address asset) external view returns (uint256) {
        ( , address stableDebt, address variableDebt) = 
            IPoolDataProvider(aaveDataProvider).getReserveTokensAddresses(asset);
        
        uint256 stableDebtBalance = IERC20(stableDebt).balanceOf(address(this));
        uint256 variableDebtBalance = IERC20(variableDebt).balanceOf(address(this));
        
        return stableDebtBalance + variableDebtBalance;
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
 * @notice Minimal Aave v3 Pool interface
 */
interface IPool {
    function supply(address asset, uint256 amount, address onBehalfOf, uint16 referralCode) external;
    function withdraw(address asset, uint256 amount, address to) external returns (uint256);
    function borrow(address asset, uint256 amount, uint256 interestRateMode, uint16 referralCode, address onBehalfOf) external;
    function repay(address asset, uint256 amount, uint256 interestRateMode, address onBehalfOf) external returns (uint256);
    function flashLoan(
        address receiverAddress,
        address[] calldata assets,
        uint256[] calldata amounts,
        uint256[] calldata modes,
        address onBehalfOf,
        bytes calldata params,
        uint16 referralCode
    ) external;
}

/**
 * @notice Minimal Aave v3 Pool Data Provider interface
 */
interface IPoolDataProvider {
    function getReserveTokensAddresses(address asset) external view returns (
        address aTokenAddress,
        address stableDebtTokenAddress,
        address variableDebtTokenAddress
    );
}
