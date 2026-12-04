local RS = game:GetService("ReplicatedStorage")
local lp = game:GetService("Players").LocalPlayer
local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.DisplayOrder = 999999
local box = Instance.new("TextBox")
box.Size = UDim2.new(0.5, 0, 0.7, 0)
box.Position = UDim2.new(0.49, 0, 0.02, 0)
box.BackgroundColor3 = Color3.new(0, 0, 0)
box.BackgroundTransparency = 0.1
box.TextColor3 = Color3.new(1, 1, 1)
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextYAlignment = Enum.TextYAlignment.Top
box.TextWrapped = true
box.MultiLine = true
box.TextEditable = false
box.TextSize = 11
box.Text = "Running..."
box.Parent = gui
pcall(function() gui.Parent = game:GetService("CoreGui") end)
if not gui.Parent then gui.Parent = lp.PlayerGui end

local out = {}
local function flush()
    while #out > 45 do table.remove(out, 1) end
    box.Text = table.concat(out, "\n")
end
local function add(s) out[#out + 1] = tostring(s); flush() end

local function fmt(v, d)
    d = d or 0
    local t = typeof(v)
    if t == "Instance" then return "Inst:" .. v.Name end
    if type(v) ~= "table" then return t .. ":" .. tostring(v) end
    if d >= 3 then return "{...}" end
    local parts, c = {}, 0
    for k, x in pairs(v) do
        c = c + 1
        if c > 8 then parts[#parts + 1] = "..." break end
        parts[#parts + 1] = tostring(k) .. "=" .. fmt(x, d + 1)
    end
    return "{" .. table.concat(parts, ", ") .. "}"
end

add("diag4 v2 started")

local okh, errh = pcall(function()
    local old
    old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        local m = getnamecallmethod()
        if (m == "InvokeServer" or m == "FireServer") and typeof(self) == "Instance" and string.find(self.Name, "Trading") then
            local a = table.pack(...)
            local parts = {}
            for i = 1, a.n do parts[#parts + 1] = fmt(a[i]) end
            local line = string.sub(self.Name, 1, 40) .. "(" .. table.concat(parts, " , ") .. ")"
            task.defer(function() add(line) end)
        end
        return old(self, ...)
    end))
end)
add("hook: " .. tostring(okh) .. " " .. tostring(errh or ""))

-- also wrap the trading functions themselves
pcall(function()
    local T = require(RS.Library.Client.TradingCmds)
    for _, nm in ipairs({ "SetItem", "SetCurrency", "SetReady", "SetConfirmed", "Request" }) do
        local orig = T[nm]
        if type(orig) == "function" then
            T[nm] = function(...)
                local a = table.pack(...)
                local parts = {}
                for i = 1, a.n do parts[#parts + 1] = fmt(a[i]) end
                task.defer(function() add("T." .. nm .. "(" .. table.concat(parts, " , ") .. ")") end)
                return orig(...)
            end
        end
    end
    add("wrapped TradingCmds functions")
end)

-- and the raw remote methods
pcall(function()
    local rf = Instance.new("RemoteFunction")
    local oldInv
    oldInv = hookfunction(rf.InvokeServer, newcclosure(function(self, ...)
        if typeof(self) == "Instance" and string.find(self.Name, "Trading") then
            local a = table.pack(...)
            local parts = {}
            for i = 1, a.n do parts[#parts + 1] = fmt(a[i]) end
            local line = "RAW " .. string.sub(self.Name, 1, 40) .. "(" .. table.concat(parts, " , ") .. ")"
            task.defer(function() add(line) end)
        end
        return oldInv(self, ...)
    end))
    add("raw hook ok")
end)

task.spawn(function()
    local ok, Save = pcall(function() return require(RS.Library.Client.Save) end)
    add("Save require: " .. tostring(ok) .. " " .. type(Save))
    if ok and type(Save) == "table" then
        local g, d = pcall(Save.Get)
        add("Save.Get: " .. tostring(g) .. " " .. type(d))
        if g and type(d) == "table" and type(d.Inventory) == "table" then
            local c = 0
            for uid, p in pairs(d.Inventory.Pet or {}) do
                c = c + 1
                if c <= 2 then add("PET " .. tostring(uid) .. " = " .. fmt(p)) end
            end
            for uid, p in pairs(d.Inventory.Currency or {}) do
                add("CUR " .. tostring(uid) .. " = " .. fmt(p))
                break
            end
        end
    end
end)
