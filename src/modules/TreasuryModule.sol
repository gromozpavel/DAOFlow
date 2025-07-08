// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/security/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/token/ERC20/IERC20Upgradeable.sol";
import "../libraries/DataTypes.sol";
import "./RolesModule.sol";

contract TreasuryModule is Initializable, ReentrancyGuardUpgradeable, UUPSUpgradeable {
    RolesModule public rolesModule;
    IERC20Upgradeable public usdc;

    uint256 public treasuryActionCount;
    mapping(uint256 => DataTypes.TreasuryAction) public treasuryActions;

    uint256 public maxSinglePayout;
    uint256 public dailyPayoutLimit;
    uint256 public totalPayoutsToday;
    uint256 public lastPayoutDay;

    event TreasuryActionCreated(
        uint256 indexed actionId,
        address indexed recipient,
        uint256 amount,
        string description
    );
    event TreasuryActionExecuted(uint256 indexed actionId, address indexed recipient, uint256 amount);
    event TreasuryActionCanceled(uint256 indexed actionId);
    event Deposit(address indexed from, uint256 amount);
    event LimitsUpdated(uint256 maxSinglePayout, uint256 dailyPayoutLimit);

    constructor() {
        _disableInitializers();
    }

    function initialize(
        address _rolesModule,
        address _usdc,
        uint256 _maxSinglePayout,
        uint256 _dailyPayoutLimit
    ) external initializer {
        __ReentrancyGuard_init();
        __UUPSUpgradeable_init();

        rolesModule = RolesModule(_rolesModule);
        usdc = IERC20Upgradeable(_usdc);
        maxSinglePayout = _maxSinglePayout;
        dailyPayoutLimit = _dailyPayoutLimit;
        lastPayoutDay = block.timestamp / 1 days;
    }

    function createTreasuryAction(
        address recipient,
        uint256 amount,
        string memory description
    ) external returns (uint256) {
        require(
            rolesModule.hasRole(rolesModule.PROPOSER_ROLE(), msg.sender),
            "Not a proposer"
        );
        require(recipient != address(0), "Invalid recipient");
        require(amount > 0, "Amount must be positive");
        require(amount <= maxSinglePayout, "Exceeds max payout");

        uint256 actionId = ++treasuryActionCount;

        treasuryActions[actionId] = DataTypes.TreasuryAction({
            id: actionId,
            recipient: recipient,
            amount: amount,
            executed: false,
            timestamp: block.timestamp,
            description: description
        });

        emit TreasuryActionCreated(actionId, recipient, amount, description);
        return actionId;
    }

    function executeTreasuryAction(uint256 actionId) external nonReentrant {
        require(
            rolesModule.hasRole(rolesModule.EXECUTOR_ROLE(), msg.sender),
            "Not an executor"
        );

        DataTypes.TreasuryAction storage action = treasuryActions[actionId];
        require(action.id != 0, "Action does not exist");
        require(!action.executed, "Already executed");

        uint256 currentDay = block.timestamp / 1 days;
        if (currentDay != lastPayoutDay) {
            totalPayoutsToday = 0;
            lastPayoutDay = currentDay;
        }

        require(
            totalPayoutsToday + action.amount <= dailyPayoutLimit,
            "Daily limit exceeded"
        );

        action.executed = true;
        totalPayoutsToday += action.amount;

        require(usdc.transfer(action.recipient, action.amount), "Transfer failed");

        emit TreasuryActionExecuted(actionId, action.recipient, action.amount);
    }

    function batchExecuteTreasuryActions(uint256[] calldata actionIds) external nonReentrant {
        require(
            rolesModule.hasRole(rolesModule.EXECUTOR_ROLE(), msg.sender),
            "Not an executor"
        );

        uint256 currentDay = block.timestamp / 1 days;
        if (currentDay != lastPayoutDay) {
            totalPayoutsToday = 0;
            lastPayoutDay = currentDay;
        }

        uint256 totalAmount = 0;

        for (uint256 i = 0; i < actionIds.length; i++) {
            DataTypes.TreasuryAction storage action = treasuryActions[actionIds[i]];
            require(action.id != 0, "Action does not exist");
            require(!action.executed, "Already executed");

            totalAmount += action.amount;
        }

        require(
            totalPayoutsToday + totalAmount <= dailyPayoutLimit,
            "Daily limit exceeded"
        );

        for (uint256 i = 0; i < actionIds.length; i++) {
            DataTypes.TreasuryAction storage action = treasuryActions[actionIds[i]];
            action.executed = true;
            require(usdc.transfer(action.recipient, action.amount), "Transfer failed");
            emit TreasuryActionExecuted(actionIds[i], action.recipient, action.amount);
        }

        totalPayoutsToday += totalAmount;
    }

    function cancelTreasuryAction(uint256 actionId) external {
        require(
            rolesModule.hasRole(rolesModule.ADMIN_ROLE(), msg.sender),
            "Not an admin"
        );

        DataTypes.TreasuryAction storage action = treasuryActions[actionId];
        require(action.id != 0, "Action does not exist");
        require(!action.executed, "Already executed");

        delete treasuryActions[actionId];
        emit TreasuryActionCanceled(actionId);
    }

    function deposit(uint256 amount) external {
        require(amount > 0, "Amount must be positive");
        require(usdc.transferFrom(msg.sender, address(this), amount), "Transfer failed");
        emit Deposit(msg.sender, amount);
    }

    function updateLimits(uint256 _maxSinglePayout, uint256 _dailyPayoutLimit) external {
        require(
            rolesModule.hasRole(rolesModule.ADMIN_ROLE(), msg.sender),
            "Not an admin"
        );
        maxSinglePayout = _maxSinglePayout;
        dailyPayoutLimit = _dailyPayoutLimit;
        emit LimitsUpdated(_maxSinglePayout, _dailyPayoutLimit);
    }

    function getBalance() external view returns (uint256) {
        return usdc.balanceOf(address(this));
    }

    function getTreasuryAction(uint256 actionId) external view returns (DataTypes.TreasuryAction memory) {
        return treasuryActions[actionId];
    }

    function _authorizeUpgrade(address newImplementation) internal override {
        require(
            rolesModule.hasRole(rolesModule.ADMIN_ROLE(), msg.sender),
            "Not an admin"
        );
    }
}
