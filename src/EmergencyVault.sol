// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

interface IActionAdapter {
    function executeAction(address beneficiary, bytes calldata actionData) external;
}

contract EmergencyVault {
    enum Status { Inactive, Active, EmergencyActivated, Completed }
    Status public status;

    address public guardian;
    address public beneficiary;
    address public pendingGuardian;
    uint256 public emergencyActivatedTime;

    mapping(string => address) public actionAdapters;
    mapping(address => uint256) public paidAmount;

    event Deposited(address indexed from, uint256 amount);
    event EmergencyActivated(address indexed by);
    event PaymentExecuted(address indexed to, uint256 amount);
    event GuardianChangeProposed(address indexed newGuardian);
    event GuardianChanged(address indexed oldGuardian, address indexed newGuardian);
    event AdapterRegistered(string indexed assetType, address indexed adapter);

    modifier onlyGuardian() {
        require(msg.sender == guardian, "Unauthorized: Not guardian");
        _;
    }
    modifier onlyInStatus(Status _status) {
        require(status == _status, "Invalid status");
        _;
    }

    constructor(address _guardian, address _beneficiary) payable {
        require(_guardian != address(0) && _beneficiary != address(0), "Invalid address");
        guardian = _guardian;
        beneficiary = _beneficiary;
        status = Status.Active;
        if (msg.value > 0) {
            emit Deposited(msg.sender, msg.value);
        }
    }

    receive() external payable {
        emit Deposited(msg.sender, msg.value);
    }

    // 核心：紧急触发
    function triggerEmergency() external onlyGuardian onlyInStatus(Status.Active) {
        status = Status.EmergencyActivated;
        emergencyActivatedTime = block.timestamp;
        emit EmergencyActivated(msg.sender);
    }

    // 核心：执行原生代币支付
    function executePayment(uint256 amount) external onlyGuardian onlyInStatus(Status.EmergencyActivated) {
        require(address(this).balance >= amount, "Insufficient balance");
        require(paidAmount[beneficiary] == 0, "Payment already made");

        (bool success, ) = beneficiary.call{value: amount}("");
        require(success, "Payment failed");

        paidAmount[beneficiary] = amount;
        emit PaymentExecuted(beneficiary, amount);
    }

    // 核心：执行紧急计划（调用适配器）
    function executeEmergencyPlan(
        string[] calldata assetTypes,
        bytes[] calldata actionData
    ) external onlyGuardian onlyInStatus(Status.EmergencyActivated) {
        require(assetTypes.length == actionData.length, "Mismatched arrays");
        for (uint i = 0; i < assetTypes.length; i++) {
            address adapter = actionAdapters[assetTypes[i]];
            require(adapter != address(0), "Adapter not registered");
            IActionAdapter(adapter).executeAction(beneficiary, actionData[i]);
        }
        status = Status.Completed;
    }

    // 注册适配器
    function registerAdapter(string calldata assetType, address adapter) external onlyGuardian {
        actionAdapters[assetType] = adapter;
        emit AdapterRegistered(assetType, adapter);
    }

    // 安全转移守护者权限
    function proposeNewGuardian(address _newGuardian) external onlyGuardian {
        pendingGuardian = _newGuardian;
        emit GuardianChangeProposed(_newGuardian);
    }
    function acceptGuardianship() external {
        require(msg.sender == pendingGuardian, "Not the pending guardian");
        emit GuardianChanged(guardian, pendingGuardian);
        guardian = pendingGuardian;
        pendingGuardian = address(0);
    }

    // 更新受益人
    function updateBeneficiary(address _newBeneficiary) external {
        require(msg.sender == beneficiary, "Unauthorized: Not beneficiary");
        beneficiary = _newBeneficiary;
    }
}