local RS = game:GetService("ReplicatedStorage")
local lp = game:GetService("Players").LocalPlayer
local gui = Instance.new("ScreenGui"); gui.ResetOnSpawn = false; gui.DisplayOrder = 999999
local box = Instance.new("TextBox")
box.Size = UDim2.new(0.7, 0, 0.36, 0); box.Position = UDim2.new(0.01, 0, 0.62, 0)
box.BackgroundColor3 = Color3.new(0, 0, 0); box.TextColor3 = Color3.new(1, 1, 1)
box.TextXAlignment = Enum.TextXAlignment.Left; box.TextYAlignment = Enum.TextYAlignment.Top
box.TextWrapped = true; box.MultiLine = true; box.TextEditable = false
box.ClearTextOnFocus = false; box.TextSize = 11; box.Text = "diag5 starting"; box.Parent = gui
pcall(function() gui.Parent = game:GetService("CoreGui") end)
if not gui.Parent then gui.Parent = lp.PlayerGui end
local out = {}
local function add(s)
    out[#out + 1] = tostring(s)
    while #out > 40 do table.remove(out, 1) end
    box.Text = table.concat(out, "\n")
end
local function short(x)
    if type(x) == "table" then return "{table}" end
    if typeof(x) == "Instance" then return "Inst " .. x.Name end
    return string.sub(tostring(x), 1, 40)
end
local function dump(v, d, pre, acc)
    if type(v) ~= "table" or d > 4 then return end
    local c = 0
    for k, x in pairs(v) do
        c = c + 1
        if c > 8 then acc[#acc + 1] = pre .. "..." break end
        acc[#acc + 1] = pre .. short(k) .. "=" .. short(x)
        if type(x) == "table" then dump(x, d + 1, pre .. " ", acc) end
    end
end
local T = require(RS.Library.Client.TradingCmds)
for _, nm in ipairs({ "SetItem", "SetCurrency", "Request" }) do
    local f = T[nm]
    if type(f) == "function" then
        local ok, n, va = pcall(debug.info, f, "a")
        add(nm .. " params=" .. tostring(n) .. " vararg=" .. tostring(va))
        if getconstants then
            local ok2, cs = pcall(getconstants, f)
            if ok2 and type(cs) == "table" then
                local t = {}
                for _, c in pairs(cs) do t[#t + 1] = short(c) end
                add(" const: " .. string.sub(table.concat(t, ","), 1, 300))
            end
        end
        if getupvalues then
            local ok3, ups = pcall(getupvalues, f)
            if ok3 and type(ups) == "table" then
                local t = {}
                for _, u in pairs(ups) do t[#t + 1] = short(u) end
                add(" ups: " .. string.sub(table.concat(t, ","), 1, 200))
            end
        end
    end
end
local last = ""
while true do
    local ok, st = pcall(T.GetState)
    if ok and type(st) == "table" and st._items then
        local mi
        for i, p in pairs(st._players or {}) do if p == lp then mi = i end end
        if mi then
            local acc = {}
            dump(st._items[mi], 0, "", acc)
            local s = table.concat(acc, "\n")
            if s ~= last then
                last = s
                add("--- my offer changed ---")
                for i = 1, math.min(#acc, 22) do add(acc[i]) end
                pcall(function() if setclipboard then setclipboard(table.concat(out, "\n")) end end)
            end
        end
    end
    task.wait(1)
end
