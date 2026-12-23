// SPDX-License-Identifier: MIT

pragma solidity 0.8.24;

interface StockTokenInterface {
    function paused() external view returns (bool);
    function oraclePaused() external view returns (bool);
}
