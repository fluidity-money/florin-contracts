// SPDX-License-Identifier: MIT

pragma solidity 0.8.24;

import "./Interfaces/IPriceFeedMock.sol";

contract PriceFeedMock is IPriceFeedMock {
    uint256 private PRICE;

    bool public isStockPaused;

    function setPrice(uint256 _price) external {
        PRICE = _price;
    }

    function getPrice() external view returns (uint256 _price) {
        return PRICE;
    }

    function fetchPrice() public view returns (OracleAnswer memory o) {
        o.lastGoodPrice = PRICE;
        return o;
    }

    function fetchRedemptionPriceNoPauseCheck() public view returns (uint256, uint256, bool) {
        OracleAnswer memory o = fetchPrice();
        return (o.lastGoodPrice, 0, o.oracleDown);
    }

    function fetchRedemptionPrice() external view returns (OracleAnswer memory o) {
        return fetchPrice();
    }

    function lastGoodPrice() external view returns (uint256) {
        return PRICE;
    }
}
