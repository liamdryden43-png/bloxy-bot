local RS = game:GetService("ReplicatedStorage")
local lp = game:GetService("Players").LocalPlayer

local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.DisplayOrder = 999999
local box = Instance.new("TextBox")
box.Size = UDim2.new(0.6, 0, 0.9, 0)
box.Position = UDim2.new(0.38, 0, 0.05, 0)
box.BackgroundColor3 = Color3.new(0, 0, 0)
box.TextColor3 = Color3.new(1, 1, 1)
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextYAlignment = Enum.TextYAlignment.Top
box.TextWrapped = true
box.MultiLine = true
box.TextEditable = false
box.ClearTextOnFocus = false
box.TextSize = 11
box.Text = "Running..."
box.Parent = gui
pcall(function() gui.Parent = game:GetService("CoreGui") end)
if not gui.Parent then gui.Parent = lp.PlayerGui end

local out = {}
local function add(s) out[#out + 1] = tostring(s) end
local function flush() box.Text = table.concat(out, "\n") end

local function dump(v, depth, seen, prefix)
    if depth > 3 or type(v) ~= "table" then return end
    local cnt = 0
    for k, x in pairs(v) do
        cnt = cnt + 1
        if cnt > 25 then add(prefix .. "...") break end
        local val
        if type(x) == "table" then val = "{table}"
        elseif typeof(x) == "Instance" then val = "Instance " .. x.Name
        else val = tostring(x) end
        add(prefix .. tostring(k) .. " = " .. string.sub(val, 1, 50))
        if type(x) == "table" and not seen[x] then seen[x] = true dump(x, depth + 1, seen, prefix .. "  ") end
    end
end

local function step(name, f)
    local ok, err = pcall(f)
    if not ok then add("ERROR in " .. name .. ": " .. tostring(err)) end
    flush()
end

step("library", function()
    local lib = require(RS:WaitForChild("Library", 5))
    local T = lib.Client.TradingCmds
    add("TradingCmds = " .. type(T))
    if type(T) == "table" then
        for k, v in pairs(T) do add("T." .. tostring(k) .. " = " .. type(v)) end
        for _, nm in ipairs({ "GetState", "GetTradeState", "GetCurrentTrade", "GetTrade", "Get", "GetOffer", "GetOffers", "IsTrading" }) do
            if type(T[nm]) == "function" then
                local ok2, r = pcall(T[nm])
                add("call " .. nm .. " -> " .. tostring(ok2) .. " " .. type(r))
                if type(r) == "table" then dump(r, 0, {}, "   ") end
            end
        end
    end
end)

step("tradestate", function()
    local TS = require(RS.Library.Client.TradingCmds.TradeState)
    add("TradeState = " .. type(TS))
    if type(TS) == "table" then
        for k, v in pairs(TS) do add("TS." .. tostring(k) .. " = " .. type(v)) end
        dump(TS, 0, {}, "   ")
    end
end)

step("window text", function()
    add("--- TRADE WINDOW TEXT ---")
    local n = 0
    for _, d in ipairs(lp.PlayerGui:GetDescendants()) do
        if d:IsA("TextLabel") and d.Text ~= "" then
            local p = d:GetFullName()
            if p:find("Trad") and n < 50 then
                n = n + 1
                add(string.sub(p, -70) .. " = " .. d.Text)
            end
        end
    end
end)

step("window items", function()
    add("--- TRADE WINDOW ITEMS ---")
    local m = 0
    for _, d in ipairs(lp.PlayerGui:GetDescendants()) do
        if (d:IsA("ImageButton") or d:IsA("ImageLabel")) and m < 30 then
            local p = d:GetFullName()
            if p:find("Trad") then
                m = m + 1
                add(string.sub(p, -70))
            end
        end
    end
end)

add("--- DONE ---")
flush()
pcall(function() if setclipboard then setclipboard(table.concat(out, "\n")) end end)
