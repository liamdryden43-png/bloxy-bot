local RS = game:GetService("ReplicatedStorage")
local lp = game:GetService("Players").LocalPlayer
local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.DisplayOrder = 999999
local box = Instance.new("TextBox")
box.Size = UDim2.new(0.75, 0, 0.95, 0)
box.Position = UDim2.new(0.24, 0, 0.02, 0)
box.BackgroundColor3 = Color3.new(0, 0, 0)
box.TextColor3 = Color3.new(1, 1, 1)
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextYAlignment = Enum.TextYAlignment.Top
box.TextWrapped = false
box.MultiLine = true
box.TextEditable = false
box.TextSize = 9
box.Text = "Running..."
box.Parent = gui
pcall(function() gui.Parent = game:GetService("CoreGui") end)
if not gui.Parent then gui.Parent = lp.PlayerGui end
local out = {}
local function add(s) out[#out + 1] = tostring(s) end
local function flush() box.Text = table.concat(out, "\n") end
local function dump(v, depth, prefix, maxn)
    if depth > 3 or type(v) ~= "table" then return end
    local c = 0
    for k, x in pairs(v) do
        c = c + 1
        if c > maxn then add(prefix .. "...") break end
        local val
        if type(x) == "table" then val = "{}" else val = typeof(x) .. " " .. tostring(x) end
        add(prefix .. tostring(k) .. "=" .. string.sub(val, 1, 40))
        if type(x) == "table" then dump(x, depth + 1, prefix .. " ", maxn) end
    end
end
local function step(name, f)
    local ok, err = pcall(f)
    if not ok then add("ERROR " .. name .. ": " .. tostring(err)) end
    flush()
end

step("remotes", function()
    add("--- TRADE REMOTES ---")
    for _, r in ipairs(RS.Network:GetChildren()) do
        if r.Name:find("Trad") then add(r.ClassName .. " " .. r.Name) end
    end
end)

step("funcs", function()
    local T = require(RS.Library.Client.TradingCmds)
    for _, nm in ipairs({ "SetItem", "SetCurrency", "Request" }) do
        local f = T[nm]
        add("--- " .. nm .. " ---")
        local ok, info = pcall(function() return debug.getinfo(f) end)
        if ok and info then add("nparams=" .. tostring(info.nparams) .. " isvararg=" .. tostring(info.is_vararg)) end
        local gc = debug.getconstants or getconstants
        if gc then
            local ok2, cs = pcall(gc, f)
            if ok2 and type(cs) == "table" then
                local t = {}
                for _, c in pairs(cs) do if type(c) == "string" then t[#t + 1] = c end end
                add("consts: " .. table.concat(t, " | "))
            end
        else
            add("no getconstants")
        end
        local gu = debug.getupvalues or getupvalues
        if gu then
            local ok3, ups = pcall(gu, f)
            if ok3 and type(ups) == "table" then
                local t = {}
                for k, u in pairs(ups) do t[#t + 1] = tostring(k) .. ":" .. typeof(u) end
                add("upvals: " .. table.concat(t, " "))
            end
        end
    end
end)

step("save", function()
    add("--- INVENTORY ---")
    local Save = require(RS.Library.Client.Save)
    local d = Save.Get()
    local ks = {}
    for k in pairs(d) do ks[#ks + 1] = tostring(k) end
    add("save keys: " .. table.concat(ks, ","))
    local inv = d.Inventory
    if inv then
        local k2 = {}
        for k in pairs(inv) do k2[#k2 + 1] = tostring(k) end
        add("inventory: " .. table.concat(k2, ","))
        local c = 0
        for uid, p in pairs(inv.Pet or {}) do
            c = c + 1
            if c <= 3 then add("PET uid=" .. tostring(uid)); dump(p, 0, "  ", 10) end
        end
        add("pet count shown 3 of " .. tostring(c))
        for uid, p in pairs(inv.Currency or {}) do
            add("CURRENCY uid=" .. tostring(uid)); dump(p, 0, "  ", 10)
            break
        end
    end
end)

add("--- DONE ---")
flush()
pcall(function() if setclipboard then setclipboard(box.Text) end end)
