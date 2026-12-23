-- Bot 2 (same as bot.lua, for the second account)
-- BloxyUpgrades bot v8: auto-deposit + auto-withdraw (Velocity / executor). UNTESTED.
local API = "https://bloxy-api.liamdryden43.workers.dev/bot/deposit"
local API_WD = "https://bloxy-api.liamdryden43.workers.dev/bot/wd"
local KEY = "PUT-YOUR-BOT_KEY-HERE"
pcall(function()
    local k = (getgenv and getgenv().BOTKEY) or _G.BOTKEY or shared.BOTKEY
    if type(k) == "string" and #k > 10 then KEY = k end
end)

local SETTLE = 4      -- seconds their offer must stay unchanged before we ready up
local TIMEOUT = 240   -- only cancel if the trade is still open after this many seconds
local POLL = 0.25
local MAX_VALUE = 0   -- no limit. Put 10000000000 here to make withdrawals worth more than 10b (gems + pets) wait for the owner
local API_VALS = "https://bloxy-api.liamdryden43.workers.dev/functions/v1/roblox-login"

local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local VIM = game:GetService("VirtualInputManager")
local lp = game:GetService("Players").LocalPlayer
local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request

-- on-screen log (print does not show in Velocity)
local gui = Instance.new("ScreenGui"); gui.ResetOnSpawn = false; gui.DisplayOrder = 999999
local lbl = Instance.new("TextLabel")
lbl.Size = UDim2.new(0, 620, 0, 300); lbl.Position = UDim2.new(0, 10, 1, -310)
lbl.BackgroundColor3 = Color3.new(0, 0, 0); lbl.BackgroundTransparency = 0.3
lbl.TextColor3 = Color3.new(1, 1, 1); lbl.TextSize = 13; lbl.TextWrapped = true
lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.TextYAlignment = Enum.TextYAlignment.Bottom
lbl.Parent = gui
pcall(function() gui.Parent = game:GetService("CoreGui") end)
if not gui.Parent then gui.Parent = lp.PlayerGui end
local lines = {}
local function log(s)
    lines[#lines + 1] = os.date("%H:%M:%S ") .. tostring(s)
    while #lines > 18 do table.remove(lines, 1) end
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

-- stay in this server: anti-AFK, and block client-side teleports / kicks
pcall(function()
    local VU = game:GetService("VirtualUser")
    lp.Idled:Connect(function()
        pcall(function() VU:CaptureController(); VU:ClickButton2(Vector2.new(0, 0)) end)
    end)
end)
task.spawn(function()
    while true do
        task.wait(55)
        pcall(function()
            VIM:SendKeyEvent(true, Enum.KeyCode.LeftShift, false, game)
            task.wait(0.05)
            VIM:SendKeyEvent(false, Enum.KeyCode.LeftShift, false, game)
        end)
    end
end)
-- read the bot inventory BEFORE the teleport/kick protection below starts (it can block this read)
local earlyInv, invTried
task.spawn(function()
    pcall(function()
        local S0 = require(RS.Library.Client.Save)
        local t0 = os.clock()
        while not earlyInv and os.clock() - t0 < 25 do
            local ok2, r = pcall(S0.Get)
            if ok2 and type(r) == "table" and type(r.Inventory) == "table" then earlyInv = r.Inventory end
            if not earlyInv then task.wait(0.5) end
        end
    end)
    invTried = true
end)
do
    local tw = os.clock()
    while not invTried and os.clock() - tw < 8 do task.wait(0.2) end
end
log("Bot starting. Inventory loaded: " .. tostring(earlyInv ~= nil))
pcall(function()
    if hookmetamethod and getnamecallmethod then
        local TS = game:GetService("TeleportService")
        local old
        old = hookmetamethod(game, "__namecall", (newcclosure or function(f) return f end)(function(self, ...)
            local m = getnamecallmethod()
            if self == TS and (m == "Teleport" or m == "TeleportToPlaceInstance" or m == "TeleportAsync" or m == "TeleportPartyAsync") then
                return
            end
            if self == lp and m == "Kick" then return end
            return old(self, ...)
        end))
    end
end)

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
local function sideOf(st, oi, op)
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
    return { gems = gems, pets = pets, uid = op and op.UserId, name = op and op.Name }
end
local function readOffer(st)
    local oi, op = otherPlayer(st)
    if not oi then return nil end
    return sideOf(st, oi, op)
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
        task.wait(0.25)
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

local function completedText()
    for _, d in ipairs(lp.PlayerGui:GetDescendants()) do
        if d:IsA("TextLabel") and visible(d) then
            local t = (d.Text or ""):lower()
            if t:find("trade") and (t:find("complet") or t:find("success")) and not t:find("cancel") and #t < 80 then return true end
        end
    end
    return false
end

-- press the Ok! button on trade pop-ups (cancelled / finished)
local function dismiss()
    local pressed = false
    for _ = 1, 3 do
        local fr = false
        for _, d in ipairs(lp.PlayerGui:GetDescendants()) do
            if d:IsA("TextLabel") and visible(d) and (d.Text or ""):lower():find("friend this player") then fr = true break end
        end
        if not fr then break end
        local no = findBtn({ "no" })
        if not no then break end
        click(no)
        pressed = true
        log("Pressed No on friend request")
        task.wait(0.6)
    end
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

-- ===== withdrawals =====
local paid, cool, said = {}, {}, {}
local valCache, valAt = nil, 0
local function getVals()
    if valCache and os.clock() - valAt < 600 then return valCache end
    for a = 1, 3 do
        local ok, res = pcall(httpRequest, { Url = API_VALS, Method = "POST",
            Headers = { ["Content-Type"] = "application/json" }, Body = Http:JSONEncode({ action = "pets" }) })
        if ok and res and res.StatusCode == 200 then
            local ok2, d = pcall(function() return Http:JSONDecode(res.Body) end)
            if ok2 and type(d) == "table" and type(d.v) == "table" then valCache, valAt = d.v, os.clock() return valCache end
        end
        task.wait(1)
    end
    return valCache
end
-- total worth of a withdrawal in gems; an unknown pet counts as over the limit
local function wdValue(r)
    local total = tonumber(r.gems) or 0
    local vals = getVals()
    for _, it in ipairs(r.items or {}) do
        local v = vals and tonumber(vals[it.n])
        if not v then return math.huge end
        total = total + v * (tonumber(it.q) or 1)
    end
    return total
end
local function overLimit(r) return MAX_VALUE > 0 and wdValue(r) > MAX_VALUE end
local function wdCall(body)
    if KEY == "PUT-YOUR-BOT_KEY-HERE" then return nil end
    for a = 1, 3 do
        local ok, res = pcall(httpRequest, { Url = API_WD, Method = "POST",
            Headers = { ["Content-Type"] = "application/json", ["x-bot-key"] = KEY }, Body = Http:JSONEncode(body) })
        if ok and res and res.StatusCode == 200 then
            local ok2, data = pcall(function() return Http:JSONDecode(res.Body) end)
            if ok2 then return data end
        end
        task.wait(2)
    end
end
local function markDone(id)
    for a = 1, 8 do
        local d = wdCall({ act = "done", id = id })
        if d and d.ok then log("Withdrawal marked done on the site") return true end
        task.wait(3)
    end
    log("WARNING: items were sent but the site could not be updated - press Mark sent on the site")
    return false
end
local function rejectTrade()
    pcall(function() T.Reject() end)
    pcall(function() NET["Server: Trading: Reject"]:InvokeServer() end)
end

local function isPetBucket(t)
    if type(t) ~= "table" then return false end
    local k, v = next(t)
    return type(k) == "string" and #k >= 16 and type(v) == "table" and type(rawget(v, "id")) == "string"
end
local function findInv(root, depth, seen)
    if type(root) ~= "table" or depth > 3 or seen[root] then return nil end
    seen[root] = true
    if isPetBucket(rawget(root, "Pet")) then return root end
    for _, v in next, root do
        if type(v) == "table" then
            local r = findInv(v, depth + 1, seen)
            if r then return r end
        end
    end
end
local invCache
local function getInv()
    if invCache and isPetBucket(rawget(invCache, "Pet")) then return invCache end
    invCache = nil
    if earlyInv and isPetBucket(earlyInv.Pet) then invCache = earlyInv log("Inventory read OK") return invCache end
    if getgc then
        pcall(function()
            for _, t in ipairs(getgc(true)) do
                if type(t) == "table" and isPetBucket(rawget(t, "Pet")) and rawget(t, "Currency") ~= nil then invCache = t break end
            end
        end)
        if invCache then log("Inventory read OK (gc)") return invCache end
    end
    log("Reading the bot inventory...")
    pcall(function()
        local S = require(RS.Library.Client.Save)
        local d
        local t0 = os.clock()
        while not d and os.clock() - t0 < 20 do
            local ok2, r = pcall(S.Get)
            if ok2 and type(r) == "table" then d = r end
            if not d then task.wait(0.5) end
        end
        if d and type(d.Inventory) == "table" and isPetBucket(d.Inventory.Pet) then invCache = d.Inventory
        elseif d then invCache = findInv(d, 0, {}) end
    end)
    if invCache then log("Inventory read OK") end
    if not invCache and getgc then
        pcall(function()
            for _, t in ipairs(getgc(true)) do
                if type(t) == "table" and isPetBucket(rawget(t, "Pet")) and rawget(t, "Currency") ~= nil then
                    invCache = t
                    break
                end
            end
        end)
    end
    return invCache
end

local function parseName(nm)
    local sh, pt = false, 0
    if nm:sub(1, 6) == "Shiny " then sh = true; nm = nm:sub(7) end
    if nm:sub(1, 7) == "Golden " then pt = 1; nm = nm:sub(8)
    elseif nm:sub(1, 8) == "Rainbow " then pt = 2; nm = nm:sub(9) end
    return nm, pt, sh
end

local function hasStock(r)
    if #(r.items or {}) == 0 then return true end
    local inv = getInv()
    if not inv then return true end
    for _, it in ipairs(r.items) do
        local id, pt, sh = parseName(it.n)
        local have = 0
        for _, e in pairs(inv.Pet) do
            if type(e) == "table" and e.id == id and (e.pt or 0) == pt and (e.sh and true or false) == sh then
                have = have + (tonumber(e._am) or 1)
            end
        end
        if have < it.q then
            if not said[r.id .. "s"] then
                said[r.id .. "s"] = true
                log("Withdrawal for " .. tostring(r.rbx_name) .. " skipped - this bot does not hold " .. it.q .. "x " .. it.n .. " (the other bot should send it)")
            end
            return false
        end
    end
    return true
end

local diagDone = false
local function fillOffer(r)
    log("Filling the offer...")
    if (r.gems or 0) > 0 then
        local ok, e = pcall(T.SetCurrency, "Diamonds", r.gems)
        if not ok then return false, "gems: " .. tostring(e) end
        task.wait(0.2)
    end
    if #(r.items or {}) > 0 then
        local inv = getInv()
        if not inv then return false, "cannot read the bot inventory" end
        for _, it in ipairs(r.items) do
            local id, pt, sh = parseName(it.n)
            local left = it.q
            for uid, e in pairs(inv.Pet) do
                if left <= 0 then break end
                if type(e) == "table" and e.id == id and (e.pt or 0) == pt and (e.sh and true or false) == sh then
                    local take = math.min(tonumber(e._am) or 1, left)
                    local function have()
                        local c = state(); local mi = c and myIndex(c)
                        local m = mi and sideOf(c, mi, lp)
                        local q = 0
                        if m then for _, p in ipairs(m.pets) do if p.n == it.n then q = p.q end end end
                        return q
                    end
                    local before = have()
                    local function waitAdded()
                        local tw = os.clock()
                        while os.clock() - tw < 3 do
                            task.wait(0.15)
                            if have() > before then return true end
                        end
                        return false
                    end
                    local ok, err = pcall(T.SetItem, "Pet", uid, take)
                    local got = waitAdded()
                    if not got then
                        local st0 = state()
                        local tries = {
                            function() return T.SetItem("Pet", uid, take, true) end,
                            function() return T.SetItem(uid, take, "Pet") end,
                            function() return T.AddItem("Pet", uid, take) end,
                            function() return NET["Server: Trading: Set Item"]:InvokeServer(st0._id, "Pet", uid, take, st0._counter) end,
                            function() return NET["Server: Trading: Set Item"]:InvokeServer("Pet", uid, take) end,
                            function() return NET["Server: Trading: Add Item"]:InvokeServer(st0._id, "Pet", uid, take, st0._counter) end,
                        }
                        for i, f in ipairs(tries) do
                            local ok2, e2 = pcall(f)
                            log("pet try " .. i .. ": " .. tostring(ok2) .. " " .. tostring(e2))
                            if waitAdded() then got = true break end
                        end
                    end
                    if got then
                        left = left - take
                    else
                        log("Could not add " .. it.n .. " (SetItem: " .. tostring(ok) .. " " .. tostring(err) .. ")")
                        if not diagDone then
                            diagDone = true
                            local ks = {}
                            for k in pairs(T) do ks[#ks + 1] = tostring(k) end
                            table.sort(ks)
                            log("Trading functions: " .. table.concat(ks, ","))
                            local ns = {}
                            for _, c in ipairs(NET:GetChildren()) do if c.Name:find("Trading") then ns[#ns + 1] = (c.Name:gsub("Server: Trading: ", "")) end end
                            log("Trading remotes: " .. table.concat(ns, ","))
                        end
                    end
                    task.wait(0.15)
                end
            end
            if left > 0 then
                local c = {}
                for _, e in pairs(inv.Pet) do
                    if type(e) == "table" and tostring(e.id):find(id, 1, true) then
                        c[#c + 1] = tostring(e.id) .. " pt=" .. tostring(e.pt) .. " sh=" .. tostring(e.sh) .. " am=" .. tostring(e._am)
                    end
                    if #c >= 4 then break end
                end
                log("Wanted '" .. it.n .. "' (id=" .. id .. " pt=" .. pt .. " sh=" .. tostring(sh) .. " x" .. it.q .. "); bot has: " .. (#c > 0 and table.concat(c, " | ") or "none"))
                return false, "bot is missing " .. left .. "x " .. it.n
            end
        end
    end
    return true
end

local function mineMatches(st, r)
    local mi = myIndex(st)
    if not mi then return false, "no index" end
    local m = sideOf(st, mi, lp)
    if m.gems ~= (r.gems or 0) then return false, "gems " .. m.gems end
    local have, want = {}, {}
    for _, p in ipairs(m.pets) do have[p.n] = p.q end
    for _, it in ipairs(r.items or {}) do want[it.n] = (want[it.n] or 0) + it.q end
    for nm, q in pairs(want) do if have[nm] ~= q then return false, nm .. " " .. tostring(have[nm]) end end
    for nm in pairs(have) do if not want[nm] then return false, "extra " .. nm end end
    return true
end

local function wdTrade(r)
    sigRejected = false
    local st = state()
    if not st then return false end
    local _, op = otherPlayer(st)
    if not op or op.UserId ~= tonumber(r.rbx_id) then
        log("Wrong player in the trade - cancelling")
        rejectTrade(); task.wait(2); dismiss()
        return false
    end
    local ok, why = fillOffer(r)
    if not ok then
        log("Cannot fill offer: " .. tostring(why))
        rejectTrade(); task.wait(2); dismiss()
        return false
    end
    task.wait(0.6)
    st = state()
    if not st then return false end
    local m, why2 = mineMatches(st, r)
    if not m then
        log("Offer does not match (" .. tostring(why2) .. ") - cancelling")
        rejectTrade(); task.wait(2); dismiss()
        return false
    end
    log("Offer ready for " .. tostring(r.rbx_name) .. " - waiting for them to Ready")
    local started, readyDone, confirmTried, bothConfirmed = os.clock(), false, false, false
    while true do
        st = state()
        if not st then break end
        if st._confirmed and st._confirmed[1] and st._confirmed[2] then bothConfirmed = true end
        if not bothConfirmed then
            if os.clock() - started > 150 then
                log("Timed out - cancelling")
                rejectTrade()
                break
            end
            local mi = myIndex(st)
            local oi2, op2 = otherPlayer(st)
            local theirs = oi2 and sideOf(st, oi2, op2)
            if theirs and (theirs.gems > 0 or #theirs.pets > 0) then
                log("They added items - cancelling")
                rejectTrade()
                break
            end
            if not mineMatches(st, r) then
                log("My offer changed - cancelling")
                rejectTrade()
                break
            end
            if not readyDone and not (st._ready and mi and st._ready[mi]) then
                readyDone = press("ready", st)
            elseif st._ready and st._ready[1] and st._ready[2] and not confirmTried then
                confirmTried = true
                press("confirm", st)
            end
        end
        task.wait(POLL)
    end
    local cancelled, sawCompleted = false, false
    local t0 = os.clock()
    while os.clock() - t0 < 8 do
        if cancelledText() then cancelled = true break end
        if completedText() then sawCompleted = true end
        if sawCompleted and os.clock() - t0 >= 2 then break end
        task.wait(0.3)
    end
    if sigRejected then cancelled = true end
    task.wait(0.5)
    dismiss()
    if bothConfirmed and not cancelled and not sawCompleted then log("Never saw Trade completed - not marking it sent") end
    return sawCompleted and not cancelled
end

local lastPoll = 0
local function tryWithdraw()
    if os.clock() - lastPoll < 2 then return end
    lastPoll = os.clock()
    local d = wdCall({ act = "list" })
    if not (d and d.list) then return end
    for _, r in ipairs(d.list) do
        if overLimit(r) then
            if not said[r.id] then
                said[r.id] = true
                local vs = getVals() or {}
                local bad
                for _, it in ipairs(r.items or {}) do if not vs[it.n] then bad = it.n break end end
                local why = bad and ("no value found for '" .. bad .. "'") or ("worth " .. string.format("%.2f", wdValue(r) / 1e9) .. "b")
                log("Withdrawal for " .. tostring(r.rbx_name) .. " skipped (" .. why .. ") - send it yourself and press Mark sent on the site")
            end
        elseif not paid[r.id] and (cool[r.id] or 0) < os.clock() and ((r.gems or 0) > 0 or #(r.items or {}) > 0) and hasStock(r) then
            local plr = Players:GetPlayerByUserId(tonumber(r.rbx_id) or 0)
            if not plr then
                if not said[r.id] then
                    said[r.id] = true
                    log("Withdrawal for " .. tostring(r.rbx_name) .. " - waiting for them to join this server")
                end
            else
                log("Sending trade to " .. plr.Name .. " (" .. tostring(r.gems) .. " gems, " .. #r.items .. " pet types)")
                local okR, resR = pcall(function() return NET["Server: Trading: Request"]:InvokeServer(plr) end)
                log("Trade request: " .. tostring(okR) .. " " .. tostring(resR))
                if not okR then pcall(T.Request, plr) end
                local t0 = os.clock()
                while os.clock() - t0 < 30 and not state() do task.wait(0.5) end
                if not state() then
                    log(plr.Name .. " did not accept in 30s - press Accept on the trade popup, or send the bot a trade yourself")
                    cool[r.id] = os.clock() + 10
                else
                    if wdTrade(r) then
                        paid[r.id] = true
                        log("Sent to " .. plr.Name)
                        markDone(r.id)
                    else
                        log("Withdrawal not completed - still pending on the site")
                        cool[r.id] = os.clock() + 15
                    end
                end
                return
            end
        end
    end
end

local function okItems(o)
    for _, p in ipairs(o.pets) do
        local l = tostring(p.n):lower()
        if not (l:find("huge ", 1, true) or l:find("titanic ", 1, true) or l:find("gargantuan ", 1, true)) then return false, p.n end
    end
    return true
end
local n = 0
local function runTrade(first)
    sigRejected = false
    local staleDone, cancelMid = false, false
    for _ = 1, 10 do if not completedText() then break end dismiss() task.wait(0.5) end
    if completedText() then staleDone = true log("Old Trade completed message still showing - will not credit this one") end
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
            local okI, badN = okItems(o)
            if nonEmpty and not okI then
                log("Rejected " .. tostring(badN) .. " - only Huge, Titanic, Gargantuan pets and gems are accepted")
                pcall(function() T.Reject() end)
                pcall(function() NET["Server: Trading: Reject"]:InvokeServer() end)
                task.wait(1); dismiss()
                return
            end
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
        if cancelledText() then cancelMid = true end
        task.wait(POLL)
    end
    local cancelled = false
    local sawCompleted = false
    local t0 = os.clock()
    while os.clock() - t0 < 8 do
        if cancelledText() then cancelled = true break end
        if completedText() then sawCompleted = true end
        if sawCompleted and os.clock() - t0 >= 2 then break end
        task.wait(0.3)
    end
    if sigRejected or cancelMid then cancelled = true end
    if cancelled or staleDone then sawCompleted = false end
    if sawCompleted and snapshot and not cancelled then
        log("Trade completed - pressing Ok, then crediting")
        dismiss()
        task.wait(2)
        n = n + 1
        log("Trade done")
        report(tostring(snapshot.uid) .. "-" .. os.time() .. "-" .. n, snapshot.uid, snapshot.name, snapshot.gems, snapshot.pets)
    elseif cancelled then
        log("Trade was cancelled - nothing credited")
    else
        log("Never saw Trade completed - nothing credited")
    end
    task.wait(0.5)
    dismiss()
end

log("Bot v45 (no withdraw limit, recognises Trade successfully completed, does not wait on the inventory read, finds pets via gc, shows why a withdrawal is skipped, inventory read fixed, trade request waits 30s, credits only after Trade completed) running. Key: " .. ((KEY ~= "PUT-YOUR-BOT_KEY-HERE") and "OK" or "MISSING - will not credit"))
while true do
    if state() then
        local r
        pcall(function()
            local st = state()
            local _, op = st and otherPlayer(st)
            if op then
                local d = wdCall({ act = "list" })
                for _, x in ipairs((d and d.list) or {}) do
                    local over = overLimit(x)
                    if tonumber(x.rbx_id) == op.UserId and not paid[x.id] and not over
                        and ((x.gems or 0) > 0 or #(x.items or {}) > 0) then
                        r = x
                        break
                    end
                end
            end
        end)
        if r then
            log("Withdrawal trade with " .. tostring(r.rbx_name))
            if wdTrade(r) then
                paid[r.id] = true
                log("Sent to " .. tostring(r.rbx_name))
                markDone(r.id)
            else
                log("Withdrawal not completed - still pending on the site")
                cool[r.id] = os.clock() + 15
            end
        else
            runTrade()
        end
    else
        dismiss()
        if acceptPopup() or acceptViaRemote() then task.wait(1) else tryWithdraw() end
    end
    task.wait(0.3)
end

end, function(e) return tostring(e) .. "\n" .. tostring(debug.traceback()) end)
if not __ok then lbl.Text = "ERROR: " .. tostring(__err) end
