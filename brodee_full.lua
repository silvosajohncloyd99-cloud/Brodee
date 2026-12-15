--[[
    BRODEE | Blox Fruits hub for Delta
    Status: NOT run against the live game by the author.
    Unverified (from memory of public behaviour, not from a dump of your build):
      quest table, CommF_ remote arguments, lp.Data paths, _WorldOrigin.Locations.
    Anything that cannot be found at runtime reports it in the status line instead of failing silently.
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local Lighting = game:GetService("Lighting")
local lp = Players.LocalPlayer

local genv = (getgenv and getgenv()) or _G
if genv.BRODEE and genv.BRODEE.Unload then pcall(genv.BRODEE.Unload) end

local B = { run = true, conns = {}, target = nil, tween = nil, status = "idle", started = os.clock() }
genv.BRODEE = B

local function bind(signal, fn)
    local c = signal:Connect(fn)
    table.insert(B.conns, c)
    return c
end

-- ------------------------------------------------------------------ data
local SEA_NAMES = { [2753915549] = "Sea 1", [4442272183] = "Sea 2", [7449423635] = "Sea 3" } -- [memory, unverified]
local SEA1_PLACE = 2753915549

-- Quest table, Sea 1 only [memory, unverified]. Last entry whose min <= level wins.
local QUESTS = {
    { min = 1,   quest = "BanditQuest1",   idx = 1, mob = "Bandit" },
    { min = 10,  quest = "JungleQuest",    idx = 1, mob = "Monkey" },
    { min = 15,  quest = "JungleQuest",    idx = 2, mob = "Gorilla" },
    { min = 30,  quest = "BuggyQuest1",    idx = 1, mob = "Pirate" },
    { min = 40,  quest = "BuggyQuest1",    idx = 2, mob = "Brute" },
    { min = 60,  quest = "DesertQuest",    idx = 1, mob = "Desert Bandit" },
    { min = 75,  quest = "DesertQuest",    idx = 2, mob = "Desert Officer" },
    { min = 90,  quest = "SnowQuest",      idx = 1, mob = "Snow Bandit" },
    { min = 100, quest = "SnowQuest",      idx = 2, mob = "Snowman" },
    { min = 120, quest = "MarineQuest2",   idx = 1, mob = "Chief Petty Officer" },
    { min = 150, quest = "SkyQuest",       idx = 1, mob = "Sky Bandit" },
    { min = 175, quest = "SkyQuest",       idx = 2, mob = "Dark Master" },
    { min = 190, quest = "PrisonerQuest",  idx = 1, mob = "Prisoner" },
    { min = 210, quest = "PrisonerQuest",  idx = 2, mob = "Dangerous Prisoner" },
    { min = 250, quest = "ColosseumQuest", idx = 1, mob = "Toga Warrior" },
    { min = 275, quest = "ColosseumQuest", idx = 2, mob = "Gladiator" },
    { min = 300, quest = "MagmaQuest",     idx = 1, mob = "Military Soldier" },
    { min = 325, quest = "MagmaQuest",     idx = 2, mob = "Military Spy" },
    { min = 375, quest = "FishmanQuest",   idx = 1, mob = "Fishman Warrior" },
    { min = 400, quest = "FishmanQuest",   idx = 2, mob = "Fishman Commando" },
    { min = 450, quest = "SkyExp1Quest",   idx = 1, mob = "God's Guard" },
    { min = 475, quest = "SkyExp1Quest",   idx = 2, mob = "Shanda" },
    { min = 525, quest = "SkyExp2Quest",   idx = 1, mob = "Royal Squad" },
    { min = 550, quest = "SkyExp2Quest",   idx = 2, mob = "Royal Soldier" },
    { min = 625, quest = "FountainQuest",  idx = 1, mob = "Galley Pirate" },
    { min = 650, quest = "FountainQuest",  idx = 2, mob = "Galley Captain" },
}

-- Quest giver positions: UNKNOWN. Fill CFrame.new(x, y, z) per quest code. nil = start the quest where you stand.
local GIVER = {
    BanditQuest1 = nil, JungleQuest = nil, BuggyQuest1 = nil, DesertQuest = nil, SnowQuest = nil,
    MarineQuest2 = nil, SkyQuest = nil, PrisonerQuest = nil, ColosseumQuest = nil, MagmaQuest = nil,
    FishmanQuest = nil, SkyExp1Quest = nil, SkyExp2Quest = nil, FountainQuest = nil,
}

local STATS = { "Melee", "Defense", "Sword", "Gun", "Demon Fruit" }

-- ---------------------------------------------------------------- config
local Cfg = {
    AutoFarm = false, Weapon = "Melee", Method = "Quest", NearestDist = 1500,
    TweenOption = "Tween", Speed = 200, Hover = 8, Bring = false, BringRadius = 300,
    PosMethod = "Above", AutoHaki = true, AttackInterval = 0.12, AttackRange = 45,
    StatPoints = 1, AddStats = false,
    ESPPlayers = false, ESPFruits = false, ESPIslands = false,
    AntiAFK = true, Noclip = false, WalkSpeedOn = false, WalkSpeed = 40, FPSBoost = false,
    JobId = "", Island = "", UITransparency = 0, LauncherSize = 46,
}
for _, s in ipairs(STATS) do Cfg["Stat_" .. s] = false end

-- --------------------------------------------------------------- helpers
local function root()
    local c = lp.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function humanoid()
    local c = lp.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function alive(model)
    if not model or not model.Parent then return false end
    local h = model:FindFirstChildOfClass("Humanoid")
    return h ~= nil and h.Health > 0 and model:FindFirstChild("HumanoidRootPart") ~= nil
end

local function playerLevel()
    local d = lp:FindFirstChild("Data")
    local l = d and d:FindFirstChild("Level")
    return l and l.Value or nil
end

local function commF()
    local r = RS:FindFirstChild("Remotes")
    return r and r:FindFirstChild("CommF_")
end

local function setStatus(text)
    B.status = text
    if B.statusLabel then B.statusLabel.Text = text end
end

local function questActive()
    local pg = lp:FindFirstChild("PlayerGui")
    local main = pg and pg:FindFirstChild("Main")
    local q = main and main:FindFirstChild("Quest")
    return q ~= nil and q.Visible == true
end

local function pickEntry(level)
    local chosen
    for _, e in ipairs(QUESTS) do
        if level >= e.min then chosen = e end
    end
    return chosen
end

local function nearestMob(filterName, maxDist)
    local r = root()
    local folder = workspace:FindFirstChild("Enemies")
    if not r or not folder then return nil end
    local best, bestDist
    for _, m in ipairs(folder:GetChildren()) do
        if alive(m) and (not filterName or m.Name == filterName) then
            local d = (m.HumanoidRootPart.Position - r.Position).Magnitude
            if (not maxDist or d <= maxDist) and (not bestDist or d < bestDist) then
                best, bestDist = m, d
            end
        end
    end
    return best
end

local function cancelTween()
    if B.tween then
        pcall(function() B.tween:Cancel() end)
        B.tween = nil
    end
end

local function travelTo(cf, timeout)
    local r = root()
    if not r then return false end
    local dist = (r.Position - cf.Position).Magnitude
    if dist > 3 then
        cancelTween()
        B.tween = TweenService:Create(r, TweenInfo.new(dist / Cfg.Speed, Enum.EasingStyle.Linear), { CFrame = cf })
        B.tween:Play()
        local t0 = os.clock()
        while B.run and B.tween and B.tween.PlaybackState == Enum.PlaybackState.Playing do
            if os.clock() - t0 > (timeout or 90) then break end
            task.wait(0.1)
        end
        cancelTween()
    end
    return true
end

local function equipWeapon()
    local c, h = lp.Character, humanoid()
    if not c or not h then return end
    for _, t in ipairs(c:GetChildren()) do
        if t:IsA("Tool") and t.ToolTip == Cfg.Weapon then return t end
    end
    for _, t in ipairs(lp.Backpack:GetChildren()) do
        if t:IsA("Tool") and t.ToolTip == Cfg.Weapon then
            h:EquipTool(t)
            return t
        end
    end
end

local function goalFor(tgt)
    local hrp = tgt.HumanoidRootPart
    local p, h = hrp.Position, Cfg.Hover
    if Cfg.PosMethod == "Below" then
        return CFrame.lookAt(p - Vector3.new(0, h, 0.05), p)
    elseif Cfg.PosMethod == "Behind" then
        return CFrame.lookAt((hrp.CFrame * CFrame.new(0, 0, h)).Position, p)
    end
    return CFrame.lookAt(p + Vector3.new(0, h, 0.05), p)
end

local function distTo(pos)
    local r = root()
    return r and math.floor((r.Position - pos).Magnitude) or 0
end

-- ------------------------------------------------------------ farm loops
bind(RunService.Heartbeat, function(dt)
    if Cfg.WalkSpeedOn then
        local h = humanoid()
        if h then h.WalkSpeed = Cfg.WalkSpeed end
    end
    if not Cfg.AutoFarm then return end
    local r, tgt = root(), B.target
    if not r or not alive(tgt) then return end
    local goal = goalFor(tgt)
    local dist = (r.Position - goal.Position).Magnitude
    if dist > 40 then
        if Cfg.TweenOption == "Lerp" then
            cancelTween()
            r.CFrame = r.CFrame:Lerp(goal, math.min(1, (Cfg.Speed * dt) / dist))
        elseif not B.tween or B.tween.PlaybackState ~= Enum.PlaybackState.Playing then
            cancelTween()
            B.tween = TweenService:Create(r, TweenInfo.new(dist / Cfg.Speed, Enum.EasingStyle.Linear), { CFrame = goal })
            B.tween:Play()
        end
    else
        cancelTween()
        r.CFrame = goal
        r.AssemblyLinearVelocity = Vector3.zero
    end
end)

bind(RunService.Stepped, function()
    if not (Cfg.AutoFarm or Cfg.Noclip) then return end
    local c = lp.Character
    if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") then p.CanCollide = false end
    end
end)

bind(lp.Idled, function()
    if not Cfg.AntiAFK then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new(0, 0))
    end)
end)

task.spawn(function() -- attack
    while B.run do
        task.wait(Cfg.AttackInterval)
        if Cfg.AutoFarm and alive(B.target) then
            local r = root()
            if r and (r.Position - B.target.HumanoidRootPart.Position).Magnitude <= Cfg.AttackRange then
                equipWeapon()
                pcall(function()
                    VirtualUser:CaptureController()
                    VirtualUser:Button1Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
                    VirtualUser:Button1Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
                end)
            end
        end
    end
end)

task.spawn(function() -- bring mobs
    while B.run do
        task.wait(0.25)
        local t = B.target
        if Cfg.AutoFarm and Cfg.Bring and alive(t) then
            pcall(function()
                if sethiddenproperty then sethiddenproperty(lp, "SimulationRadius", math.huge) end
            end)
            local tcf = t.HumanoidRootPart.CFrame
            for _, m in ipairs(workspace.Enemies:GetChildren()) do
                if m ~= t and m.Name == t.Name and alive(m)
                    and (m.HumanoidRootPart.Position - tcf.Position).Magnitude <= Cfg.BringRadius then
                    m.HumanoidRootPart.CFrame = tcf
                    m.HumanoidRootPart.CanCollide = false
                end
            end
        end
    end
end)

task.spawn(function() -- armament haki
    while B.run do
        task.wait(2)
        if Cfg.AutoFarm and Cfg.AutoHaki then
            local c, remote = lp.Character, commF()
            if c and remote and not c:FindFirstChild("HasBuso") then
                pcall(function() remote:InvokeServer("Buso") end)
            end
        end
    end
end)

local lastQuestCode, lastStartTry = nil, 0
local function ensureQuest(entry)
    local remote = commF()
    if not remote then
        setStatus("CommF_ remote not found")
        return
    end
    if lastQuestCode and lastQuestCode ~= entry.quest and questActive() then
        pcall(function() remote:InvokeServer("AbandonQuest") end)
        task.wait(0.5)
    end
    lastQuestCode = entry.quest
    if questActive() or os.clock() - lastStartTry < 4 then return end
    lastStartTry = os.clock()
    local giver = GIVER[entry.quest]
    if giver then
        setStatus("going to " .. entry.quest)
        B.target = nil
        travelTo(giver)
    end
    setStatus("starting " .. entry.quest)
    pcall(function() remote:InvokeServer("StartQuest", entry.quest, entry.idx) end)
    task.wait(0.6)
    if not questActive() and not giver then
        setStatus("quest not started: GIVER." .. entry.quest .. " unset, stand at the NPC")
    end
end

task.spawn(function() -- main farm loop
    while B.run do
        task.wait(0.15)
        if not Cfg.AutoFarm then
            B.target = nil
        else
            local level = playerLevel()
            local entry, note
            if Cfg.Method == "Quest" then
                if game.PlaceId ~= SEA1_PLACE then
                    note = "quest table is Sea 1 only, using Nearest"
                elseif not level then
                    note = "level unreadable, using Nearest"
                elseif level >= 700 then
                    note = "level 700+, using Nearest"
                else
                    entry = pickEntry(level)
                end
            end
            local mob
            if entry then
                ensureQuest(entry)
                mob = nearestMob(entry.mob, nil)
            else
                mob = nearestMob(nil, Cfg.NearestDist)
            end
            if mob then
                B.target = mob
                setStatus((entry and ("Quest: " .. entry.mob) or "Nearest: " .. mob.Name) .. (note and (" | " .. note) or ""))
                local t0 = os.clock()
                while B.run and Cfg.AutoFarm and alive(mob) and os.clock() - t0 < 25 do
                    task.wait(0.1)
                end
                B.target = nil
                cancelTween()
            else
                B.target = nil
                setStatus("no target in range" .. (note and (" | " .. note) or ""))
                task.wait(1)
            end
        end
    end
end)

-- stats
local function readPoints()
    local ok, v = pcall(function() return lp.Data.Points.Value end)
    return ok and v or nil
end

local function statsText()
    local lines = { "Points: " .. tostring(readPoints() or "?") }
    for _, s in ipairs(STATS) do
        local ok, v = pcall(function() return lp.Data.Stats[s].Level.Value end)
        table.insert(lines, s .. ": " .. tostring(ok and v or "?"))
    end
    return table.concat(lines, "\n")
end

task.spawn(function()
    while B.run do
        task.wait(0.6)
        if Cfg.AddStats then
            local pts, remote = readPoints(), commF()
            if pts and pts > 0 and remote then
                for _, s in ipairs(STATS) do
                    if Cfg["Stat_" .. s] and pts > 0 then
                        local n = math.min(pts, Cfg.StatPoints)
                        pcall(function() remote:InvokeServer("AddPoint", s, n) end)
                        pts = pts - n
                    end
                end
            end
        end
    end
end)

-- ------------------------------------------------------------------- UI
local parent
if gethui then
    local ok, h = pcall(gethui)
    if ok then parent = h end
end
parent = parent or game:GetService("CoreGui")

local gui = Instance.new("ScreenGui")
gui.Name = "BRODEE"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = parent

local espFolder = Instance.new("Folder")
espFolder.Name = "E"
espFolder.Parent = gui

local BG, PANEL, ROW = Color3.fromRGB(13, 14, 19), Color3.fromRGB(21, 23, 31), Color3.fromRGB(30, 33, 44)
local ACCENT, TEXT, DIM, OFFC = Color3.fromRGB(255, 106, 31), Color3.fromRGB(236, 236, 242), Color3.fromRGB(150, 155, 172), Color3.fromRGB(62, 66, 84)

local function new(class, props, par)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    if par then o.Parent = par end
    return o
end
local function corner(o, r) return new("UICorner", { CornerRadius = UDim.new(0, r or 6) }, o) end
local function stroke(o, col, th) return new("UIStroke", { Color = col, Thickness = th or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o) end

local cam = workspace.CurrentCamera or workspace:WaitForChild("Camera", 10)
local vp = cam and cam.ViewportSize or Vector2.new(800, 400)
if vp.X < 200 or vp.Y < 200 then vp = Vector2.new(800, 400) end
local MW = math.clamp(math.floor(vp.X * 0.62), 340, 480)
local MH = math.clamp(math.floor(vp.Y * 0.75), 230, 290)

local main = new("Frame", {
    Name = "Menu", Size = UDim2.fromOffset(MW, MH),
    Position = UDim2.fromOffset(math.floor((vp.X - MW) / 2), math.floor((vp.Y - MH) / 2)),
    BackgroundColor3 = BG, BorderSizePixel = 0, ClipsDescendants = true, Visible = false,
}, gui)
corner(main, 10)
stroke(main, ACCENT, 1.5)

local header = new("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = PANEL, BorderSizePixel = 0 }, main)
new("TextLabel", {
    Size = UDim2.fromOffset(110, 34), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1,
    Text = "BRODEE", TextColor3 = ACCENT, Font = Enum.Font.GothamBlack, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left,
}, header)
local searchBox = new("TextBox", {
    Size = UDim2.new(1, -190, 0, 22), Position = UDim2.fromOffset(100, 6), BackgroundColor3 = ROW,
    PlaceholderText = "Search...", PlaceholderColor3 = DIM, Text = "", TextColor3 = TEXT,
    Font = Enum.Font.Gotham, TextSize = 12, ClearTextOnFocus = false,
}, header)
corner(searchBox, 6)
local closeBtn = new("TextButton", {
    Size = UDim2.fromOffset(26, 22), Position = UDim2.new(1, -34, 0, 6), BackgroundColor3 = Color3.fromRGB(170, 50, 50),
    Text = "X", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = true,
}, header)
corner(closeBtn, 6)

local tabBar = new("ScrollingFrame", {
    Size = UDim2.new(1, -12, 0, 26), Position = UDim2.fromOffset(6, 38), BackgroundTransparency = 1, BorderSizePixel = 0,
    ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollingDirection = Enum.ScrollingDirection.X,
}, main)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)

local body = new("Frame", { Size = UDim2.new(1, -12, 1, -72), Position = UDim2.fromOffset(6, 68), BackgroundTransparency = 1 }, main)

local registry, tabs, controls = {}, {}, {}

local function register(row, text) table.insert(registry, { row = row, text = string.lower(text) }) end

bind(searchBox:GetPropertyChangedSignal("Text"), function()
    local q = string.lower(searchBox.Text)
    for _, e in ipairs(registry) do
        e.row.Visible = (q == "") or (string.find(e.text, q, 1, true) ~= nil)
    end
end)

local function makeColumn(page, left)
    local sf = new("ScrollingFrame", {
        Size = UDim2.new(0.5, -3, 1, 0), Position = left and UDim2.new() or UDim2.new(0.5, 3, 0, 0),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = ACCENT,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, page)
    new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
    new("UIPadding", { PaddingRight = UDim.new(0, 5) }, sf)
    return sf
end

local function addTab(name)
    local page = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, body)
    local btn = new("TextButton", {
        Size = UDim2.fromOffset(66, 24), BackgroundColor3 = ROW, Text = name, TextColor3 = DIM,
        Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = false,
    }, tabBar)
    corner(btn, 6)
    local tab = { page = page, btn = btn }
    table.insert(tabs, tab)
    btn.MouseButton1Click:Connect(function()
        for _, t in ipairs(tabs) do
            t.page.Visible = (t == tab)
            t.btn.BackgroundColor3 = (t == tab) and ACCENT or ROW
            t.btn.TextColor3 = (t == tab) and Color3.new(1, 1, 1) or DIM
        end
    end)
    return makeColumn(page, true), makeColumn(page, false)
end

local function selectTab(i)
    local t = tabs[i]
    if t then
        for _, o in ipairs(tabs) do
            o.page.Visible = (o == t)
            o.btn.BackgroundColor3 = (o == t) and ACCENT or ROW
            o.btn.TextColor3 = (o == t) and Color3.new(1, 1, 1) or DIM
        end
    end
end

local function section(col, title)
    local f = new("Frame", { Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = PANEL }, col)
    corner(f, 6)
    new("TextLabel", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = title, TextColor3 = ACCENT,
        Font = Enum.Font.GothamBold, TextSize = 12,
    }, f)
end

local function rowFrame(col, h)
    local row = new("Frame", { Size = UDim2.new(1, 0, 0, h or 30), BackgroundColor3 = ROW }, col)
    corner(row, 6)
    return row
end

local function rowLabel(row, text, widthOffset)
    return new("TextLabel", {
        Size = UDim2.new(1, widthOffset or -50, 1, 0), Position = UDim2.fromOffset(8, 0), BackgroundTransparency = 1,
        Text = text, TextColor3 = TEXT, Font = Enum.Font.Gotham, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)
end

local function toggle(col, text, key, cb)
    local row = rowFrame(col)
    rowLabel(row, text, -52)
    local sw = new("TextButton", {
        Size = UDim2.fromOffset(34, 16), Position = UDim2.new(1, -42, 0.5, -8), Text = "", AutoButtonColor = false, BackgroundColor3 = OFFC,
    }, row)
    corner(sw, 8)
    local knob = new("Frame", { Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = Color3.new(1, 1, 1) }, sw)
    corner(knob, 6)
    local function render()
        sw.BackgroundColor3 = Cfg[key] and ACCENT or OFFC
        knob.Position = Cfg[key] and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2)
    end
    local function set(v, silent)
        Cfg[key] = v
        render()
        if cb and not silent then task.spawn(cb, v) end
    end
    sw.MouseButton1Click:Connect(function() set(not Cfg[key]) end)
    register(row, text)
    render()
    controls[key] = { Set = set }
end

local function dropdown(col, text, key, options, cb)
    local getOpts = type(options) == "function" and options or function() return options end
    local row = rowFrame(col)
    rowLabel(row, text, -100)
    local btn = new("TextButton", {
        Size = UDim2.fromOffset(88, 22), Position = UDim2.new(1, -94, 0.5, -11), BackgroundColor3 = PANEL,
        Text = tostring(Cfg[key]), TextColor3 = ACCENT, Font = Enum.Font.GothamBold, TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)
    corner(btn, 5)
    btn.MouseButton1Click:Connect(function()
        local list = getOpts()
        local idx = 0
        for i, v in ipairs(list) do if v == Cfg[key] then idx = i end end
        Cfg[key] = list[(idx % #list) + 1]
        btn.Text = tostring(Cfg[key])
        if cb then task.spawn(cb, Cfg[key]) end
    end)
    register(row, text)
end

local function slider(col, text, key, min, max, step, cb)
    local row = rowFrame(col, 42)
    rowLabel(row, text, -70)
    local val = new("TextLabel", {
        Size = UDim2.fromOffset(56, 18), Position = UDim2.new(1, -62, 0, 4), BackgroundColor3 = PANEL, Text = tostring(Cfg[key]),
        TextColor3 = ACCENT, Font = Enum.Font.GothamBold, TextSize = 11,
    }, row)
    corner(val, 5)
    local bar = new("Frame", { Size = UDim2.new(1, -20, 0, 6), Position = UDim2.fromOffset(10, 30), BackgroundColor3 = OFFC }, row)
    corner(bar, 3)
    local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = ACCENT }, bar)
    corner(fill, 3)
    local hit = new("TextButton", { Size = UDim2.new(1, -10, 0, 22), Position = UDim2.fromOffset(5, 20), BackgroundTransparency = 1, Text = "" }, row)
    local function render()
        fill.Size = UDim2.fromScale(math.clamp((Cfg[key] - min) / (max - min), 0, 1), 1)
        val.Text = tostring(Cfg[key])
    end
    local dragging = false
    local function setFromX(x)
        local a = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
        local v = min + (max - min) * a
        v = math.floor(v / step + 0.5) * step
        Cfg[key] = math.clamp(v, min, max)
        render()
        if cb then cb(Cfg[key]) end
    end
    bind(hit.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            col.ScrollingEnabled = false
            setFromX(input.Position.X)
        end
    end)
    bind(UIS.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            setFromX(input.Position.X)
        end
    end)
    bind(UIS.InputEnded, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            col.ScrollingEnabled = true
        end
    end)
    register(row, text)
    render()
end

local function button(col, text, cb)
    local row = rowFrame(col)
    local b = new("TextButton", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = text, TextColor3 = TEXT,
        Font = Enum.Font.GothamBold, TextSize = 12,
    }, row)
    new("TextLabel", {
        Size = UDim2.fromOffset(16, 30), Position = UDim2.new(1, -20, 0, 0), BackgroundTransparency = 1,
        Text = ">", TextColor3 = ACCENT, Font = Enum.Font.GothamBold, TextSize = 14,
    }, row)
    b.MouseButton1Click:Connect(function() task.spawn(cb) end)
    register(row, text)
end

local function infoLabel(col, h, text)
    local row = rowFrame(col, h)
    local l = new("TextLabel", {
        Size = UDim2.new(1, -12, 1, -8), Position = UDim2.fromOffset(6, 4), BackgroundTransparency = 1, Text = text or "",
        TextColor3 = DIM, Font = Enum.Font.Gotham, TextSize = 11, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    }, row)
    return l
end

local function textbox(col, placeholder, key)
    local row = rowFrame(col)
    local tb = new("TextBox", {
        Size = UDim2.new(1, -12, 1, -8), Position = UDim2.fromOffset(6, 4), BackgroundColor3 = PANEL, Text = Cfg[key],
        PlaceholderText = placeholder, PlaceholderColor3 = DIM, TextColor3 = TEXT, Font = Enum.Font.Gotham, TextSize = 11, ClearTextOnFocus = false,
    }, row)
    corner(tb, 5)
    bind(tb:GetPropertyChangedSignal("Text"), function() Cfg[key] = tb.Text end)
    register(row, placeholder)
end

-- ------------------------------------------------------------------ ESP
local esp = { players = {}, fruits = {}, islands = {} }

local function mkTag(adornee, color, hlTarget)
    local bb = new("BillboardGui", { Adornee = adornee, AlwaysOnTop = true, Size = UDim2.fromOffset(140, 16), StudsOffset = Vector3.new(0, 3, 0) }, espFolder)
    local l = new("TextLabel", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextColor3 = color, TextStrokeTransparency = 0.4,
        Font = Enum.Font.GothamBold, TextSize = 12,
    }, bb)
    local hl
    if hlTarget then
        hl = new("Highlight", { Adornee = hlTarget, FillColor = color, OutlineColor = color, FillTransparency = 0.75 }, espFolder)
    end
    return { bb = bb, label = l, hl = hl }
end

local function killTag(t)
    pcall(function() t.bb:Destroy() end)
    if t.hl then pcall(function() t.hl:Destroy() end) end
end

local function syncESP(store, enabled, list)
    if not enabled then
        for k, t in pairs(store) do killTag(t) store[k] = nil end
        return
    end
    local seen = {}
    for _, it in ipairs(list) do
        seen[it.key] = true
        local t = store[it.key]
        if not t then
            t = mkTag(it.adornee, it.color, it.hl)
            store[it.key] = t
        end
        t.label.Text = it.text
    end
    for k, t in pairs(store) do
        if not seen[k] then killTag(t) store[k] = nil end
    end
end

local function collectPlayers()
    local out = {}
    for _, pl in ipairs(Players:GetPlayers()) do
        local c = pl.Character
        local hrp = c and c:FindFirstChild("HumanoidRootPart")
        if pl ~= lp and hrp then
            table.insert(out, { key = pl, adornee = hrp, hl = c, color = Color3.fromRGB(255, 80, 80), text = pl.Name .. " [" .. distTo(hrp.Position) .. "m]" })
        end
    end
    return out
end

local function collectFruits()
    local out = {}
    for _, c in ipairs(workspace:GetChildren()) do
        if c:IsA("Tool") and string.find(c.Name, "Fruit") and c:FindFirstChild("Handle") then
            table.insert(out, { key = c, adornee = c.Handle, hl = c, color = Color3.fromRGB(255, 200, 60), text = c.Name .. " [" .. distTo(c.Handle.Position) .. "m]" })
        end
    end
    return out
end

local function islandFolder()
    local wo = workspace:FindFirstChild("_WorldOrigin")
    return wo and wo:FindFirstChild("Locations")
end

local function collectIslands()
    local out = {}
    local f = islandFolder()
    if f then
        for _, c in ipairs(f:GetChildren()) do
            if c:IsA("BasePart") then
                table.insert(out, { key = c, adornee = c, color = Color3.fromRGB(90, 200, 255), text = c.Name .. " [" .. distTo(c.Position) .. "m]" })
            end
        end
    end
    return out
end

task.spawn(function()
    while B.run do
        task.wait(0.5)
        pcall(function()
            syncESP(esp.players, Cfg.ESPPlayers, Cfg.ESPPlayers and collectPlayers() or {})
            syncESP(esp.fruits, Cfg.ESPFruits, Cfg.ESPFruits and collectFruits() or {})
            syncESP(esp.islands, Cfg.ESPIslands, Cfg.ESPIslands and collectIslands() or {})
        end)
    end
end)

-- --------------------------------------------------------- server travel
local function rejoin()
    TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, lp)
end

local function serverHop()
    local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(game.PlaceId)
    local ok, res = pcall(function() return HttpService:JSONDecode(game:HttpGet(url)) end)
    if not ok or type(res) ~= "table" or type(res.data) ~= "table" then
        setStatus("server list request failed")
        return
    end
    for _, s in ipairs(res.data) do
        if s.id ~= game.JobId and s.playing < s.maxPlayers then
            TeleportService:TeleportToPlaceInstance(game.PlaceId, s.id, lp)
            return
        end
    end
    setStatus("no open server found")
end

local function islandNames()
    local out = {}
    local f = islandFolder()
    if f then
        for _, c in ipairs(f:GetChildren()) do
            if c:IsA("BasePart") then table.insert(out, c.Name) end
        end
    end
    table.sort(out)
    if #out == 0 then out = { "(none loaded)" } end
    return out
end

local function worldTravel(arg)
    local remote = commF()
    if not remote then
        setStatus("CommF_ remote not found")
        return
    end
    local ok = pcall(function() remote:InvokeServer(arg) end)
    setStatus(ok and ("sent " .. arg) or ("failed " .. arg))
end

-- ------------------------------------------------- launcher + dragging
local launcher = new("TextButton", {
    Name = "Launcher", Size = UDim2.fromOffset(46, 46), Position = UDim2.fromOffset(14, math.floor(vp.Y * 0.35)),
    BackgroundColor3 = ACCENT, Text = "B", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBlack,
    TextSize = 22, AutoButtonColor = false,
}, gui)
local launcherCorner = corner(launcher, 23)
stroke(launcher, Color3.new(1, 1, 1), 2)

local function makeDraggable(handle, target, onTap)
    local dragging, moved, startIn, startPos = false, false, nil, nil
    bind(handle.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, moved = true, false
            startIn, startPos = input.Position, target.Position
        end
    end)
    bind(UIS.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - startIn
            if d.Magnitude > 6 then moved = true end
            if moved then
                local v = workspace.CurrentCamera.ViewportSize
                local nx = math.clamp(startPos.X.Offset + d.X, 0, math.max(v.X - target.AbsoluteSize.X, 0))
                local ny = math.clamp(startPos.Y.Offset + d.Y, 0, math.max(v.Y - target.AbsoluteSize.Y, 0))
                target.Position = UDim2.fromOffset(nx, ny)
            end
        end
    end)
    bind(UIS.InputEnded, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            if not moved and onTap then onTap() end
        end
    end)
end

makeDraggable(launcher, launcher, function() main.Visible = not main.Visible end)
makeDraggable(header, main, nil)
closeBtn.MouseButton1Click:Connect(function() main.Visible = false end)


B.errors = {}
local function try(name, fn)
    local ok, err = pcall(fn)
    if not ok then
        table.insert(B.errors, name)
        warn("[BRODEE] " .. name .. " failed: " .. tostring(err))
    end
end

-- ----------------------------------------------------------------- tabs
local homePlayer, homeTele, statsLabel
local homeL, homeR = addTab("Home")
local farmL, farmR = addTab("Farm")
local plyL, plyR = addTab("Player")
local trvL, trvR = addTab("Travel")
local misL, misR = addTab("Misc")
local setL, setR = addTab("Settings")

-- Home
try("Home", function()
section(homeL, "Player")
homePlayer = infoLabel(homeL, 76, "")
section(homeL, "Telemetry")
homeTele = infoLabel(homeL, 64, "")
section(homeR, "Farm status")
B.statusLabel = infoLabel(homeR, 44, "idle")
section(homeR, "Quick")
button(homeR, "Stop Auto Farm", function()
    if controls.AutoFarm then controls.AutoFarm.Set(false) end
    cancelTween()
    setStatus("idle")
end)
section(homeR, "About")
infoLabel(homeR, 74, "BRODEE. Tap the B button to open or close this menu. Drag B or the title bar to move them. Quest mode covers Sea 1 below level 700; Nearest mode works in every sea.")
end)

-- Farm
try("Farm", function()
section(farmL, "Main Farm")
dropdown(farmL, "Weapon", "Weapon", { "Melee", "Sword", "Blox Fruit", "Gun" })
dropdown(farmL, "Farm Method", "Method", { "Quest", "Nearest" })
slider(farmL, "Nearest Distance", "NearestDist", 100, 3000, 50)
toggle(farmL, "Auto Farm", "AutoFarm", function(v)
    if not v then
        B.target = nil
        cancelTween()
        setStatus("idle")
    end
end)
toggle(farmL, "Auto Buso Haki", "AutoHaki")
section(farmR, "Farm Settings")
dropdown(farmR, "Tween Option", "TweenOption", { "Tween", "Lerp" })
slider(farmR, "Tween Speed", "Speed", 50, 350, 5)
slider(farmR, "Farm Distance", "Hover", 3, 30, 1)
toggle(farmR, "Bring Mobs", "Bring")
slider(farmR, "Bring Radius", "BringRadius", 50, 500, 10)
dropdown(farmR, "Pos Method", "PosMethod", { "Above", "Below", "Behind" })
end)

-- Player
try("Player", function()
section(plyL, "Player Stats")
statsLabel = infoLabel(plyL, 92, "")
slider(plyL, "Select Points", "StatPoints", 1, 100, 1)
for _, s in ipairs(STATS) do toggle(plyL, s, "Stat_" .. s) end
toggle(plyL, "Start Adding Stats", "AddStats")
section(plyR, "ESP Menu")
toggle(plyR, "Players ESP", "ESPPlayers")
toggle(plyR, "Fruits ESP", "ESPFruits")
toggle(plyR, "Islands ESP", "ESPIslands")
end)

-- Travel
try("Travel", function()
section(trvL, "World Travel")
button(trvL, "Teleport to World 1", function() worldTravel("TravelMain") end)
button(trvL, "Teleport to World 2", function() worldTravel("TravelDressrosa") end)
button(trvL, "Teleport to World 3", function() worldTravel("TravelZou") end)
section(trvL, "Island Travel")
dropdown(trvL, "Select Island", "Island", islandNames)
button(trvL, "Tween to Island", function()
    local f = islandFolder()
    local part = f and f:FindFirstChild(Cfg.Island)
    if not part then
        setStatus("pick an island first (list loads near it)")
        return
    end
    setStatus("traveling to " .. Cfg.Island)
    travelTo(CFrame.new(part.Position + Vector3.new(0, 60, 0)))
    setStatus("arrived " .. Cfg.Island)
end)
section(trvR, "Server Travel")
infoLabel(trvR, 40, "JobId: " .. tostring(game.JobId))
textbox(trvR, "Paste JobId here", "JobId")
button(trvR, "Join JobId", function()
    if Cfg.JobId == "" then
        setStatus("JobId box is empty")
        return
    end
    TeleportService:TeleportToPlaceInstance(game.PlaceId, Cfg.JobId, lp)
end)
button(trvR, "Copy Current JobId", function()
    if setclipboard then
        setclipboard(game.JobId)
        setStatus("JobId copied")
    else
        setStatus("setclipboard not available")
    end
end)
button(trvR, "Server Hop", serverHop)
button(trvR, "Rejoin", rejoin)
end)

-- Misc
try("Misc", function()
section(misL, "Utility")
toggle(misL, "Anti AFK", "AntiAFK")
toggle(misL, "No Clip", "Noclip")
local prevShadows = Lighting.GlobalShadows
toggle(misL, "FPS Boost", "FPSBoost", function(v)
    if v then Lighting.GlobalShadows = false else Lighting.GlobalShadows = prevShadows end
    pcall(function() settings().Rendering.QualityLevel = v and Enum.QualityLevel.Level01 or Enum.QualityLevel.Automatic end)
end)
section(misR, "Movement")
toggle(misR, "WalkSpeed", "WalkSpeedOn")
slider(misR, "WalkSpeed Value", "WalkSpeed", 16, 200, 2)
end)

-- Settings
try("Settings", function()
section(setL, "Interface")
slider(setL, "Menu Transparency", "UITransparency", 0, 60, 2, function(v) main.BackgroundTransparency = v / 100 end)
slider(setL, "Launcher Size", "LauncherSize", 36, 70, 2, function(v)
    launcher.Size = UDim2.fromOffset(v, v)
    launcherCorner.CornerRadius = UDim.new(0, v / 2)
end)
section(setR, "Script")
button(setR, "Unload BRODEE", function() B.Unload() end)
infoLabel(setR, 48, "Unload removes the menu, stops every loop and clears ESP.")
end)

selectTab(1)

-- --------------------------------------------------------- home refresh
local fps = 60
bind(RunService.RenderStepped, function(dt)
    if dt > 0 then fps = fps * 0.9 + (1 / dt) * 0.1 end
end)

task.spawn(function()
    while B.run do
        task.wait(0.5)
        pcall(function()
            if main.Visible then
                local ping = math.floor((lp:GetNetworkPing() or 0) * 1000)
                homePlayer.Text = ("Name: %s\nLevel: %s\nSea: %s\nPlaceId: %s"):format(
                    lp.Name, tostring(playerLevel() or "?"), SEA_NAMES[game.PlaceId] or "unknown", tostring(game.PlaceId))
                homeTele.Text = ("FPS: %d\nPing: %d ms\nUptime: %ds\nPlayers: %d/%d"):format(
                    math.floor(fps), ping, math.floor(os.clock() - B.started), #Players:GetPlayers(), Players.MaxPlayers)
                statsLabel.Text = statsText()
            end
        end)
    end
end)

-- ----------------------------------------------------------------- unload
function B.Unload()
    B.run = false
    Cfg.AutoFarm = false
    cancelTween()
    for _, t in pairs(esp.players) do killTag(t) end
    for _, t in pairs(esp.fruits) do killTag(t) end
    for _, t in pairs(esp.islands) do killTag(t) end
    for _, c in ipairs(B.conns) do pcall(function() c:Disconnect() end) end
    pcall(function() gui:Destroy() end)
    genv.BRODEE = nil
end

setStatus("ready. tap the B button" .. (#B.errors > 0 and (" | errors in: " .. table.concat(B.errors, ", ")) or ""))
print("[BRODEE] loaded" .. (#B.errors > 0 and (" with errors in: " .. table.concat(B.errors, ", ")) or ""))

--[[
    Giver positions (GIVER table): stand in front of the quest NPC, then run
      local p = game.Players.LocalPlayer.Character.HumanoidRootPart.Position
      print(("CFrame.new(%.2f, %.2f, %.2f)"):format(p.X, p.Y, p.Z))
    and paste the result into GIVER.<QuestCode>.
    Unload at runtime: getgenv().BRODEE.Unload()
]]
