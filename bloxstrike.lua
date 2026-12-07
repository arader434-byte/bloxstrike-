-- BloxStrike Hub: Aimbot + ESP + Visual (Luau / Roblox client).
-- Tabs: Aimbot / ESP / Visual / Binds.  loadstring(game:HttpGet("YOUR_URL"))()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

if _G.BloxStrikeHub_Unload then
    pcall(_G.BloxStrikeHub_Unload)
end

local FONT = Enum.Font.SourceSans
local FONT_BOLD = Enum.Font.SourceSansSemibold

local Theme = {
    Background = Color3.fromRGB(14, 16, 22),
    Surface = Color3.fromRGB(26, 30, 40),
    Track = Color3.fromRGB(46, 52, 66),
    Accent = Color3.fromRGB(0, 170, 255),
    Accent2 = Color3.fromRGB(120, 80, 255),
    Text = Color3.fromRGB(235, 240, 250),
    SubText = Color3.fromRGB(150, 160, 180),
    Border = Color3.fromRGB(40, 46, 60),
    DangerSurface = Color3.fromRGB(60, 28, 28),
    DangerText = Color3.fromRGB(230, 120, 120),
    Good = Color3.fromRGB(70, 210, 110),
}

local Settings = {
    -- Binds
    MenuBind = Enum.KeyCode.Insert,
    ZoomBind = Enum.KeyCode.Z,

    -- Aimbot
    AimEnabled = false,
    AimMode = "Hold",
    AimBind = Enum.KeyCode.E,
    AimHitbox = "Head",
    AimTeamCheck = true,
    AimWallCheck = true,
    AimTargetByDistance = false,
    ShowFOV = true,
    AimFOV = 70,
    AimMaxDistance = 800,
    AimSmoothness = 12,

    -- ESP
    BoxESP = false,
    NameESP = false,
    HealthESP = false,
    Chams = false,
    HealthChams = false,
    EspTeamCheck = true,
    DistanceLimit = true,
    ShowDistance = true,
    EspMaxDistance = 500,
    ChamsColor = Color3.fromRGB(255, 0, 0),
    BoxColor = Color3.fromRGB(255, 255, 255),

    -- Visual
    ZoomEnabled = false,
    ZoomFOV = 40,
    Crosshair = true,
}

local connections = {}
local activeDrag = nil
local layoutOrder = 0
local holding = false
local aimToggled = false
local bindTarget = nil
local bindRefreshers = {}
local refreshZoomToggle = nil
local forceAimUntil = 0
local savedFov = nil
local zoomApplied = false
local renderName = "BloxStrikeHub_Render"
local cache = {}

local function Connect(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(connections, connection)
    return connection
end

local function IsPointer(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
end

local function IsPointerMove(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
end

local function New(className, props, parent)
    local instance = Instance.new(className)
    for key, value in pairs(props) do
        instance[key] = value
    end
    instance.Parent = parent
    return instance
end

local function Round(parent, radius)
    return New("UICorner", {CornerRadius = UDim.new(0, radius)}, parent)
end

local function NextOrder()
    layoutOrder += 1
    return layoutOrder
end

local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local ScreenGui = New("ScreenGui", {
    Name = "BloxStrikeHub_UI",
    ResetOnSpawn = false,
}, PlayerGui)

local Overlay = New("ScreenGui", {
    Name = "BloxStrikeHub_Overlay",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
}, PlayerGui)

local ESPRoot = New("Folder", {
    Name = "BloxStrikeHub_ESP",
}, workspace)

local FovRing = New("Frame", {
    Name = "FovRing",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    BackgroundTransparency = 1,
    Visible = false,
}, Overlay)
New("UICorner", {CornerRadius = UDim.new(1, 0)}, FovRing)
New("UIStroke", {
    Thickness = 1.5,
    Color = Theme.Accent,
    Transparency = 0.3,
}, FovRing)

local Crosshair = New("Frame", {
    Name = "Crosshair",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(3, 3),
    BackgroundColor3 = Theme.Accent,
    BorderSizePixel = 0,
    Visible = true,
}, Overlay)
New("UICorner", {CornerRadius = UDim.new(1, 0)}, Crosshair)

----------------------------------------------------------------------
-- TEAM
----------------------------------------------------------------------

local WHITE = BrickColor.new("White")
local TEAM_NAMES = {"Team", "TeamName", "TeamId", "TeamID", "team", "teamName", "Faction", "FactionName", "Side"}

local function ScanTeam(inst)
    if not inst then
        return nil
    end
    for _, name in ipairs(TEAM_NAMES) do
        local value = inst:GetAttribute(name)
        if value ~= nil then
            return name .. "=" .. tostring(value)
        end
    end
    for _, name in ipairs(TEAM_NAMES) do
        local child = inst:FindFirstChild(name)
        if child and child:IsA("ValueBase") then
            return name .. "=" .. tostring(child.Value)
        end
    end
    return nil
end

local function TeamKey(player)
    if player.Team ~= nil then
        return "team:" .. player.Team.Name
    end
    local color = player.TeamColor
    if color and color ~= WHITE then
        return "color:" .. color.Name
    end
    return ScanTeam(player) or ScanTeam(player.Character)
end

local function TeamValue(player)
    return TeamKey(player)
end

local teamInfo = {
    time = -1,
    keys = {},
    informative = false,
}

local function RefreshTeamInfo()
    local keys = {}
    local distinct = {}
    local count = 0
    for _, player in ipairs(Players:GetPlayers()) do
        local key = TeamKey(player)
        keys[player] = key
        if key ~= nil and not distinct[key] then
            distinct[key] = true
            count += 1
        end
    end
    teamInfo.time = os.clock()
    teamInfo.keys = keys
    teamInfo.informative = count >= 2
end

local function GetTeamInfo()
    if os.clock() - teamInfo.time > 1 then
        RefreshTeamInfo()
    end
    return teamInfo
end

-- Team check only applies when the server actually has 2+ distinct team values.
-- In FFA/lobby-like games where everyone shares one team, it is ignored.
local function IsTeammate(player)
    if player == LocalPlayer then
        return false
    end
    local info = GetTeamInfo()
    if not info.informative then
        return false
    end
    local mine = info.keys[LocalPlayer]
    local theirs = info.keys[player]
    return mine ~= nil and mine == theirs
end

----------------------------------------------------------------------
-- AIMBOT
----------------------------------------------------------------------

local function IsEnemy(player)
    if not Settings.AimTeamCheck then
        return true
    end
    return not IsTeammate(player)
end

local function ResolveCharacter(player)
    local char = player.Character
    if char and char.Parent then
        return char
    end

    local folders = {
        workspace,
        workspace:FindFirstChild("Characters"),
        workspace:FindFirstChild("Players"),
        workspace:FindFirstChild("Entities"),
    }
    for _, folder in ipairs(folders) do
        if folder then
            local found = folder:FindFirstChild(player.Name)
            if found and found:IsA("Model") then
                return found
            end
        end
    end
    return nil
end

local function GetRoot(char)
    if not char then
        return nil
    end
    return char:FindFirstChild("HumanoidRootPart")
        or char.PrimaryPart
        or char:FindFirstChild("Head")
        or char:FindFirstChild("Torso")
        or char:FindFirstChild("UpperTorso")
        or char:FindFirstChildWhichIsA("BasePart")
end

local function GetHitPart(char, camPos)
    if not char then
        return nil
    end

    local mode = Settings.AimHitbox
    local names
    if mode == "Head" then
        names = {"Head", "UpperTorso", "Torso", "HumanoidRootPart"}
    elseif mode == "Body" then
        names = {"UpperTorso", "Torso", "HumanoidRootPart", "Head"}
    else
        names = {"Head", "UpperTorso", "Torso", "HumanoidRootPart"}
    end

    local best, bestDistance
    for _, partName in ipairs(names) do
        local part = char:FindFirstChild(partName)
        if part and part:IsA("BasePart") then
            if mode ~= "Nearest" then
                return part
            end
            local distance = (part.Position - camPos).Magnitude
            if bestDistance == nil or distance < bestDistance then
                best = part
                bestDistance = distance
            end
        end
    end
    return best or char:FindFirstChildWhichIsA("BasePart")
end

local function IsVisible(camera, origin, targetChar, targetPos)
    if not Settings.AimWallCheck then
        return true
    end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignore = {camera}
    if LocalPlayer.Character then
        table.insert(ignore, LocalPlayer.Character)
    end
    if targetChar then
        table.insert(ignore, targetChar)
    end
    params.FilterDescendantsInstances = ignore
    return workspace:Raycast(origin, targetPos - origin, params) == nil
end

local function FindTarget(camera)
    local camPos = camera.CFrame.Position
    local camLook = camera.CFrame.LookVector
    local maxAngle = math.rad(Settings.AimFOV) * 0.5
    local forced = os.clock() < forceAimUntil
    local best, bestScore = nil, math.huge

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and (forced or IsEnemy(player)) then
            local char = ResolveCharacter(player)
            if char then
                local hum = char:FindFirstChildOfClass("Humanoid")
                if not hum or hum.Health > 0 then
                    local part = GetHitPart(char, camPos)
                    if part then
                        local offset = part.Position - camPos
                        local distance = offset.Magnitude
                        if forced or (distance > 0.01 and distance <= Settings.AimMaxDistance) then
                            local angle = math.acos(math.clamp(camLook:Dot(offset.Unit), -1, 1))
                            if forced or (angle <= maxAngle and IsVisible(camera, camPos, char, part.Position)) then
                                local score = Settings.AimTargetByDistance and distance or angle
                                if score < bestScore then
                                    best, bestScore = part, score
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    return best
end

local function UpdateFovRing(camera)
    if not Settings.AimEnabled or not Settings.ShowFOV then
        FovRing.Visible = false
        return
    end
    local viewport = camera.ViewportSize
    local vfov = math.rad(camera.FieldOfView)
    local radius = (viewport.Y / 2) * (math.tan(math.rad(Settings.AimFOV) / 2) / math.tan(vfov / 2))
    local size = math.floor(radius * 2)
    FovRing.Size = UDim2.fromOffset(size, size)
    FovRing.Visible = true
end

----------------------------------------------------------------------
-- ESP
----------------------------------------------------------------------

local function DestroyEntry(player)
    local entry = cache[player]
    if entry then
        entry.folder:Destroy()
        cache[player] = nil
    end
end

local function CreateHighlight(entry)
    return New("Highlight", {
        Name = "Highlight",
        Adornee = entry.char,
        DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
        FillTransparency = 0.5,
        OutlineTransparency = 1,
        Enabled = false,
    }, entry.folder)
end

local function CreateCornerGui(entry)
    local gui = New("BillboardGui", {
        Name = "CornerGui",
        Adornee = entry.hrp,
        Size = UDim2.new(4, 0, 5.5, 0),
        AlwaysOnTop = true,
        Enabled = false,
    })

    local thickness, length = 2, 0.15
    for _, ax in ipairs({0, 1}) do
        for _, ay in ipairs({0, 1}) do
            local anchor = Vector2.new(ax, ay)
            local position = UDim2.new(ax, 0, ay, 0)
            New("Frame", {
                Position = position,
                AnchorPoint = anchor,
                Size = UDim2.new(length, 0, 0, thickness),
                BackgroundColor3 = Settings.BoxColor,
                BorderSizePixel = 0,
            }, gui)
            New("Frame", {
                Position = position,
                AnchorPoint = anchor,
                Size = UDim2.new(0, thickness, length, 0),
                BackgroundColor3 = Settings.BoxColor,
                BorderSizePixel = 0,
            }, gui)
        end
    end

    gui.Parent = entry.folder
    return gui
end

local function CreateNameGui(entry)
    local head = entry.char:FindFirstChild("Head") or entry.hrp
    local gui = New("BillboardGui", {
        Name = "NameGui",
        Adornee = head,
        Size = UDim2.new(0, 160, 0, 58),
        StudsOffset = Vector3.new(0, 5.5, 0),
        AlwaysOnTop = true,
        Enabled = false,
    })

    entry.nameLabel = New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 20),
        BackgroundTransparency = 1,
        Text = entry.player.Name,
        TextColor3 = Color3.new(1, 1, 1),
        Font = FONT_BOLD,
        TextSize = 15,
        TextStrokeTransparency = 0.5,
    }, gui)

    entry.distanceLabel = New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 14),
        Position = UDim2.new(0, 0, 0, 20),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = Theme.SubText,
        Font = FONT,
        TextSize = 12,
        TextStrokeTransparency = 0.5,
    }, gui)

    local barBack = New("Frame", {
        Size = UDim2.new(0.75, 0, 0, 5),
        Position = UDim2.new(0.125, 0, 0, 37),
        BackgroundColor3 = Color3.fromRGB(20, 20, 24),
        BorderSizePixel = 0,
        Visible = false,
    }, gui)
    Round(barBack, 2)

    entry.healthFill = New("Frame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = Theme.Good,
        BorderSizePixel = 0,
    }, barBack)
    Round(entry.healthFill, 2)

    entry.healthBar = barBack

    gui.Parent = entry.folder
    return gui
end

local function ResolveEntry(player)
    local char = ResolveCharacter(player)
    if not char then
        DestroyEntry(player)
        return nil
    end

    local root = GetRoot(char)
    if not root then
        DestroyEntry(player)
        return nil
    end

    local entry = cache[player]
    if entry and entry.char == char and entry.hrp and entry.hrp.Parent then
        return entry
    end

    DestroyEntry(player)

    local hum = char:FindFirstChildOfClass("Humanoid")

    entry = {
        player = player,
        char = char,
        hum = hum,
        hrp = root,
        folder = New("Folder", {Name = "ESP_" .. player.Name}, ESPRoot),
        shown = false,
    }
    cache[player] = entry
    return entry
end

local function HideEntry(entry)
    if not entry.shown then
        return
    end
    entry.shown = false
    if entry.highlight then entry.highlight.Enabled = false end
    if entry.cornerGui then entry.cornerGui.Enabled = false end
    if entry.nameGui then entry.nameGui.Enabled = false end
end

local function SetFeature(entry, field, enabled, create)
    local object = entry[field]
    if enabled then
        if not object then
            object = create(entry)
            entry[field] = object
        end
        object.Enabled = true
    elseif object then
        object.Enabled = false
    end
    return object
end

local function UpdatePlayer(player, origin, maxDistanceSquared, myPos)
    if Settings.EspTeamCheck and IsTeammate(player) then
        local cached = cache[player]
        if cached then
            HideEntry(cached)
        end
        return
    end

    local entry = ResolveEntry(player)
    if not entry then
        return
    end

    if entry.hum and entry.hum.Health <= 0 then
        HideEntry(entry)
        return
    end

    if origin then
        local offset = entry.hrp.Position - origin
        if offset:Dot(offset) > maxDistanceSquared then
            HideEntry(entry)
            return
        end
    end

    entry.shown = true

    local highlight = SetFeature(entry, "highlight", Settings.Chams, CreateHighlight)
    if highlight and Settings.Chams then
        local color = Settings.ChamsColor
        if Settings.HealthChams and entry.hum then
            local maxHealth = entry.hum.MaxHealth
            local ratio = maxHealth > 0 and math.clamp(entry.hum.Health / maxHealth, 0, 1) or 1
            color = Color3.fromHSV(ratio * 0.35, 1, 1)
        end
        if entry.color ~= color then
            entry.color = color
            highlight.FillColor = color
        end
    end

    SetFeature(entry, "cornerGui", Settings.BoxESP, CreateCornerGui)

    local nameGui = SetFeature(entry, "nameGui", Settings.NameESP or Settings.ShowDistance or Settings.HealthESP, CreateNameGui)
    if nameGui then
        entry.nameLabel.Visible = Settings.NameESP
        entry.distanceLabel.Visible = Settings.ShowDistance
        entry.healthBar.Visible = Settings.HealthESP and entry.hum ~= nil

        if Settings.ShowDistance and myPos then
            local distance = (entry.hrp.Position - myPos).Magnitude
            entry.distanceLabel.Text = string.format("%d m", math.floor(distance))
        end

        if Settings.HealthESP and entry.hum then
            local maxHealth = entry.hum.MaxHealth
            local ratio = maxHealth > 0 and math.clamp(entry.hum.Health / maxHealth, 0, 1) or 0
            entry.healthFill.Size = UDim2.new(ratio, 0, 1, 0)
            entry.healthFill.BackgroundColor3 = Color3.fromHSV(ratio * 0.35, 1, 1)
        end
    end
end

----------------------------------------------------------------------
-- DEBUG
----------------------------------------------------------------------

local function DescribeInstance(inst)
    if not inst then
        return "nil"
    end
    local ok, name = pcall(function()
        return inst:GetFullName()
    end)
    return ok and name or inst.Name
end

local function AddAttributes(lines, inst)
    if not inst then
        return
    end
    local ok, attrs = pcall(function()
        return inst:GetAttributes()
    end)
    if ok and attrs then
        for name, value in pairs(attrs) do
            table.insert(lines, "    @" .. name .. " = " .. tostring(value))
        end
    end
end

local function DebugReport()
    local lines = {}
    local function add(...)
        local parts = {}
        for i = 1, select("#", ...) do
            parts[i] = tostring((select(i, ...)))
        end
        table.insert(lines, table.concat(parts, " "))
    end

    add("=== BLOXSTRIKE DEBUG ===")
    add("time", os.time())
    add("local", LocalPlayer.Name, LocalPlayer.UserId)
    add("team", tostring(LocalPlayer.Team), "color", tostring(LocalPlayer.TeamColor))
    add("character", DescribeInstance(LocalPlayer.Character))

    local myChar = LocalPlayer.Character
    if myChar then
        add("character children:")
        for _, child in ipairs(myChar:GetChildren()) do
            add("  ", child.ClassName, child.Name)
        end
        AddAttributes(lines, myChar)
        local hum = myChar:FindFirstChildOfClass("Humanoid")
        add("humanoid:", hum and tostring(hum.Health) or "nil")
        add("root:", DescribeInstance(GetRoot(myChar)))
    end

    local camera = workspace.CurrentCamera
    add("camera:", camera and tostring(camera.CameraType) or "nil",
        "subject:", DescribeInstance(camera and camera.CameraSubject),
        "fov:", camera and tostring(camera.FieldOfView) or "nil")

    add("players:")
    for _, player in ipairs(Players:GetPlayers()) do
        local char = ResolveCharacter(player)
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        add("  ", player.Name,
            "| char:", DescribeInstance(char),
            "| hum:", hum and tostring(math.floor(hum.Health)) or "nil",
            "| root:", DescribeInstance(char and GetRoot(char)),
            "| team:", tostring(player.Team),
            "| color:", tostring(player.TeamColor),
            "| key:", tostring(TeamValue(player)))
        AddAttributes(lines, player)
        if char then
            AddAttributes(lines, char)
        end
    end

    add("workspace humanoid models:")
    local ok, descendants = pcall(function()
        return workspace:GetDescendants()
    end)
    if ok and descendants then
        for _, inst in ipairs(descendants) do
            if inst:IsA("Model") and inst:FindFirstChildOfClass("Humanoid") then
                add("  ", DescribeInstance(inst))
            end
        end
    end
    add("=== END ===")

    local report = table.concat(lines, "\n")
    print(report)

    pcall(function()
        if writefile then
            writefile("bloxstrike_debug.txt", report)
            print("[BloxStrike] report saved to bloxstrike_debug.txt")
        end
    end)
    pcall(function()
        if setclipboard then
            setclipboard(report)
            print("[BloxStrike] report copied to clipboard")
        end
    end)
end

local function DebugAim()
    local camera = workspace.CurrentCamera
    if not camera then
        print("[BloxStrike] no camera")
        return
    end

    local camPos = camera.CFrame.Position
    local camLook = camera.CFrame.LookVector
    local maxAngle = math.rad(Settings.AimFOV) * 0.5
    local info = GetTeamInfo()

    print("=== BLOXSTRIKE AIM DEBUG ===")
    print(string.format("camera fov=%.1f pos=(%.1f, %.1f, %.1f)", camera.FieldOfView,
        camPos.X, camPos.Y, camPos.Z))
    print(string.format("settings: teamCheck=%s wallCheck=%s hitbox=%s fov=%d maxDist=%d byDistance=%s",
        tostring(Settings.AimTeamCheck), tostring(Settings.AimWallCheck), tostring(Settings.AimHitbox),
        Settings.AimFOV, Settings.AimMaxDistance, tostring(Settings.AimTargetByDistance)))
    print("teamInfo informative=" .. tostring(info.informative)
        .. " mine=" .. tostring(info.keys[LocalPlayer]))

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local char = ResolveCharacter(player)
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local part = char and GetHitPart(char, camPos)
            local line = string.format("%s | char=%s hum=%s enemy=%s",
                player.Name,
                char and "yes" or "NO",
                hum and tostring(math.floor(hum.Health)) or "nil",
                tostring(IsEnemy(player)))
            if part then
                local offset = part.Position - camPos
                local distance = offset.Magnitude
                local angle = distance > 0.01 and math.deg(math.acos(math.clamp(camLook:Dot(offset.Unit), -1, 1))) or 999
                local visible = distance > 0.01 and IsVisible(camera, camPos, char, part.Position)
                line = line .. string.format(" | part=%s dist=%.1f angle=%.1f vis=%s inFov=%s",
                    part.Name, distance, angle, tostring(visible), tostring(angle <= math.deg(maxAngle)))
            else
                line = line .. " | part=NONE"
            end
            print(line)
        end
    end

    local target = FindTarget(camera)
    print("FindTarget -> " .. (target and (target:GetFullName() .. " @ " .. tostring(target.Position)) or "nil"))
    print("=== END ===")
end

----------------------------------------------------------------------
-- UNLOAD
----------------------------------------------------------------------

local function Unload()
    for _, connection in ipairs(connections) do
        connection:Disconnect()
    end
    table.clear(connections)

    pcall(function()
        RunService:UnbindFromRenderStep(renderName)
    end)
    pcall(function()
        RunService:UnbindFromRenderStep(renderName .. "_Cross")
    end)

    if zoomApplied and savedFov then
        local camera = workspace.CurrentCamera
        if camera then
            camera.FieldOfView = savedFov
        end
    end

    for player in pairs(cache) do
        DestroyEntry(player)
    end

    ScreenGui:Destroy()
    Overlay:Destroy()
    ESPRoot:Destroy()
    _G.BloxStrikeHub_Unload = nil
end
_G.BloxStrikeHub_Unload = Unload

----------------------------------------------------------------------
-- LOOPS
----------------------------------------------------------------------

RunService:BindToRenderStep(renderName, Enum.RenderPriority.Camera.Value + 1, function(dt)
    local camera = workspace.CurrentCamera
    if not camera then
        return
    end

    if Settings.ZoomEnabled then
        if not zoomApplied then
            savedFov = camera.FieldOfView
            zoomApplied = true
        end
        camera.FieldOfView = Settings.ZoomFOV
    elseif zoomApplied then
        camera.FieldOfView = savedFov or 70
        zoomApplied = false
    end

    UpdateFovRing(camera)

    local forced = os.clock() < forceAimUntil

    if not forced then
        if not Settings.AimEnabled then
            return
        end

        local active = Settings.AimMode == "Always"
            or (Settings.AimMode == "Hold" and holding)
            or (Settings.AimMode == "Toggle" and aimToggled)
        if not active then
            return
        end
    end

    local target = FindTarget(camera)
    if not target then
        return
    end

    local desired = CFrame.lookAt(camera.CFrame.Position, target.Position)
    local alpha = 1 - math.exp(-Settings.AimSmoothness * dt)
    camera.CFrame = camera.CFrame:Lerp(desired, alpha)
end)

local UPDATE_INTERVAL = 0.1
local accumulator = 0
local idle = true

Connect(RunService.Heartbeat, function(deltaTime)
    accumulator += deltaTime
    if accumulator < UPDATE_INTERVAL then
        return
    end
    accumulator = 0

    Crosshair.Visible = Settings.Crosshair

    if not (Settings.BoxESP or Settings.NameESP or Settings.Chams or Settings.ShowDistance or Settings.HealthESP) then
        if not idle then
            for _, entry in pairs(cache) do
                HideEntry(entry)
            end
            idle = true
        end
        return
    end
    idle = false

    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    local camera = workspace.CurrentCamera
    local myPos = (myRoot and myRoot.Position) or (camera and camera.CFrame.Position)
    local origin = Settings.DistanceLimit and myPos or nil
    local maxDistanceSquared = Settings.EspMaxDistance * Settings.EspMaxDistance

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            UpdatePlayer(player, origin, maxDistanceSquared, myPos)
        end
    end
end)

Connect(Players.PlayerRemoving, DestroyEntry)

----------------------------------------------------------------------
-- GUI
----------------------------------------------------------------------

local MainFrame = New("Frame", {
    Size = UDim2.new(0, 640, 0, 440),
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    BackgroundColor3 = Theme.Background,
    BorderSizePixel = 0,
    Active = true,
    ClipsDescendants = true,
}, ScreenGui)
Round(MainFrame, 16)
New("UIStroke", {
    Color = Theme.Border,
    Thickness = 1,
    Transparency = 0.1,
}, MainFrame)
New("UIGradient", {
    Rotation = 90,
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 26, 36)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 12, 18)),
    }),
}, MainFrame)

local TopGlow = New("Frame", {
    Size = UDim2.new(1, 0, 0, 2),
    BackgroundColor3 = Theme.Accent,
    BorderSizePixel = 0,
}, MainFrame)
New("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Theme.Accent),
        ColorSequenceKeypoint.new(1, Theme.Accent2),
    }),
}, TopGlow)

local Header = New("Frame", {
    Size = UDim2.new(1, 0, 0, 68),
    BackgroundTransparency = 1,
}, MainFrame)

local Logo = New("Frame", {
    Size = UDim2.new(0, 36, 0, 36),
    Position = UDim2.new(0, 18, 0.5, 0),
    AnchorPoint = Vector2.new(0, 0.5),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Active = true,
}, Header)
Round(Logo, 10)
local LogoFill = New("Frame", {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundColor3 = Theme.Accent,
    BorderSizePixel = 0,
}, Logo)
Round(LogoFill, 10)
New("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Theme.Accent),
        ColorSequenceKeypoint.new(1, Theme.Accent2),
    }),
    Rotation = 45,
}, LogoFill)
New("TextLabel", {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
    Text = "B",
    TextColor3 = Color3.new(1, 1, 1),
    Font = FONT_BOLD,
    TextSize = 20,
}, Logo)

local HeaderTitle = New("TextLabel", {
    Size = UDim2.new(0, 340, 0, 24),
    Position = UDim2.new(0, 64, 0, 12),
    BackgroundTransparency = 1,
    Text = "BLOXSTRIKE HUB",
    TextColor3 = Theme.Text,
    Font = FONT_BOLD,
    TextSize = 20,
    TextXAlignment = Enum.TextXAlignment.Left,
    Active = true,
}, Header)

New("TextLabel", {
    Size = UDim2.new(0, 340, 0, 14),
    Position = UDim2.new(0, 64, 0, 38),
    BackgroundTransparency = 1,
    Text = "Aimbot  •  ESP  •  Visual  •  Binds",
    TextColor3 = Theme.SubText,
    Font = FONT,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Header)

local Status = New("Frame", {
    Size = UDim2.new(0, 74, 0, 22),
    Position = UDim2.new(1, -56, 0.5, 0),
    AnchorPoint = Vector2.new(1, 0.5),
    BackgroundColor3 = Theme.Surface,
    BorderSizePixel = 0,
}, Header)
Round(Status, 11)
New("UIStroke", {
    Color = Theme.Border,
    Thickness = 1,
    Transparency = 0.4,
}, Status)
local statusDot = New("Frame", {
    Size = UDim2.new(0, 6, 0, 6),
    Position = UDim2.new(0, 11, 0.5, 0),
    AnchorPoint = Vector2.new(0, 0.5),
    BackgroundColor3 = Theme.Good,
    BorderSizePixel = 0,
}, Status)
Round(statusDot, 3)
New("TextLabel", {
    Size = UDim2.new(1, -22, 1, 0),
    Position = UDim2.new(0, 22, 0, 0),
    BackgroundTransparency = 1,
    Text = "LOADED",
    TextColor3 = Theme.SubText,
    Font = FONT_BOLD,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Status)

local closeButton = New("TextButton", {
    Size = UDim2.new(0, 28, 0, 28),
    Position = UDim2.new(1, -18, 0.5, 0),
    AnchorPoint = Vector2.new(1, 0.5),
    BackgroundColor3 = Theme.Surface,
    AutoButtonColor = false,
    Text = "×",
    TextColor3 = Theme.SubText,
    Font = FONT_BOLD,
    TextSize = 18,
}, Header)
Round(closeButton, 9)
New("UIStroke", {
    Color = Theme.Border,
    Thickness = 1,
    Transparency = 0.4,
}, closeButton)
closeButton.MouseEnter:Connect(function()
    closeButton.BackgroundColor3 = Color3.fromRGB(60, 30, 36)
    closeButton.TextColor3 = Theme.DangerText
end)
closeButton.MouseLeave:Connect(function()
    closeButton.BackgroundColor3 = Theme.Surface
    closeButton.TextColor3 = Theme.SubText
end)
closeButton.MouseButton1Click:Connect(function()
    MainFrame.Visible = false
end)

New("Frame", {
    Size = UDim2.new(1, 0, 0, 1),
    Position = UDim2.new(0, 0, 0, 68),
    BackgroundColor3 = Theme.Border,
    BorderSizePixel = 0,
}, MainFrame)

local Body = New("Frame", {
    Size = UDim2.new(1, 0, 1, -68),
    Position = UDim2.new(0, 0, 0, 68),
    BackgroundTransparency = 1,
}, MainFrame)

local Sidebar = New("Frame", {
    Size = UDim2.new(0, 168, 1, 0),
    BackgroundColor3 = Color3.fromRGB(14, 17, 24),
    BackgroundTransparency = 0.3,
    BorderSizePixel = 0,
}, Body)
New("Frame", {
    Size = UDim2.new(0, 1, 1, 0),
    Position = UDim2.new(1, -1, 0, 0),
    BackgroundColor3 = Theme.Border,
    BorderSizePixel = 0,
}, Sidebar)
New("UIPadding", {
    PaddingTop = UDim.new(0, 14),
    PaddingBottom = UDim.new(0, 12),
    PaddingLeft = UDim.new(0, 12),
    PaddingRight = UDim.new(0, 12),
}, Sidebar)

local Nav = New("Frame", {
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
}, Sidebar)
New("UIListLayout", {
    SortOrder = Enum.SortOrder.LayoutOrder,
    Padding = UDim.new(0, 6),
}, Nav)

local SidebarBottom = New("Frame", {
    Size = UDim2.new(1, 0, 0, 64),
    Position = UDim2.new(0, 0, 1, 0),
    AnchorPoint = Vector2.new(0, 1),
    BackgroundTransparency = 1,
}, Sidebar)

local Content = New("Frame", {
    Size = UDim2.new(1, -168, 1, 0),
    Position = UDim2.new(0, 168, 0, 0),
    BackgroundTransparency = 1,
}, Body)
New("UIPadding", {
    PaddingTop = UDim.new(0, 14),
    PaddingBottom = UDim.new(0, 14),
    PaddingLeft = UDim.new(0, 14),
    PaddingRight = UDim.new(0, 14),
}, Content)

local Pages = {}
local TabButtons = {}

local function SelectTab(index)
    for i, page in ipairs(Pages) do
        page.Visible = (i == index)
    end
    for i, entry in ipairs(TabButtons) do
        local active = (i == index)
        entry.active = active
        entry.button.BackgroundTransparency = active and 0 or 1
        entry.button.BackgroundColor3 = active and Color3.fromRGB(34, 42, 60) or Theme.Surface
        entry.indicator.Visible = active
        entry.label.TextColor3 = active and Color3.new(1, 1, 1) or Theme.SubText
    end
end

local function CreatePage()
    local page = New("ScrollingFrame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Theme.Track,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        Visible = false,
        LayoutOrder = NextOrder(),
    }, Content)
    New("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 8),
    }, page)
    New("UIPadding", {
        PaddingRight = UDim.new(0, 6),
        PaddingBottom = UDim.new(0, 4),
    }, page)
    table.insert(Pages, page)
    return page
end

local function CreateTab(name, index)
    local button = New("TextButton", {
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundColor3 = Theme.Surface,
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = index,
    }, Nav)
    Round(button, 9)

    local indicator = New("Frame", {
        Size = UDim2.new(0, 3, 0, 18),
        Position = UDim2.new(0, 0, 0.5, 0),
        AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0,
        Visible = false,
    }, button)
    Round(indicator, 2)

    local label = New("TextLabel", {
        Size = UDim2.new(1, -22, 1, 0),
        Position = UDim2.new(0, 16, 0, 0),
        BackgroundTransparency = 1,
        Text = name,
        TextColor3 = Theme.SubText,
        Font = FONT_BOLD,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, button)

    local entry = {
        button = button,
        indicator = indicator,
        label = label,
        active = false,
    }

    button.MouseButton1Click:Connect(function()
        SelectTab(index)
    end)
    button.MouseEnter:Connect(function()
        if not entry.active then
            button.BackgroundTransparency = 0.55
        end
    end)
    button.MouseLeave:Connect(function()
        if not entry.active then
            button.BackgroundTransparency = 1
        end
    end)

    table.insert(TabButtons, entry)
end

local function CreateSection(parent, name)
    local section = New("Frame", {
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundTransparency = 1,
        LayoutOrder = NextOrder(),
    }, parent)
    local bar = New("Frame", {
        Size = UDim2.new(0, 3, 0, 14),
        Position = UDim2.new(0, 0, 0.5, 0),
        AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0,
    }, section)
    Round(bar, 2)
    New("TextLabel", {
        Size = UDim2.new(1, -12, 1, 0),
        Position = UDim2.new(0, 12, 0, 0),
        BackgroundTransparency = 1,
        Text = name,
        TextColor3 = Color3.fromRGB(195, 205, 225),
        Font = FONT_BOLD,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    }, section)
end

local function CreateToggle(parent, name, key, onChange)
    local button = New("TextButton", {
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundColor3 = Theme.Surface,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = NextOrder(),
    }, parent)
    Round(button, 10)
    local stroke = New("UIStroke", {
        Color = Theme.Border,
        Thickness = 1,
        Transparency = 0.5,
    }, button)

    New("TextLabel", {
        Size = UDim2.new(1, -80, 1, 0),
        Position = UDim2.new(0, 14, 0, 0),
        BackgroundTransparency = 1,
        Text = name,
        TextColor3 = Theme.Text,
        Font = FONT,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, button)

    local track = New("Frame", {
        Size = UDim2.new(0, 44, 0, 22),
        Position = UDim2.new(1, -12, 0.5, 0),
        AnchorPoint = Vector2.new(1, 0.5),
        BackgroundColor3 = Theme.Track,
        BorderSizePixel = 0,
    }, button)
    Round(track, 11)

    local knob = New("Frame", {
        Size = UDim2.new(0, 18, 0, 18),
        Position = UDim2.new(0, 11, 0.5, 0),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = Color3.fromRGB(215, 220, 230),
        BorderSizePixel = 0,
    }, track)
    Round(knob, 9)

    local function Refresh()
        local enabled = Settings[key]
        track.BackgroundColor3 = enabled and Theme.Accent or Theme.Track
        knob.Position = enabled and UDim2.new(1, -11, 0.5, 0) or UDim2.new(0, 11, 0.5, 0)
    end
    Refresh()

    button.MouseEnter:Connect(function()
        stroke.Transparency = 0.2
    end)
    button.MouseLeave:Connect(function()
        stroke.Transparency = 0.5
    end)

    button.MouseButton1Click:Connect(function()
        Settings[key] = not Settings[key]
        Refresh()
        if onChange then
            onChange(Settings[key])
        end
    end)

    return Refresh
end

local function CreateButton(parent, text, onClick)
    local button = New("TextButton", {
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundColor3 = Theme.Surface,
        AutoButtonColor = false,
        Font = FONT_BOLD,
        TextSize = 13,
        TextColor3 = Theme.Text,
        Text = text,
        TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = NextOrder(),
    }, parent)
    Round(button, 10)
    New("UIPadding", {
        PaddingLeft = UDim.new(0, 14),
        PaddingRight = UDim.new(0, 14),
    }, button)
    local stroke = New("UIStroke", {
        Color = Theme.Border,
        Thickness = 1,
        Transparency = 0.5,
    }, button)

    button.MouseEnter:Connect(function()
        button.BackgroundColor3 = Color3.fromRGB(36, 42, 56)
        stroke.Transparency = 0.25
    end)
    button.MouseLeave:Connect(function()
        button.BackgroundColor3 = Theme.Surface
        stroke.Transparency = 0.5
    end)

    button.MouseButton1Click:Connect(onClick)
    return button
end

local function BindName(bind)
    local text = tostring(bind)
    return text:match("([%w]+)$") or text
end

local function CreateBindButton(parent, label, key)
    local button = New("TextButton", {
        Size = UDim2.new(1, 0, 0, 40),
        BackgroundColor3 = Theme.Surface,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = NextOrder(),
    }, parent)
    Round(button, 10)
    local stroke = New("UIStroke", {
        Color = Theme.Border,
        Thickness = 1,
        Transparency = 0.5,
    }, button)

    New("TextLabel", {
        Size = UDim2.new(1, -110, 1, 0),
        Position = UDim2.new(0, 14, 0, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = Theme.Text,
        Font = FONT,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, button)

    local badge = New("TextLabel", {
        Size = UDim2.new(0, 0, 0, 24),
        Position = UDim2.new(1, -12, 0.5, 0),
        AnchorPoint = Vector2.new(1, 0.5),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Theme.Track,
        BorderSizePixel = 0,
        Text = BindName(Settings[key]),
        TextColor3 = Theme.Text,
        Font = FONT_BOLD,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, button)
    Round(badge, 6)
    New("UIPadding", {
        PaddingLeft = UDim.new(0, 9),
        PaddingRight = UDim.new(0, 9),
    }, badge)

    local function Refresh()
        badge.Text = BindName(Settings[key])
    end
    table.insert(bindRefreshers, Refresh)

    button.MouseEnter:Connect(function()
        stroke.Transparency = 0.2
    end)
    button.MouseLeave:Connect(function()
        stroke.Transparency = 0.5
    end)

    button.MouseButton1Click:Connect(function()
        bindTarget = key
        badge.Text = "..."
    end)

    return button
end

local function CreateStateButton(parent, label, key)
    local button = New("TextButton", {
        Size = UDim2.new(1, 0, 0, 44),
        BackgroundColor3 = Theme.Surface,
        AutoButtonColor = false,
        Text = "",
        LayoutOrder = NextOrder(),
    }, parent)
    Round(button, 10)
    local stroke = New("UIStroke", {
        Color = Theme.Border,
        Thickness = 1,
        Transparency = 0.4,
    }, button)

    local gradientFill = New("Frame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0,
        Visible = false,
    }, button)
    Round(gradientFill, 10)
    New("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Theme.Accent),
            ColorSequenceKeypoint.new(1, Theme.Accent2),
        }),
        Rotation = 25,
    }, gradientFill)

    local text = New("TextLabel", {
        Size = UDim2.new(1, -24, 1, 0),
        Position = UDim2.new(0, 14, 0, 0),
        BackgroundTransparency = 1,
        Font = FONT_BOLD,
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "",
    }, button)

    local function Refresh()
        local enabled = Settings[key]
        gradientFill.Visible = enabled
        button.BackgroundColor3 = enabled and Theme.Accent or Theme.Surface
        stroke.Color = enabled and Theme.Accent or Theme.Border
        text.TextColor3 = enabled and Color3.new(1, 1, 1) or Theme.Text
        text.Text = label .. "   ·   " .. (enabled and "ENABLED" or "DISABLED")
    end
    Refresh()

    button.MouseButton1Click:Connect(function()
        Settings[key] = not Settings[key]
        Refresh()
    end)

    return Refresh
end

local function CreateSlider(parent, name, accent, min, max, step, initial, onChange, format)
    format = format or tostring

    local row = New("Frame", {
        Size = UDim2.new(1, 0, 0, 58),
        BackgroundColor3 = Theme.Surface,
        BorderSizePixel = 0,
        LayoutOrder = NextOrder(),
    }, parent)
    Round(row, 10)
    New("UIStroke", {
        Color = Theme.Border,
        Thickness = 1,
        Transparency = 0.55,
    }, row)

    New("TextLabel", {
        Size = UDim2.new(0.6, 0, 0, 18),
        Position = UDim2.new(0, 14, 0, 9),
        BackgroundTransparency = 1,
        Text = name,
        TextColor3 = Theme.Text,
        Font = FONT,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    local valueLabel = New("TextLabel", {
        Size = UDim2.new(0.4, 0, 0, 18),
        Position = UDim2.new(0.6, -14, 0, 9),
        BackgroundTransparency = 1,
        TextColor3 = Theme.Accent,
        Font = FONT_BOLD,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, row)

    local track = New("Frame", {
        Size = UDim2.new(1, -28, 0, 6),
        Position = UDim2.new(0, 14, 0, 38),
        BackgroundColor3 = Theme.Track,
        BorderSizePixel = 0,
    }, row)
    Round(track, 3)

    local fill = New("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = accent,
        BorderSizePixel = 0,
    }, track)
    Round(fill, 3)
    New("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, accent),
            ColorSequenceKeypoint.new(1, Theme.Accent2),
        }),
    }, fill)

    local thumb = New("Frame", {
        Size = UDim2.new(0, 14, 0, 14),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
    }, track)
    Round(thumb, 7)
    New("UIStroke", {
        Color = accent,
        Thickness = 2,
        Transparency = 0,
    }, thumb)

    local hit = New("TextButton", {
        Size = UDim2.new(1, -16, 0, 28),
        Position = UDim2.new(0, 8, 0, 28),
        BackgroundTransparency = 1,
        Text = "",
    }, row)

    local value = initial

    local function Apply(newValue)
        value = newValue
        local percent = (value - min) / (max - min)
        fill.Size = UDim2.new(percent, 0, 1, 0)
        thumb.Position = UDim2.new(percent, 0, 0.5, 0)
        valueLabel.Text = format(value)
    end
    Apply(initial)

    local function Drag(input)
        local percent = math.clamp((input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
        local newValue = math.floor((min + percent * (max - min)) / step + 0.5) * step
        newValue = math.clamp(newValue, min, max)
        if newValue ~= value then
            Apply(newValue)
            onChange(newValue)
        end
    end

    hit.InputBegan:Connect(function(input)
        if IsPointer(input) then
            activeDrag = Drag
            Drag(input)
        end
    end)
end

local AimbotPage = CreatePage()
local EspPage = CreatePage()
local VisualPage = CreatePage()
local BindsPage = CreatePage()
CreateTab("Aimbot", 1)
CreateTab("ESP", 2)
CreateTab("Visual", 3)
CreateTab("Binds", 4)

CreateSection(AimbotPage, "AIMBOT")
CreateStateButton(AimbotPage, "Aimbot", "AimEnabled")

local MODES = {"Always", "Hold", "Toggle"}

local modeButton
modeButton = CreateButton(AimbotPage, "Aim Mode: " .. Settings.AimMode, function()
    local index = 1
    for i, mode in ipairs(MODES) do
        if mode == Settings.AimMode then
            index = i
            break
        end
    end
    Settings.AimMode = MODES[index % #MODES + 1]
    modeButton.Text = "Aim Mode: " .. Settings.AimMode
    holding = false
    aimToggled = false
end)

local HITBOXES = {"Head", "Body", "Nearest"}

local hitboxButton
hitboxButton = CreateButton(AimbotPage, "Hitbox: " .. Settings.AimHitbox, function()
    local index = 1
    for i, value in ipairs(HITBOXES) do
        if value == Settings.AimHitbox then
            index = i
            break
        end
    end
    Settings.AimHitbox = HITBOXES[index % #HITBOXES + 1]
    hitboxButton.Text = "Hitbox: " .. Settings.AimHitbox
end)

CreateBindButton(AimbotPage, "Aim Bind", "AimBind")

CreateToggle(AimbotPage, "Team Check (Aim)", "AimTeamCheck")
CreateToggle(AimbotPage, "Wall Check", "AimWallCheck")
CreateToggle(AimbotPage, "Target by Distance", "AimTargetByDistance")
CreateToggle(AimbotPage, "Show FOV", "ShowFOV")
CreateSlider(AimbotPage, "Field of View", Theme.Accent, 10, 180, 1, Settings.AimFOV, function(value)
    Settings.AimFOV = value
end, function(value)
    return value .. "°"
end)
CreateSlider(AimbotPage, "Max Distance", Theme.Accent, 50, 2000, 10, Settings.AimMaxDistance, function(value)
    Settings.AimMaxDistance = value
end, function(value)
    return value .. " studs"
end)
CreateSlider(AimbotPage, "Smoothness", Theme.Accent, 1, 30, 1, Settings.AimSmoothness, function(value)
    Settings.AimSmoothness = value
end)

CreateSection(AimbotPage, "DIAGNOSTICS")
CreateButton(AimbotPage, "Test Aim (3s)", function()
    forceAimUntil = os.clock() + 3
    DebugAim()
end)
CreateButton(AimbotPage, "Debug Aim (console)", DebugAim)

CreateSection(EspPage, "ESP")
CreateToggle(EspPage, "Corner ESP", "BoxESP")
CreateToggle(EspPage, "Name ESP", "NameESP")
CreateToggle(EspPage, "Health Bar", "HealthESP")
CreateToggle(EspPage, "Chams", "Chams")
CreateToggle(EspPage, "Health Based Chams", "HealthChams")
CreateToggle(EspPage, "Team Check (ESP)", "EspTeamCheck")
CreateToggle(EspPage, "Distance Limit", "DistanceLimit")
CreateToggle(EspPage, "Show Distance", "ShowDistance")
CreateSlider(EspPage, "Max Distance", Theme.Accent, 50, 2000, 10, Settings.EspMaxDistance, function(value)
    Settings.EspMaxDistance = value
end, function(value)
    return value .. " studs"
end)

CreateSection(EspPage, "CHAMS COLOR")
local channels = {R = 255, G = 0, B = 0}

local function CreateChannel(parent, name, channel, accent)
    CreateSlider(parent, name, accent, 0, 255, 1, channels[channel], function(value)
        channels[channel] = value
        Settings.ChamsColor = Color3.fromRGB(channels.R, channels.G, channels.B)
    end)
end
CreateChannel(EspPage, "Red", "R", Color3.fromRGB(235, 80, 80))
CreateChannel(EspPage, "Green", "G", Color3.fromRGB(80, 200, 80))
CreateChannel(EspPage, "Blue", "B", Color3.fromRGB(80, 130, 255))

CreateButton(EspPage, "Debug Scan (console + clipboard)", DebugReport)

CreateSection(VisualPage, "CAMERA")
refreshZoomToggle = CreateToggle(VisualPage, "Zoom", "ZoomEnabled")
CreateSlider(VisualPage, "Zoom FOV", Theme.Accent, 20, 120, 1, Settings.ZoomFOV, function(value)
    Settings.ZoomFOV = value
end, function(value)
    return value .. "°"
end)

CreateSection(VisualPage, "HUD")
CreateToggle(VisualPage, "Crosshair", "Crosshair")

CreateSection(BindsPage, "KEY BINDS")
CreateBindButton(BindsPage, "Menu", "MenuBind")
CreateBindButton(BindsPage, "Aim", "AimBind")
CreateBindButton(BindsPage, "Zoom", "ZoomBind")
New("TextLabel", {
    Size = UDim2.new(1, 0, 0, 32),
    BackgroundTransparency = 1,
    Text = "Click a bind, then press a key. Esc cancels.",
    TextColor3 = Theme.SubText,
    Font = FONT,
    TextSize = 12,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
    LayoutOrder = NextOrder(),
}, BindsPage)

local UnloadButton = New("TextButton", {
    Size = UDim2.new(1, 0, 0, 36),
    Position = UDim2.new(0, 0, 1, 0),
    AnchorPoint = Vector2.new(0, 1),
    BackgroundColor3 = Theme.DangerSurface,
    AutoButtonColor = false,
    Text = "Unload",
    TextColor3 = Theme.DangerText,
    Font = FONT_BOLD,
    TextSize = 14,
    LayoutOrder = NextOrder(),
}, SidebarBottom)
Round(UnloadButton, 9)
New("UIStroke", {
    Color = Color3.fromRGB(90, 40, 40),
    Thickness = 1,
    Transparency = 0.4,
}, UnloadButton)
UnloadButton.MouseEnter:Connect(function()
    UnloadButton.BackgroundColor3 = Color3.fromRGB(82, 34, 34)
end)
UnloadButton.MouseLeave:Connect(function()
    UnloadButton.BackgroundColor3 = Theme.DangerSurface
end)
UnloadButton.MouseButton1Click:Connect(Unload)

local FooterLabel = New("TextLabel", {
    Size = UDim2.new(1, 0, 0, 14),
    Position = UDim2.new(0, 0, 0, 2),
    BackgroundTransparency = 1,
    Text = BindName(Settings.MenuBind) .. "  —  menu",
    TextColor3 = Theme.SubText,
    Font = FONT,
    TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
}, SidebarBottom)

table.insert(bindRefreshers, function()
    FooterLabel.Text = BindName(Settings.MenuBind) .. "  —  menu"
end)

SelectTab(1)

----------------------------------------------------------------------
-- INPUT
----------------------------------------------------------------------

HeaderTitle.InputBegan:Connect(function(input)
    if not IsPointer(input) then
        return
    end
    local dragStart = input.Position
    local origin = MainFrame.Position
    activeDrag = function(moveInput)
        local delta = moveInput.Position - dragStart
        MainFrame.Position = UDim2.new(
            origin.X.Scale, origin.X.Offset + delta.X,
            origin.Y.Scale, origin.Y.Offset + delta.Y
        )
    end
end)

Connect(UserInputService.InputChanged, function(input)
    if activeDrag and IsPointerMove(input) then
        activeDrag(input)
    end
end)

local function MatchesBind(input, bind)
    if bind == nil then
        return false
    end
    if bind.EnumType == Enum.KeyCode then
        return input.KeyCode == bind
    end
    return input.UserInputType == bind
end

local function IsBoundInput(input)
    return MatchesBind(input, Settings.AimBind)
end

Connect(UserInputService.InputEnded, function(input)
    if IsBoundInput(input) then
        holding = false
    end
    if IsPointer(input) then
        activeDrag = nil
    end
end)

Connect(UserInputService.InputBegan, function(input, processed)
    if bindTarget and not processed then
        if input.KeyCode == Enum.KeyCode.Escape then
            bindTarget = nil
            for _, refresh in ipairs(bindRefreshers) do
                refresh()
            end
            return
        end

        local captured
        if input.KeyCode ~= Enum.KeyCode.Unknown then
            captured = input.KeyCode
        elseif input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.MouseButton2
            or input.UserInputType == Enum.UserInputType.MouseButton3 then
            captured = input.UserInputType
        end
        if captured then
            Settings[bindTarget] = captured
            bindTarget = nil
            holding = false
            aimToggled = false
            for _, refresh in ipairs(bindRefreshers) do
                refresh()
            end
        end
        return
    end

    if processed then
        return
    end

    if MatchesBind(input, Settings.MenuBind) then
        MainFrame.Visible = not MainFrame.Visible
        return
    end

    if MatchesBind(input, Settings.ZoomBind) then
        Settings.ZoomEnabled = not Settings.ZoomEnabled
        if refreshZoomToggle then
            refreshZoomToggle()
        end
        return
    end

    if IsBoundInput(input) then
        if Settings.AimMode == "Hold" then
            holding = true
        elseif Settings.AimMode == "Toggle" then
            aimToggled = not aimToggled
        end
    end
end)
