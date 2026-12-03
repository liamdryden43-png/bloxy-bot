local RS = game:GetService("ReplicatedStorage")
local lp = game:GetService("Players").LocalPlayer
local out = {}
local function add(s) out[#out + 1] = s end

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

local ok, lib = pcall(function() return require(RS:WaitForChild("Library")) end)
add("Library ok=" .. tostring(ok))
if ok then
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
end

local ok3, TS = pcall(function() return require(RS.Library.Client.TradingCmds.TradeState) end)
add("TradeState ok=" .. tostring(ok3) .. " " .. type(TS))
if type(TS) == "table" then
    for k, v in pairs(TS) do add("TS." .. tostring(k) .. " = " .. type(v)) end
    dump(TS, 0, {}, "   ")
end

local text = table.concat(out, "\n")
pcall(function() if setclipboard then setclipboard(text) end end)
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
box.Text = text
box.Parent = gui
pcall(function() gui.Parent = game:GetService("CoreGui") end)
if not gui.Parent then gui.Parent = lp.PlayerGui end
