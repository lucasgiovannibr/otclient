-- Server times as the official client shows them: Central European time, with the daily server save at 10:00 in
-- Europe/Berlin (client.exe 15.40: the QTime(10, 0) and the QTimeZone used by the house dates and by lastServerSave).

ServerTime = {}

local SAVE_HOUR = 10
local DAY = 86400

-- days between 1970-01-01 and the date, in the Gregorian calendar
local function daysFromEpoch(year, month, day)
    if month <= 2 then
        year, month = year - 1, month + 12
    end
    return 365 * year + math.floor(year / 4) - math.floor(year / 100) + math.floor(year / 400) +
        math.floor((153 * (month - 3) + 2) / 5) + day - 719469
end

-- the change happens at 01:00 UTC of the last Sunday of the month (March and October have 31 days)
local function lastSunday(year, month)
    local days = daysFromEpoch(year, month, 31)
    return (days - (days + 4) % 7) * DAY + 3600
end

function ServerTime.isSummer(timestamp)
    local year = os.date('!*t', timestamp).year
    return timestamp >= lastSunday(year, 3) and timestamp < lastSunday(year, 10)
end

local function format(pattern, timestamp)
    local summer = ServerTime.isSummer(timestamp)
    return os.date(pattern, timestamp + (summer and 7200 or 3600)) .. (summer and ' CEST' or ' CET')
end

-- "2026-12-13, 10:00 CET"
function ServerTime.format(timestamp)
    return format('!%Y-%m-%d, %H:%M', timestamp)
end

-- "Dec 13, 10:00 CET"
function ServerTime.formatShort(timestamp)
    return format('!%b %d, %H:%M', timestamp)
end

-- moment of the server save of a day
function ServerTime.saveOf(year, month, day)
    local utc = daysFromEpoch(year, month, day) * DAY + SAVE_HOUR * 3600
    return utc - (ServerTime.isSummer(utc - 3600) and 7200 or 3600)
end

-- the last server save before now
function ServerTime.lastSave(now)
    now = now or os.time()
    local function saveAgo(days)
        local date = os.date('!*t', now + 3600 - days * DAY)
        return ServerTime.saveOf(date.year, date.month, date.day)
    end
    local today = saveAgo(0)
    return today <= now and today or saveAgo(1)
end
