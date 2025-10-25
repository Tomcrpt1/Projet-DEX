// SPDX-License-Identifier: MIT
pragma solidity ^0.8.21;

import {AccessControlled} from "../utils/AccessControlled.sol";

/// @title SyntraConfigRegistry
/// @notice Stores dynamic protocol parameters consumed by the AMM, indexer, and frontend.
contract SyntraConfigRegistry is AccessControlled {
    uint256 public constant BPS = 10_000;

    error SyntraConfigRegistry__InvalidBps();
    error SyntraConfigRegistry__InvalidWindow();
    error SyntraConfigRegistry__InvalidAddress();
    error SyntraConfigRegistry__ZeroValue();

    struct FeeConfig {
        uint256 swapFeeBps;
        uint256 protocolShareBps;
        address feeRecipient;
    }

    struct BoostWindow {
        uint64 start;
        uint64 end;
        uint256 multiplierBps;
    }

    struct DecayConfig {
        uint64 start;
        uint256 weeklyDecayBps;
    }

    /// @notice Snapshot of the point distribution inputs for a specific timestamp.
    struct PointBoostInfo {
        uint256 dailyEmission;
        uint256 activeMultiplierBps;
        uint256 weeksSinceDecayStart;
        uint256 weeklyDecayBps;
    }

    FeeConfig public feeConfig;
    DecayConfig public decayConfig;
    uint256 public dailyEmission;

    BoostWindow[] internal boostWindows;
    mapping(address => bool) public blocklisted;

    event FeesUpdated(uint256 swapFeeBps, uint256 protocolShareBps, address feeRecipient);
    event DailyEmissionUpdated(uint256 dailyEmission);
    event BoostWindowsCleared();
    event BoostWindowConfigured(uint64 indexed start, uint64 indexed end, uint256 multiplierBps);
    event DecayConfigUpdated(uint64 start, uint256 weeklyDecayBps);
    event BlocklistUpdated(address indexed account, bool status, address indexed caller);

    constructor(address owner_, FeeConfig memory initialFees, uint256 initialDailyEmission) AccessControlled(owner_) {
        _updateFees(initialFees.swapFeeBps, initialFees.protocolShareBps, initialFees.feeRecipient);
        _updateDailyEmission(initialDailyEmission);
    }

    function updateFees(uint256 swapFeeBps, uint256 protocolShareBps, address feeRecipient) external onlyOwner {
        _updateFees(swapFeeBps, protocolShareBps, feeRecipient);
    }

    function updateDailyEmission(uint256 newDailyEmission) external onlyOwner {
        _updateDailyEmission(newDailyEmission);
    }

    function setBoostWindows(BoostWindow[] calldata windows) external onlyOwner {
        delete boostWindows;
        emit BoostWindowsCleared();
        uint256 len = windows.length;
        uint64 previousEnd;
        for (uint256 i = 0; i < len; i++) {
            BoostWindow calldata window = windows[i];
            if (window.end <= window.start) revert SyntraConfigRegistry__InvalidWindow();
            if (window.multiplierBps < BPS) revert SyntraConfigRegistry__InvalidBps();
            if (i > 0 && window.start < previousEnd) revert SyntraConfigRegistry__InvalidWindow();
            boostWindows.push(window);
            previousEnd = window.end;
            emit BoostWindowConfigured(window.start, window.end, window.multiplierBps);
        }
    }

    function setDecayConfig(uint64 start, uint256 weeklyDecayBps) external onlyOwner {
        if (weeklyDecayBps > BPS) revert SyntraConfigRegistry__InvalidBps();
        decayConfig = DecayConfig({start: start, weeklyDecayBps: weeklyDecayBps});
        emit DecayConfigUpdated(start, weeklyDecayBps);
    }

    function setBlocklisted(address account, bool status) external onlyAuthorized {
        if (account == address(0)) revert SyntraConfigRegistry__InvalidAddress();
        blocklisted[account] = status;
        emit BlocklistUpdated(account, status, msg.sender);
    }

    function getBoostWindows() external view returns (BoostWindow[] memory windows) {
        BoostWindow[] storage stored = boostWindows;
        uint256 len = stored.length;
        windows = new BoostWindow[](len);
        for (uint256 i = 0; i < len; i++) {
            windows[i] = stored[i];
        }
    }

    function getPointBoostInfo(uint256 timestamp) external view returns (PointBoostInfo memory info) {
        uint256 multiplier = BPS;
        BoostWindow[] memory windows = boostWindows;
        uint256 len = windows.length;
        for (uint256 i = 0; i < len; i++) {
            BoostWindow memory window = windows[i];
            if (timestamp >= window.start && timestamp < window.end) {
                multiplier = window.multiplierBps;
                break;
            }
        }

        uint256 weeksElapsed;
        if (timestamp >= decayConfig.start && decayConfig.start > 0 && decayConfig.weeklyDecayBps > 0) {
            weeksElapsed = (timestamp - decayConfig.start) / 1 weeks;
        }

        info = PointBoostInfo({
            dailyEmission: dailyEmission,
            activeMultiplierBps: multiplier,
            weeksSinceDecayStart: weeksElapsed,
            weeklyDecayBps: decayConfig.weeklyDecayBps
        });
    }

    function _updateFees(uint256 swapFeeBps, uint256 protocolShareBps, address feeRecipient) internal {
        if (swapFeeBps > BPS) revert SyntraConfigRegistry__InvalidBps();
        if (protocolShareBps > swapFeeBps) revert SyntraConfigRegistry__InvalidBps();
        if (feeRecipient == address(0)) revert SyntraConfigRegistry__InvalidAddress();
        feeConfig = FeeConfig({swapFeeBps: swapFeeBps, protocolShareBps: protocolShareBps, feeRecipient: feeRecipient});
        emit FeesUpdated(swapFeeBps, protocolShareBps, feeRecipient);
    }

    function _updateDailyEmission(uint256 newDailyEmission) internal {
        if (newDailyEmission == 0) revert SyntraConfigRegistry__ZeroValue();
        dailyEmission = newDailyEmission;
        emit DailyEmissionUpdated(newDailyEmission);
    }
}
