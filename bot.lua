-- BloxyUpgrades auto-deposit bot (Velocity / executor). UNTESTED.
local API = "https://bloxy-api.liamdryden43.workers.dev/bot/deposit"
local KEY = "PUT-YOUR-BOT_KEY-HERE"
pcall(function()
    local k = (getgenv and getgenv().BOTKEY) or _G.BOTKEY or shared.BOTKEY
    if type(k) == "string" and #k > 10 then KEY = k end
end)

local SETTLE = 4      -- seconds their offer must stay unchanged before we ready up
local TIMEOUT = 240   -- only cancel if the trade is still open after this many seconds
local POLL = 0.5

local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local VIM = game:GetService("VirtualInputManager")
local lp = game:GetService("Players").LocalPlayer
local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request

-- on-screen log (print does not show in Velocity)
local gui = Instance.new("ScreenGui"); gui.ResetOnSpawn = false; gui.DisplayOrder = 999999
local lbl = Instance.new("TextLabel")
lbl.Size = UDim2.new(0, 520, 0, 150); lbl.Position = UDim2.new(0, 10, 1, -160)
lbl.BackgroundColor3 = Color3.new(0, 0, 0); lbl.BackgroundTransparency = 0.3
lbl.TextColor3 = Color3.new(1, 1, 1); lbl.TextSize = 13; lbl.TextWrapped = true
lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.TextYAlignment = Enum.TextYAlignment.Bottom
lbl.Parent = gui
pcall(function() gui.Parent = game:GetService("CoreGui") end)
if not gui.Parent then gui.Parent = lp.PlayerGui end
local lines = {}
local function log(s)
    lines[#lines + 1] = os.date("%H:%M:%S ") .. tostring(s)
    while #lines > 8 do table.remove(lines, 1) end
    lbl.Text = table.concat(lines, "\n")
end

lbl.Text = "Starting..."
local __ok, __err = xpcall(function()
-- report to the site
local function report(id, userId, username, gems, pets)
    if KEY == "PUT-YOUR-BOT_KEY-HERE" then
        log("RECEIVED from " .. tostring(username) .. ": " .. tostring(gems) .. " gems, " .. Http:JSONEncode(pets) .. " - credit them in the admin panel")
        return true
    end
    local body = Http:JSONEncode({ trade = id, userId = userId, username = username, gems = gems, pets = pets })
    for a = 1, 5 do
        local ok, res = pcall(httpRequest, { Url = API, Method = "POST",
            Headers = { ["Content-Type"] = "application/json", ["x-bot-key"] = KEY }, Body = body })
        if ok and res then
            if res.StatusCode == 200 then log("Credited " .. username) return true end
            if res.StatusCode == 404 then log("NO SITE ACCOUNT for " .. username .. " - hold their items") return false end
            log("Site said " .. tostring(res.StatusCode))
        end
        task.wait(2 * a)
    end
    log("Could not reach the site")
    return false
end

-- gui helpers
local function visible(o)
    while o and o ~= game do
        if o:IsA("GuiObject") and not o.Visible then return false end
        if o:IsA("ScreenGui") and not o.Enabled then return false end
        o = o.Parent
    end
    return true
end
local function norm(t) return ((tostring(t or ""):lower():gsub("[^%a]", ""))) end
local function findBtn(words)
    for _, d in ipairs(lp.PlayerGui:GetDescendants()) do
        if (d:IsA("TextButton") or d:IsA("TextLabel")) and visible(d) then
            local t = norm(d.Text)
            for _, w in ipairs(words) do
                if t == w then
                    local o = d
                    for _ = 1, 6 do
                        if o:IsA("GuiButton") then return o end
                        if not (o.Parent and o.Parent:IsA("GuiObject")) then break end
                        o = o.Parent
                    end
                    return d
                end
            end
        end
    end
end
local GS = game:GetService("GuiService")
local function center(b)
    local p, s = b.AbsolutePosition, b.AbsoluteSize
    local x, y = p.X + s.X / 2, p.Y + s.Y / 2
    local sg = b:FindFirstAncestorOfClass("ScreenGui")
    if not (sg and sg.IgnoreGuiInset) then y = y + GS:GetGuiInset().Y end
    return x, y
end
local function click(b)
    if not b then return false end
    if b:IsA("GuiButton") then
        pcall(function()
            if getconnections then
                for _, ev in ipairs({ b.MouseButton1Click, b.Activated, b.MouseButton1Down, b.MouseButton1Up }) do
                    for _, c in ipairs(getconnections(ev)) do pcall(function() c:Fire() end) end
                end
            end
        end)
    end
    pcall(function()
        if firesignal then
            pcall(firesignal, b.Activated)
            pcall(firesignal, b.MouseButton1Click)
        end
    end)
    local x, y = center(b)
    pcall(function()
        VIM:SendMouseMoveEvent(x, y, game); task.wait(0.05)
        VIM:SendMouseButtonEvent(x, y, 0, true, game, 1); task.wait(0.08)
        VIM:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
    return true
end

local Players = game:GetService("Players")
local function acceptViaRemote()
    for _, d in ipairs(lp.PlayerGui:GetDescendants()) do
        if d:IsA("TextLabel") and visible(d) and norm(d.Text) == "accept" then
            local bh = d:FindFirstAncestor("ButtonHolder")
            local name = bh and bh.Parent and bh.Parent.Name
            local plr = name and Players:FindFirstChild(name)
            if plr then
                local ok, res = pcall(function()
                    return RS.Network["Server: Trading: Request"]:InvokeServer(plr)
                end)
                log("Accept " .. name .. ": " .. tostring(ok) .. " " .. tostring(res))
                return true
            end
        end
    end
    return false
end

local function acceptPopup()
    for _, d in ipairs(lp.PlayerGui:GetDescendants()) do
        if d:IsA("TextLabel") and visible(d) then
            local name = (d.Text or ""):match("[Tt]rade from @([%w_]+)")
            if name then
                local plr = Players:FindFirstChild(name)
                if plr then
                    local ok, res = pcall(function()
                        return RS.Network["Server: Trading: Request"]:InvokeServer(plr)
                    end)
                    log("Popup accept " .. name .. ": " .. tostring(ok) .. " " .. tostring(res))
                    local yes = findBtn({ "yes" })
                    if yes then click(yes) end
                    return true
                end
            end
        end
    end
    return false
end

local T = require(RS.Library.Client.TradingCmds)
local NET = RS:WaitForChild("Network")

local function state()
    local ok, st = pcall(T.GetState)
    if ok and type(st) == "table" and not st._destroyed then return st end
end
local function myIndex(st)
    for i, p in pairs(st._players or {}) do if p == lp then return i end end
end
local function otherPlayer(st)
    for i, p in pairs(st._players or {}) do if p ~= lp then return i, p end end
end
local function readOffer(st)
    local oi, op = otherPlayer(st)
    if not oi then return nil end
    local grp = st._items and st._items[oi]
    if type(grp) ~= "table" then return nil end
    local gems, tot = 0, {}
    for cat, bucket in pairs(grp) do
        if type(bucket) == "table" then
            for _, e in pairs(bucket) do
                if type(e) == "table" then
                    local d = e
                    if type(e._data) == "table" and e._data.id then d = e._data end
                    local id = d.id or e.id
                    local am = e._am or d._am or 1
                    if cat == "Currency" then
                        if id == "Diamonds" then gems = gems + am end
                    elseif type(id) == "string" then
                        local nm = id
                        if d.pt == 1 then nm = "Golden " .. nm elseif d.pt == 2 then nm = "Rainbow " .. nm end
                        if d.sh then nm = "Shiny " .. nm end
                        tot[nm] = (tot[nm] or 0) + am
                    end
                end
            end
        end
    end
    local pets = {}
    for nm, q in pairs(tot) do pets[#pets + 1] = { n = nm, q = q } end
    return { gems = gems, pets = pets, uid = op.UserId, name = op.Name }
end
local function sig(o)
    local t = {}
    for _, p in ipairs(o.pets) do t[#t + 1] = p.n .. "x" .. p.q end
    table.sort(t)
    return o.gems .. "|" .. table.concat(t, ",")
end

-- try several ways to press Ready / Confirm until the game state changes
local function press(kind, st, want)
    local fn = (kind == "ready") and T.SetReady or T.SetConfirmed
    local remote = (kind == "ready") and "Server: Trading: Set Ready" or "Server: Trading: Set Confirmed"
    local field = (kind == "ready") and "_ready" or "_confirmed"
    local variants = {
        function() return fn(true) end,
        function() return fn() end,
        function() return NET[remote]:InvokeServer(st._id, true, st._counter) end,
        function() return NET[remote]:InvokeServer(st._id, true) end,
        function() return NET[remote]:InvokeServer(true) end,
    }
    for i, v in ipairs(variants) do
        local ok, res = pcall(v)
        task.wait(0.6)
        local cur = state()
        local mi = cur and myIndex(cur)
        local done = cur and mi and cur[field] and cur[field][mi]
        log(kind .. " try " .. i .. ": " .. tostring(ok) .. " " .. tostring(res) .. " -> " .. tostring(done))
        if done then return true end
    end
    return false
end

local function cancelledText()
    for _, d in ipairs(lp.PlayerGui:GetDescendants()) do
        if d:IsA("TextLabel") and visible(d) then
            local t = (d.Text or ""):lower()
            if t:find("cancelled the trade") or t:find("canceled the trade") or t:find("declined the trade") or t:find("rejected the trade") then return true end
        end
    end
    return false
end

-- press the Ok! button on trade pop-ups (cancelled / finished)
local function dismiss()
    local pressed = false
    for _ = 1, 3 do
        local target
        for _, d in ipairs(lp.PlayerGui:GetDescendants()) do
            if d:IsA("TextLabel") and visible(d) and norm(d.Text) == "ok" then
                local root = d
                for _ = 1, 5 do
                    if root.Parent and root.Parent:IsA("GuiObject") then root = root.Parent end
                end
                local about = false
                for _, x in ipairs(root:GetDescendants()) do
                    if x:IsA("TextLabel") and visible(x) and (x.Text or ""):lower():find("trade") then about = true break end
                end
                if about then target = d break end
            end
        end
        if not target then break end
        local b = target
        for _ = 1, 4 do
            if b:IsA("GuiButton") then break end
            if b.Parent then b = b.Parent end
        end
        click(b)
        pressed = true
        task.wait(0.6)
    end
    if pressed then log("Pressed Ok on trade message") end
    return pressed
end

local sigRejected = false
pcall(function() T.TradeRejected:Connect(function() sigRejected = true end) end)

local n = 0
local function runTrade(first)
    sigRejected = false
    local started, last, since = os.clock(), nil, os.clock()
    local snapshot, readyDone, warned, bothConfirmed
    local confirmTried = false
    while true do
        local st = state()
        if not st then break end
        if os.clock() - started > TIMEOUT then
            log("Timed out - cancelling")
            pcall(function() T.Reject() end)
            pcall(function() NET["Server: Trading: Reject"]:InvokeServer() end)
            return
        end
        local o = readOffer(st)
        if not o then
            if not warned then warned = true; log("Cannot read their offer yet") end
        else
            local s = sig(o)
            if s ~= last then
                last, since, snapshot = s, os.clock(), o
                readyDone, confirmTried = false, false
                log("Their offer: " .. o.gems .. " gems, " .. #o.pets .. " pet types")
            end
            local mi = myIndex(st)
            local nonEmpty = (o.gems > 0 or #o.pets > 0)
            if nonEmpty and os.clock() - since >= SETTLE then
                if not readyDone and not (st._ready and mi and st._ready[mi]) then
                    readyDone = press("ready", st)
                elseif st._ready and st._ready[1] and st._ready[2] and not confirmTried then
                    local o2 = readOffer(st)
                    if o2 and sig(o2) == last then
                        confirmTried = true
                        press("confirm", st)
                    end
                end
            end
            if st._confirmed and st._confirmed[1] and st._confirmed[2] then bothConfirmed = true end
        end
        task.wait(POLL)
    end
    task.wait(1)
    local cancelled = false
    local t0 = os.clock()
    while os.clock() - t0 < 3 do
        if cancelledText() then cancelled = true break end
        task.wait(0.3)
    end
    if sigRejected then cancelled = true end
    if bothConfirmed and snapshot and not cancelled then
        n = n + 1
        log("Trade done")
        report(tostring(snapshot.uid) .. "-" .. os.time() .. "-" .. n, snapshot.uid, snapshot.name, snapshot.gems, snapshot.pets)
    elseif cancelled then
        log("Trade was cancelled - nothing credited")
    else
        log("Trade closed without completing - nothing credited")
    end
    task.wait(0.5)
    dismiss()
end

log("Bot v7 running. Key: " .. ((KEY ~= "PUT-YOUR-BOT_KEY-HERE") and "OK" or "MISSING - will not credit"))
while true do
    if state() then
        runTrade()
    else
        dismiss()
        if acceptPopup() or acceptViaRemote() then task.wait(3) end
    end
    task.wait(1)
end

end, function(e) return tostring(e) .. "\n" .. tostring(debug.traceback()) end)
if not __ok then lbl.Text = "ERROR: " .. tostring(__err) end
