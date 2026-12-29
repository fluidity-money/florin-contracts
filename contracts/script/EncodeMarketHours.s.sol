// SPDX-License-Identifier: BUSL-1.1
pragma solidity 0.8.24;

import {HolidayWord} from "src/PriceFeeds/SPYPriceFeed.sol";

struct MarketHoliday {
    uint256 day; // NYSE-local days since the Unix epoch.
    uint8 hour;
    uint8 length;
}

struct MarketHours {
    uint8 mondayTradingHour;
    uint8 mondayTradingLength;
    uint8 tuesdayTradingHour;
    uint8 tuesdayTradingLength;
    uint8 wednesdayTradingHour;
    uint8 wednesdayTradingLength;
    uint8 thursdayTradingHour;
    uint8 thursdayTradingLength;
    uint8 fridayTradingHour;
    uint8 fridayTradingLength;
    uint8 saturdayTradingHour;
    uint8 saturdayTradingLength;
    uint8 sundayTradingHour;
    uint8 sundayTradingLength;
    bool disableDST;
    MarketHoliday[] marketHolidays;
}

function packMarketHours(MarketHours memory hours_) pure returns (uint256 weeklyWord, HolidayWord[] memory holidays) {
    uint8[7] memory starts = [
        hours_.sundayTradingHour,
        hours_.mondayTradingHour,
        hours_.tuesdayTradingHour,
        hours_.wednesdayTradingHour,
        hours_.thursdayTradingHour,
        hours_.fridayTradingHour,
        hours_.saturdayTradingHour
    ];

    uint8[7] memory lengths = [
        hours_.sundayTradingLength,
        hours_.mondayTradingLength,
        hours_.tuesdayTradingLength,
        hours_.wednesdayTradingLength,
        hours_.thursdayTradingLength,
        hours_.fridayTradingLength,
        hours_.saturdayTradingLength
    ];

    for (uint256 i; i < 7; ++i) {
        require(starts[i] < 48);
        require(uint256(starts[i]) + lengths[i] <= 48);

        weeklyWord |= (uint256(starts[i]) | (uint256(lengths[i]) << 6)) << (i * 12);
    }

    if (hours_.disableDST) {
        weeklyWord |= uint256(1) << 84;
    }

    uint256 count = hours_.marketHolidays.length;
    holidays = new HolidayWord[](count);

    for (uint256 i; i < count; ++i) {
        MarketHoliday memory h = hours_.marketHolidays[i];

        require(h.hour < 24);
        require(h.length > 0);
        require(uint256(h.hour) + h.length <= 24);

        uint256 start = uint256(h.hour) * 2;
        uint256 duration = uint256(h.length) * 2;

        holidays[i] = HolidayWord({
            key: h.day,
            value: start | (duration << 6)
        });
    }
}

// Holiday dates and early closes: https://www.nyse.com/markets/hours-calendars
// 2026/2027 tables: https://www.nasdaq.com/market-activity/stock-market-holiday-schedule
// Retains the stock-token weekly schedule, rather than NYSE core-session hours.
function packUSMarketHours2026() pure returns (uint256 weeklyWord, HolidayWord[] memory holidays) {
    MarketHours memory hours_;

    hours_.disableDST = false;

    hours_.mondayTradingLength = 48;
    hours_.tuesdayTradingLength = 48;
    hours_.wednesdayTradingLength = 48;
    hours_.thursdayTradingLength = 48;
    hours_.fridayTradingLength = 40; // Midnight to 20:00 ET
    hours_.sundayTradingHour = 40;  // Opens at 20:00 ET
    hours_.sundayTradingLength = 8; // Through midnight

    hours_.marketHolidays = new MarketHoliday[](12);

    hours_.marketHolidays[0] = MarketHoliday(20454, 0, 24); // 2026-01-01: New Year's Day
    hours_.marketHolidays[1] = MarketHoliday(20472, 0, 24); // 2026-01-19: Martin Luther King Jr. Day
    hours_.marketHolidays[2] = MarketHoliday(20500, 0, 24); // 2026-02-16: Washington's Birthday
    hours_.marketHolidays[3] = MarketHoliday(20546, 0, 24); // 2026-04-03: Good Friday
    hours_.marketHolidays[4] = MarketHoliday(20598, 0, 24); // 2026-05-25: Memorial Day
    hours_.marketHolidays[5] = MarketHoliday(20623, 0, 24); // 2026-06-19: Juneteenth
    hours_.marketHolidays[6] = MarketHoliday(20637, 0, 24); // 2026-07-03: Independence Day observed
    hours_.marketHolidays[7] = MarketHoliday(20703, 0, 24); // 2026-09-07: Labor Day
    hours_.marketHolidays[8] = MarketHoliday(20783, 0, 24); // 2026-11-26: Thanksgiving
    hours_.marketHolidays[9] = MarketHoliday(20812, 0, 24); // 2026-12-25: Christmas Day

    // Early closes: closed from 13:00 New York time until midnight.
    hours_.marketHolidays[10] = MarketHoliday(20784, 13, 11); // 2026-11-27
    hours_.marketHolidays[11] = MarketHoliday(20811, 13, 11); // 2026-12-24

    return packMarketHours(hours_);
}

// Preload both years without changing the shared weekly schedule or DST policy.
function packUSMarketHours2026And2027() pure returns (uint256 weeklyWord, HolidayWord[] memory holidays) {
    (uint256 word2026, HolidayWord[] memory holidays2026) = packUSMarketHours2026();
    (uint256 word2027, HolidayWord[] memory holidays2027) = packUSMarketHours2027();
    require(word2026 == word2027, "Market hours differ between years");

    weeklyWord = word2026;
    holidays = new HolidayWord[](holidays2026.length + holidays2027.length);
    for (uint256 i; i < holidays2026.length; ++i) holidays[i] = holidays2026[i];
    for (uint256 i; i < holidays2027.length; ++i) holidays[holidays2026.length + i] = holidays2027[i];
}

function packUSMarketHours2027() pure returns (uint256 weeklyWord, HolidayWord[] memory holidays) {
    MarketHours memory hours_;

    hours_.disableDST = false;

    hours_.mondayTradingLength = 48;
    hours_.tuesdayTradingLength = 48;
    hours_.wednesdayTradingLength = 48;
    hours_.thursdayTradingLength = 48;
    hours_.fridayTradingLength = 40; // Midnight to 20:00 ET
    hours_.sundayTradingHour = 40;  // Opens at 20:00 ET
    hours_.sundayTradingLength = 8; // Through midnight

    hours_.marketHolidays = new MarketHoliday[](11);

    hours_.marketHolidays[0] = MarketHoliday(20819, 0, 24); // 2027-01-01
    hours_.marketHolidays[1] = MarketHoliday(20836, 0, 24); // 2027-01-18
    hours_.marketHolidays[2] = MarketHoliday(20864, 0, 24); // 2027-02-15
    hours_.marketHolidays[3] = MarketHoliday(20903, 0, 24); // 2027-03-26
    hours_.marketHolidays[4] = MarketHoliday(20969, 0, 24); // 2027-05-31
    hours_.marketHolidays[5] = MarketHoliday(20987, 0, 24); // 2027-06-18
    hours_.marketHolidays[6] = MarketHoliday(21004, 0, 24); // 2027-07-05
    hours_.marketHolidays[7] = MarketHoliday(21067, 0, 24); // 2027-09-06
    hours_.marketHolidays[8] = MarketHoliday(21147, 0, 24); // 2027-11-25
    hours_.marketHolidays[9] = MarketHoliday(21176, 0, 24); // 2027-12-24

    // November 26: closed from 13:00 New York time until midnight.
    hours_.marketHolidays[10] = MarketHoliday(21148, 13, 11); // 2027-11-26

    return packMarketHours(hours_);
}
