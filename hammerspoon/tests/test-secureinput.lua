-- Tests for secureinput.lua, run outside Hammerspoon:
--
--     lua hammerspoon/tests/test-secureinput.lua
--
-- Time is a variable here, and the module's timer only runs when the test fires
-- it, one POLL at a time.

local failed = 0

local function check(label, got, want)
    if got == want then
        print(string.format('ok    %-54s %s', label, tostring(got)))
    else
        print(string.format('FAIL  %-54s got %s, want %s',
                            label, tostring(got), tostring(want)))
        failed = failed + 1
    end
end

local now, enabled, pid, lookups, menu, timer
local names = {[100] = 'Vivaldi', [200] = 'Ghostty'}

hs = {
    menubar = {
        new = function(shown)
            menu = {shown = shown}
            function menu:isInMenuBar() return self.shown end
            function menu:returnToMenuBar() self.shown = true; return self end
            function menu:removeFromMenuBar() self.shown = false; return self end
            function menu:setTitle(v) self.title = v; return self end
            function menu:setTooltip(v) self.tooltip = v; return self end
            return menu
        end,
    },
    timer = {
        secondsSinceEpoch = function() return now end,
        doEvery = function(delay, fn)
            timer = {delay = delay, fn = fn}
            return timer
        end,
    },
    eventtap = {isSecureInputEnabled = function() return enabled end},
    execute = function()
        lookups = lookups + 1
        if not pid then return '"IOConsoleUsers" = ({"kCGSSessionUserIDKey"=501})' end
        return '"IOConsoleUsers" = ({"kCGSSessionUserIDKey"=501,'
            .. '"kCGSSessionSecureInputPID"=' .. pid .. '})'
    end,
    application = {
        applicationForPID = function(id)
            return names[id] and {name = function() return names[id] end}
        end,
    },
}

local here = debug.getinfo(1, 'S').source:match('^@(.*[/\\])') or './'

local function load()
    now, enabled, pid, lookups = 1000.5, false, nil, 0
    secureInput = nil
    dofile(here .. '../secureinput.lua')
end

local function run(seconds)
    for _ = 1, math.ceil(seconds / timer.delay) do
        now = now + timer.delay
        timer.fn()
    end
end

load()
check('hidden on load', menu.shown, false)
check('the timer is reachable from a global', secureInput.timer, timer)
run(60)
check('hidden while nothing holds secure input', menu.shown, false)

enabled, pid = true, 100
run(timer.delay)
check('a password being typed shows nothing', menu.shown, false)
check('and looks nothing up', lookups, 0)
enabled = false
run(timer.delay)
enabled = true
run(timer.delay)
check('two short holds do not add up', menu.shown, false)

run(60)
check('a lasting hold shows the icon', menu.shown, true)
check('naming the holder', menu.title, '🔒 Vivaldi')
check('in the tooltip too', menu.tooltip:find('held by Vivaldi', 1, true) ~= nil, true)

pid = 200
run(timer.delay)
check('a new holder is named', menu.title, '🔒 Ghostty')
pid = 300
run(timer.delay)
check('a process that is no application goes by pid', menu.title, '🔒 pid 300')
pid = nil
run(timer.delay)
check('no pid at all is survived', menu.title, '🔒 unknown')

enabled = false
run(timer.delay)
check('released, the icon goes away', menu.shown, false)

print(failed == 0 and '\nALL PASS' or string.format('\n%d FAILED', failed))
os.exit(failed == 0 and 0 or 1)
