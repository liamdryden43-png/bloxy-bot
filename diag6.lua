local RS = game:GetService("ReplicatedStorage")
local lp = game:GetService("Players").LocalPlayer
pcall(function()
    for _, g in ipairs(game:GetService("CoreGui"):GetChildren()) do
        if g:IsA("ScreenGui") and g.DisplayOrder == 999999 and g:FindFirstChildWhichIsA("TextBox") then g:Destroy() end
    end
end)
pcall(function()
    for _, g in ipairs(lp.PlayerGui:GetChildren()) do
        if g:IsA("ScreenGui") and g.DisplayOrder == 999999 and g:FindFirstChildWhichIsA("TextBox") then g:Destroy() end
    end
end)
local gui = Instance.new("ScreenGui"); gui.ResetOnSpawn = false; gui.DisplayOrder = 999999
local box = Instance.new("TextBox")
box.Size = UDim2.new(0.34, 0, 0.9, 0); box.Position = UDim2.new(0.01, 0, 0.05, 0)
box.BackgroundColor3 = Color3.new(0, 0, 0); box.TextColor3 = Color3.new(1, 1, 1)
box.TextXAlignment = Enum.TextXAlignment.Left; box.TextYAlignment = Enum.TextYAlignment.Top
box.TextWrapped = true; box.MultiLine = true; box.TextEditable = false
box.ClearTextOnFocus = false; box.TextSize = 11; box.Text = "diag6 v3 starting (wait up to 40s)"; box.Parent = gui
pcall(function() gui.Parent = game:GetService("CoreGui") end)
if not gui.Parent then gui.Parent = lp.PlayerGui end
local out = {}
local function add(s)
    out[#out + 1] = tostring(s)
    while #out > 40 do table.remove(out, 1) end
    box.Text = table.concat(out, "\n")
    pcall(function() if setclipboard then setclipboard(table.concat(out, "\n")) end end)
end
local function short(x)
    if type(x) == "table" then return "{table}" end
    if typeof(x) == "Instance" then return "Inst " .. x.Name end
    return string.sub(tostring(x), 1, 30)
end
local function dump(v, d, pre, maxn)
    if type(v) ~= "table" or d > 3 then return end
    local c = 0
    for k, x in pairs(v) do
        c = c + 1
        if c > maxn then add(pre .. "...") break end
        add(pre .. short(k) .. "=" .. short(x))
        if type(x) == "table" then dump(x, d + 1, pre .. " ", maxn) end
    end
end
local T = require(RS.Library.Client.TradingCmds)
local inv
task.spawn(function()
    local ok, S = pcall(require, RS.Library.Client.Save)
    add("Save module: " .. tostring(ok) .. " " .. type(S))
    if ok and type(S) == "table" then
        local ok2, d = pcall(S.Get)
        add("Save.Get: " .. tostring(ok2) .. " " .. type(d))
        if ok2 and type(d) == "table" then inv = d.Inventory or d end
    end
end)
local t0 = os.clock()
while not inv and os.clock() - t0 < 40 do task.wait(0.2) end
if not inv then add("no inventory after 40s") else add("inventory took " .. string.format("%.1f", os.clock() - t0) .. "s") end
local firstUid, firstCls
if inv then
    for cls, b in pairs(inv) do
        if type(b) == "table" then
            local n = 0
            for _ in pairs(b) do n = n + 1 end
            add("class " .. tostring(cls) .. " count=" .. n)
        end
    end
    if type(inv.Pet) == "table" then
        local c = 0
        for uid, e in pairs(inv.Pet) do
            c = c + 1
            if c == 1 then firstUid, firstCls = uid, "Pet" end
            if c <= 2 then add("pet " .. tostring(uid)); dump(e, 1, "  ", 8) end
        end
    end
    if type(inv.Currency) == "table" then
        add("Currency:")
        dump(inv.Currency, 1, "  ", 6)
    end
end
add("waiting for an open trade...")
while true do
    local ok, st = pcall(T.GetState)
    if ok and type(st) == "table" and not st._destroyed then break end
    task.wait(1)
end
task.wait(1)
add("trade open - testing")
local r1, e1 = pcall(T.SetCurrency, "Diamonds", 1)
add("SetCurrency Diamonds 1: " .. tostring(r1) .. " " .. short(e1))
task.wait(1)
if firstUid then
    local r2, e2 = pcall(T.SetItem, firstCls, firstUid, 1)
    add("SetItem Pet uid 1: " .. tostring(r2) .. " " .. short(e2))
end
task.wait(1)
add("done - look at Your Offer")
