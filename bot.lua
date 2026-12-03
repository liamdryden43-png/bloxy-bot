-- BloxyUpgrades auto-deposit bot (Velocity / executor). UNTESTED.
local API = "https://bloxy-api.liamdryden43.workers.dev/bot/deposit"
local KEY = "PUT-YOUR-BOT_KEY-HERE"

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

-- big box that shows the live trade data (so we can read the real structure)
local dgui = Instance.new("ScreenGui"); dgui.ResetOnSpawn = false; dgui.DisplayOrder = 999998
local dbox = Instance.new("TextBox")
dbox.Size = UDim2.new(0.55, 0, 0.85, 0); dbox.Position = UDim2.new(0.43, 0, 0.05, 0)
dbox.BackgroundColor3 = Color3.new(0, 0, 0); dbox.BackgroundTransparency = 0.15
dbox.TextColor3 = Color3.new(1, 1, 1); dbox.TextSize = 11; dbox.TextWrapped = true
dbox.TextXAlignment = Enum.TextXAlignment.Left; dbox.TextYAlignment = Enum.TextYAlignment.Top
dbox.MultiLine = true; dbox.TextEditable = false; dbox.ClearTextOnFocus = false
dbox.Visible = false; dbox.Parent = dgui
pcall(function() dgui.Parent = game:GetService("CoreGui") end)
if not dgui.Parent then dgui.Parent = lp.PlayerGui end
local function dump(v, depth, seen, out, prefix)
    if depth > 4 or type(v) ~= "table" then return end
    local cnt = 0
    for k, x in pairs(v) do
        cnt = cnt + 1
        if cnt > 16 then out[#out + 1] = prefix .. "..." break end
        local val
        if type(x) == "table" then val = "{table}"
        elseif typeof(x) == "Instance" then val = "Instance " .. x.Name
        else val = tostring(x) end
        out[#out + 1] = prefix .. tostring(k) .. " = " .. string.sub(val, 1, 40)
        if type(x) == "table" and not seen[x] then seen[x] = true dump(x, depth + 1, seen, out, prefix .. "  ") end
    end
end

-- game state (best effort: PS99 client library)
local function state()
    local ok, st = pcall(function()
        local lib = require(RS:WaitForChild("Library", 2))
        return lib.Client.TradingCmds.GetState()
    end)
    return ok and st or nil
end
local function whoTrades(st)
    -- the other player's name/userId, best effort
    local other
    pcall(function()
        for _, k in ipairs({ "_players", "_users", "_participants" }) do
            if type(st[k]) == "table" then
                for _, p in pairs(st[k]) do
                    if typeof(p) == "Instance" and p ~= lp then other = p end
                    if type(p) == "table" and p.UserId and p.UserId ~= lp.UserId then other = p end
                end
            end
        end
        if not other and st._partner then other = st._partner end
    end)
    if other then return other.UserId, other.Name end
end
local function readOffer(st)
    -- returns {gems=n, pets={{n=,q=}}} for the OTHER player, or nil if it cannot be read safely
    local ok, res = pcall(function()
        local items = st._items or st._offer or st._offers
        local gems = st._diamonds or st._gems or {}
        local uid = select(1, whoTrades(st))
        if not (items and uid) then return nil end
        local function pick(t) return t[uid] or t[tostring(uid)] end
        local mine = pick(items)
        if type(mine) ~= "table" then return nil end
        local pets, tot = {}, {}
        for _, e in pairs(mine) do
            local d = e._data or e.data or e
            local n = d.id or d.name
            local q = e._am or e.am or e.amount or d._am or 1
            if type(n) ~= "string" then return nil end
            tot[n] = (tot[n] or 0) + q
        end
        for n, q in pairs(tot) do pets[#pets + 1] = { n = n, q = q } end
        local g = gems[uid] or gems[tostring(uid)] or 0
        if type(g) ~= "number" then g = 0 end
        return { gems = g, pets = pets }
    end)
    if ok then return res end
end
local function sig(o)
    local t = {}
    for _, p in ipairs(o.pets) do t[#t + 1] = p.n .. "x" .. p.q end
    table.sort(t)
    return o.gems .. "|" .. table.concat(t, ",")
end
local function windowOpen() return findBtn({ "ready", "confirm", "unready" }) ~= nil end
local function completeSeen()
    for _, d in ipairs(lp.PlayerGui:GetDescendants()) do
        if d:IsA("TextLabel") and visible(d) then
            local t = (d.Text or ""):lower()
            if t:find("trade complete") or t:find("trade successful") or t:find("trade completed") then return true end
        end
    end
    return false
end

local n = 0
local function runTrade()
    local started, last, since, clicked = os.clock(), nil, os.clock(), false
    local snapshot, uid, uname, warned
    while windowOpen() do
        if os.clock() - started > TIMEOUT then log("Timed out") click(findBtn({ "decline", "cancel", "close" })) return end
        local st = state()
        local o = st and readOffer(st)
        if not o then
            if not warned then warned = true; log("Waiting - cannot read their offer yet (will not confirm)") end
        else
            uid, uname = whoTrades(st)
            local s = sig(o)
            if s ~= last then last, since, snapshot = s, os.clock(), o; clicked = false end
            if (o.gems > 0 or #o.pets > 0) and os.clock() - since >= SETTLE and not clicked then
                local b = findBtn({ "ready", "confirm" })
                if b then click(b) clicked = true; log("Ready: " .. s) end
            elseif clicked then
                local b = findBtn({ "confirm" })
                if b then
                    local o2 = readOffer(state() or {})
                    if o2 and sig(o2) == last then click(b) else log("Offer changed - cancel") click(findBtn({ "decline", "cancel" })) return end
                end
            end
        end
        task.wait(POLL)
    end
    task.wait(2)
    if clicked and snapshot and uid and completeSeen() then
        n = n + 1
        report(tostring(uid) .. "-" .. os.time() .. "-" .. n, uid, uname or "?", snapshot.gems, snapshot.pets)
    else
        log("Trade closed without completing - nothing credited")
    end
end

log("Bot v4 running. Waiting for trades...")
local lastDump = 0
while true do
    local st = state()
    if st and os.clock() - lastDump > 3 then
        lastDump = os.clock()
        local out = {}
        dump(st, 0, {}, out, "")
        dbox.Text = "TRADE STATE:\n" .. table.concat(out, "\n")
        dbox.Visible = true
    elseif not st then
        dbox.Visible = false
    end
    if windowOpen() then
        runTrade()
    else
        if acceptPopup() or acceptViaRemote() then task.wait(3) end
    end
    task.wait(1)
end

end, function(e) return tostring(e) .. "\n" .. tostring(debug.traceback()) end)
if not __ok then lbl.Text = "ERROR: " .. tostring(__err) end
