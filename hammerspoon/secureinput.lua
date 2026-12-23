-- Secure input indicator
--
-- While a password field has the focus, macOS withholds the keyboard from every
-- event tap. Hyperkey is one, so caps lock stops being hyper and the hotkeys of
-- keymappings.lua go quiet with nothing to explain it. That is meant to end with
-- the field, but an application can fail to let go: Vivaldi was caught still
-- holding it eight minutes later, from the background, on a page with no
-- password field at all. Nothing outside the holder can release it, so this only
-- says that it is happening, and which application to go and click in.
local POLL = 2       -- seconds between two checks
local SHOW_AFTER = 5 -- typing a password is not worth an icon

-- Global on purpose, like caffeineDim: a timer reachable only from a chunk-local
-- is garbage-collected and silently stops.
secureInput = {menu = hs.menubar.new(false), timer = nil, since = nil}

-- macOS publishes the holder's pid in the I/O registry and nowhere Hammerspoon
-- reaches. Limited to the root entry the call takes under 30 ms, where walking
-- the whole registry is far slower -- and it only runs once the icon is due.
local function holder()
    local out = hs.execute('/usr/sbin/ioreg -n Root -d 1 -w 0 -k IOConsoleUsers') or ''
    local pid = tonumber(out:match('"kCGSSessionSecureInputPID"=(%d+)'))
    local app = pid and hs.application.applicationForPID(pid)
    return app and app:name() or pid and ('pid ' .. pid) or 'unknown'
end

local function check()
    local menu = secureInput.menu
    if not menu then return end

    if not hs.eventtap.isSecureInputEnabled() then
        secureInput.since = nil
        if menu:isInMenuBar() then menu:removeFromMenuBar() end
        return
    end

    local now = hs.timer.secondsSinceEpoch()
    secureInput.since = secureInput.since or now
    if now - secureInput.since < SHOW_AFTER then return end

    -- Asked again on every check: the holder can change without a gap
    local name = holder()
    if not menu:isInMenuBar() then menu:returnToMenuBar() end
    menu:setTitle('🔒 ' .. name)
    menu:setTooltip('Secure input held by ' .. name .. ' since '
        .. os.date('%H:%M:%S', math.floor(secureInput.since))
        .. ': the hyper key is off. Click in another field there, the address bar in a browser.')
end

secureInput.timer = hs.timer.doEvery(POLL, check)
