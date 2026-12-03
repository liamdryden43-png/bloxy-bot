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
local function dump(v, depth, seen, prefix)
    if depth > 5 or type(v) ~= "table" then return end
    local cnt = 0
    for k, x in pairs(v) do
        cnt = cnt + 1
        if cnt > 12 then add(prefix .. "...") break end
        local val
        if type(x) == "table" then val = "{}"
        elseif typeof(x) == "Instance" then val = "Inst " .. x.Name
        else val = typeof(x) .. " " .. tostring(x) end
        add(prefix .. tostring(k) .. "=" .. string.sub(val, 1, 40))
        if type(x) == "table" and not seen[x] then seen[x] = true dump(x, depth + 1, seen, prefix .. " ") end
    end
end
local ok, err = pcall(function()
    local T = require(RS.Library.Client.TradingCmds)
    local s = T.GetState()
    add("STATE:")
    dump(s, 0, {}, " ")
    local mt = getmetatable(s)
    if mt and type(mt.__index) == "table" then
        add("METHODS:")
        for k, v in pairs(mt.__index) do add(" " .. tostring(k) .. "=" .. type(v)) end
    end
end)
if not ok then add("ERROR: " .. tostring(err)) end
box.Text = table.concat(out, "\n")
pcall(function() if setclipboard then setclipboard(box.Text) end end)
