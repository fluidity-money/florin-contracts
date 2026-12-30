// SPDX-License-Identifier: BUSL-1.1

pragma solidity 0.8.24;

import "./RobinhoodPriceFeedBase.sol";

import "../Dependencies/StockTokenInterface.sol";

import {Ownable} from "src/Dependencies/Ownable.sol";

// import "forge-std/console2.sol";

struct HolidayWord {
    uint256 key;
    uint256 value;
}

uint256 constant SPY_STALENESS_THRESHOLD = 26 hours;

contract SPYPriceFeed is RobinhoodPriceFeedBase, Ownable {
    event HolidayWordUpdated(uint key, uint256 newValue);
    event StockMarketWordUpdated(uint256 word);

    uint256 public stockMarketHoursWord;
    // Keys are NYSE-local days since the Unix epoch.
    mapping(uint => uint256) public holidayWords;

    StockTokenInterface public stockToken;

    // Last timestamp of the price update.
    uint256 public lastTimestampUpdate;

    constructor(address _ethUsdOracleAddress, address _borrowerOperationsAddress, address _stockToken, uint256 _stockMarketHoursWord, HolidayWord[] memory _holidayWords, address _governance)
        RobinhoodPriceFeedBase(_ethUsdOracleAddress, _borrowerOperationsAddress)
        Ownable(_governance)
    {
        require(_holidayWords.length > 0);

        stockToken = StockTokenInterface(_stockToken);

        (lastGoodPrice, lastTimestampUpdate,) =_fetchPricePrimary();

        stockMarketHoursWord = _stockMarketHoursWord;
        emit StockMarketWordUpdated(_stockMarketHoursWord);
        for (uint i = 0; i < _holidayWords.length; ++i) {
            holidayWords[_holidayWords[i].key] = _holidayWords[i].value;
            emit HolidayWordUpdated(_holidayWords[i].key, _holidayWords[i].value);
        }

        // Check the oracle didn't already fail
        assert(priceSource == PriceSource.primary);
    }

    function fetchPriceNoPauseCheck() public returns (uint256 lastValue, uint256 timestamp, bool oracleDown) {
        // If branch is live and the primary oracle setup has been working, try to use it
        if (priceSource == PriceSource.primary) {
            (lastValue, timestamp, oracleDown) = _fetchPricePrimary();
            lastGoodPrice = lastValue;
            lastTimestampUpdate = timestamp;
            return (lastValue, timestamp, oracleDown);
        }

        // Otherwise if branch is shut down and already using the lastGoodPrice, continue with it
        assert(priceSource == PriceSource.lastGoodPrice);
        return (lastGoodPrice, lastTimestampUpdate, false);
    }

    function _isUsEasternDST(uint256 _ts, uint256 _word) internal pure returns (bool) {
        // First, we check to see if the word has daylight savings disabled
        // (there was some discussion at the time about this being the case):
        if ((_word & (uint256(1) << 84)) != 0) return false;

        (uint256 month, uint256 date) = _monthDayUTC(_ts);

        if (month < 3 || month > 11) return false;
        if (month > 3 && month < 11) return true;

        uint256 weekday = ((_ts / 1 days) + 4) % 7;
        uint256 firstWeekday = (weekday + 7 - ((date - 1) % 7)) % 7;
        uint256 firstSunday = 1 + (7 - firstWeekday) % 7;
        uint256 secs = _ts % 1 days;

        if (month == 3) {
            uint256 secondSunday = firstSunday + 7;
            return date > secondSunday ||
                (date == secondSunday && secs >= 7 hours);
        }

        return date < firstSunday ||
            (date == firstSunday && secs < 6 hours);
    }

    function isStockMarketNonMarketHours(uint256 _ts) public view returns (bool) {
        // This code calculates the stock market's non market hours by taking the
        // current timestamp, normalising it to the date, and the hour. We check
        // a word to see if we're within the weekly trading hours, then we check
        // the mapping to see if the current day is a holiday by consulting its
        // word in a similar way of checking the hours that can be traded. We
        // normalise the timestamp to the local time of the NSYE. We also
        // check if daylight savings time is happening.

        uint256 word = stockMarketHoursWord;

        uint256 offset = _isUsEasternDST(_ts, word) ? 4 hours : 5 hours;

        // Convert the timestamp to NYSE time:
        uint256 localTs = _ts - offset;

        return _isStockMarketNonMarketHours(localTs, word, holidayWords[localTs / 1 days]);
    }

    function _isStockMarketNonMarketHours(
        uint256 localTs,
        uint256 word,
        uint256 holiday
    ) internal pure returns (bool) {
        uint256 day = ((localTs / 1 days) + 4) % 7;
        uint256 halfHour = (localTs % 1 days) / 30 minutes;

        uint256 schedule = (word >> (day * 12)) & 0xFFF;
        uint256 start = schedule & 63;
        uint256 duration = (schedule >> 6) & 63;

        if (duration == 0 || halfHour < start || halfHour >= start + duration) {
            return true;
        }

        uint256 closedStart = holiday & 63;
        uint256 closedDuration = (holiday >> 6) & 63;

        return closedDuration != 0
            && halfHour >= closedStart
            && halfHour < closedStart + closedDuration;
    }

    function getLastStockMarketPausedTimestamp(uint256 _ts) public view returns (uint256) {
        uint256 word = stockMarketHoursWord;
        uint256 cachedDay = type(uint256).max;
        uint256 holiday;
        while (true) {
            uint256 localTs = _ts - (_isUsEasternDST(_ts, word) ? 4 hours : 5 hours);
            uint256 day = localTs / 1 days;
            if (day != cachedDay) {
                holiday = holidayWords[day];
                cachedDay = day;
            }
            if (_isStockMarketNonMarketHours(localTs, word, holiday)) break;
            _ts = (_ts / 30 minutes) * 30 minutes - 1;
        }
        return _ts;
    }

    function _monthDayUTC(uint256 _ts) internal pure returns (uint256 month, uint256 date) {
        uint256 z = _ts / 1 days + 719468;
        uint256 era = z / 146097;
        uint256 doe = z - era * 146097;
        uint256 yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
        uint256 doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
        uint256 mp = (5 * doy + 2) / 153;

        month = mp < 10 ? mp + 3 : mp - 9;
        date = doy - (153 * mp + 2) / 5 + 1;
    }

    // @notice Report whether the stock token is reporting its paused, not whether
    // the stock token is within market hours.
    function isStockTokenPaused() public view returns (bool) {
        return stockToken.paused() || stockToken.oraclePaused();
    }

    function wasPriceUpdatedSinceLastPause(uint256 _lastUpdatedTs) public view returns (bool) {
        uint256 lastTs = getLastStockMarketPausedTimestamp(block.timestamp);
        return _lastUpdatedTs > lastTs;
    }

    // @notice Is the stock market paused? Returns whether it's either trading
    // outside market hours, or if the token reports its paused.
    function isStockPaused() external view returns (bool) {
        return isStockTokenPaused() || !wasPriceUpdatedSinceLastPause(lastTimestampUpdate);
    }

    function updateHoliday(uint256 _holidayKey, uint256 _word) external onlyOwner {
        holidayWords[_holidayKey] = _word;
        emit HolidayWordUpdated(_holidayKey, _word);
    }

    function updateHoursWord(uint256 _word) external onlyOwner {
        require(_word != 0, "No zero holiday word");
        stockMarketHoursWord = _word;
        emit StockMarketWordUpdated(_word);
    }

    function fetchPrice() public returns (OracleAnswer memory oracleAnswer) {
         (oracleAnswer.lastGoodPrice, oracleAnswer.timestamp, oracleAnswer.oracleDown) =
             fetchPriceNoPauseCheck();
         if (isStockTokenPaused()) {
             oracleAnswer.stockPaused = true;
             return oracleAnswer;
         }
        // We need to check here separately if we're just emerging from a pause, and if that's the case,
        // we indicate externally that we're paused:
        if (!wasPriceUpdatedSinceLastPause(oracleAnswer.timestamp)) {
            oracleAnswer.stockPaused = true;
            return oracleAnswer;
        }
        // We don't update when we're paused, so we're going to set it here:
        lastGoodPrice = oracleAnswer.lastGoodPrice;
        lastTimestampUpdate = oracleAnswer.timestamp;
    }

    function shutdown() external onlyOwner {
        // Shut down the price feed by governance order if something has gone
        // wrong that we couldn't foresee.
        bool oracleDown;
        (lastGoodPrice, lastTimestampUpdate, oracleDown) = _fetchPricePrimary();
        // If the oracle is functioning, then we swap to the correct price, since
        // _fetchPricePrimary will call the shutdown function inside it.
        if (!oracleDown) {
            super._shutDownAndSwitchToLastGoodPrice(address(ethUsdOracle.aggregator));
        }
    }

    function fetchRedemptionPriceNoPauseCheck() public returns (uint256 lastGoodPrice, uint256 timestamp, bool oracleDown) {
        return fetchPriceNoPauseCheck();
    }

    function fetchRedemptionPrice() public returns (OracleAnswer memory) {
        return fetchPrice();
    }

    //  _fetchPricePrimary returns:
    // - The price
    // - The timestamp of the response
    // - A bool indicating whether a new oracle failure was detected in the call
    function _fetchPricePrimary() internal returns (uint256 spyUsdPrice, uint256 timestamp, bool oracleDown) {
        assert(priceSource == PriceSource.primary);

        (spyUsdPrice, timestamp, oracleDown) = _getOracleAnswer(ethUsdOracle);

        if (oracleDown) return (super._shutDownAndSwitchToLastGoodPrice(address(ethUsdOracle.aggregator)), 0, true);

        // In Bold, here the lastGoodPrice and the spyUsdPrice is set. The caller here should set this themselves.

        return (spyUsdPrice, timestamp, false);
    }
}
