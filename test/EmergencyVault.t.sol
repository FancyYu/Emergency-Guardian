// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "../src/EmergencyVault.sol";

contract EmergencyVaultTest is Test {
    EmergencyVault vault;
    address mockGuardian = address(0x123); // 模拟Guardian地址
    address mockBeneficiary = address(0x456); // 模拟受益人地址

    function setUp() public {
        // 部署合约，并存入1 ETH测试资金
        vault = new EmergencyVault{value: 1 ether}(mockGuardian, mockBeneficiary);
    }

    function testEmergencyTriggerAndPayment() public {
        // 1. 初始状态应为非紧急
        assertEq(vault.emergencyTriggered(), false);

        // 2. 只有Guardian能触发紧急状态（这里需要prank模拟Guardian调用）
        vm.prank(mockGuardian);
        vault.triggerEmergency();
        assertEq(vault.emergencyTriggered(), true);

        // 3. 只有Guardian能在紧急状态下支付
        uint256 paymentAmount = 0.5 ether;
        vm.prank(mockGuardian);
        vault.executePayment(paymentAmount);

        // 4. 验证受益人收到了款项
        assertEq(mockBeneficiary.balance, paymentAmount);
        // 验证合约余额减少
        assertEq(address(vault).balance, 1 ether - paymentAmount);
    }
}
