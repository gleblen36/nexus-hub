--[[
    ╔══════════════════════════════════════════════════════════╗
    ║         NEXUS CLOUD HUB v6.0 — FINAL EDITION           ║
    ║     Простой рабочий автокликер без Raycast-мусора       ║
    ║     Чистые VIM-клики по координатам маркеров            ║
    ║     Мышь свободна • Solara Optimized • Cloud Ready      ║
    ╚══════════════════════════════════════════════════════════╝
    
    АРХИТЕКТУРА АВТОКЛИКЕРА v6 (УПРОЩЁННАЯ):
    ┌──────────────────────────────────────┐
    │  Маркер на экране (координата X, Y)  │
    │              │                        │
    │              ▼                        │
    │  mouse1click() — если доступен       │
    │  ИЛИ                                 │
    │  VIM:SendMouseButtonEvent(x,y)       │
    │  ИЛИ                                 │
    │  Tool:Activate() — для Auto-Swing    │
    │                                       │
    │  ★ БЕЗ Raycast, БЕЗ сканеров ★      │
    │  ★ Просто клик. Просто работает. ★   │
    └──────────────────────────────────────┘
]]

-- ═══════════════════════════════════════════════════════
-- СЕРВИСЫ
-- ═══════════════════════════════════════════════════════

local Players = game:GetService("Players")
local RS = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local TPS = game:GetService("TeleportService")
local Http = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local WS = game:GetService("Workspace")
local Stats = game:GetService("Stats")

-- VirtualInputManager — основа кликера
local VIM
pcall(function() VIM = game:GetService("VirtualInputManager") end)

local LP = Players.LocalPlayer
local Camera = WS.CurrentCamera
local Mouse = LP:GetMouse()

-- Безопасный вызов
local function safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then warn("[NEXUS6] " .. tostring(err)) end
    return ok
end

-- ═══════════════════════════════════════════════════════
-- ГЛОБАЛЬНОЕ СОСТОЯНИЕ (одна таблица)
-- ═══════════════════════════════════════════════════════

local G = {
    -- Физика
    ws = 16, jp = 50, flySpd = 80,
    fly = false, noclip = false, infJump = false,
    flyBV = nil, flyBG = nil,

    -- Бой
    hitbox = false, hitboxSz = 15,
    proxPrompt = false, autoSwing = false,

    -- Визуалы
    esp = false, tracers = false,
    fullbright = false, clearfog = false,
    espObjs = {}, lightBak = {}, fogBak = {},

    -- Автокликер
    markers = {},
    clickerOn = false,
    nextId = 1,
    clickDelay = 0.12,
    hkLock = false,

    -- Утилиты
    antiAfk = false,
}

-- Хелперы
local function getHRP()
    local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart")
end
local function getHum()
    local c = LP.Character; return c and c:FindFirstChildOfClass("Humanoid")
end

-- ═══════════════════════════════════════════════════════
-- ЗАГРУЗКА RAYFIELD
-- ═══════════════════════════════════════════════════════

local Rayfield
safe(function()
    Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end)
if not Rayfield then warn("[NEXUS6] Rayfield failed!") return end

local Window = Rayfield:CreateWindow({
    Name = "⚡ NEXUS HUB v6.0",
    LoadingTitle = "NEXUS ENGINE",
    LoadingSubtitle = "Cloud Edition...",
    ConfigurationSaving = {Enabled = false},
    KeySystem = false,
})

-- ═══════════════════════════════════════════════════════
-- АВТО-ВОССТАНОВЛЕНИЕ ПОСЛЕ СМЕРТИ
-- ═══════════════════════════════════════════════════════

LP.CharacterAdded:Connect(function(char)
    task.delay(0.5, function()
        safe(function()
            local hum = char:WaitForChild("Humanoid", 5)
            if not hum then return end
            if G.ws ~= 16 then hum.WalkSpeed = G.ws end
            if G.jp ~= 50 then hum.UseJumpPower = true; hum.JumpPower = G.jp end
        end)
        -- Перезапуск полёта
        if G.fly then
            task.wait(0.3)
            safe(function()
                local hrp = char:WaitForChild("HumanoidRootPart", 5)
                if not hrp then return end
                local bv = Instance.new("BodyVelocity")
                bv.MaxForce = Vector3.new(1e5,1e5,1e5)
                bv.Velocity = Vector3.zero; bv.Parent = hrp; G.flyBV = bv
                local bg = Instance.new("BodyGyro")
                bg.MaxTorque = Vector3.new(1e5,1e5,1e5)
                bg.D = 200; bg.P = 10000; bg.Parent = hrp; G.flyBG = bg
                char:FindFirstChildOfClass("Humanoid").PlatformStand = true
            end)
        end
    end)
end)

-- ═══════════════════════════════════════════════════════
-- ██████████████████████████████████████████████████████
--  ВКЛАДКА 1: АВТОКЛИКЕР (ПРОСТОЙ И РАБОЧИЙ)
-- ██████████████████████████████████████████████████████
-- ═══════════════════════════════════════════════════════

local TabClick = Window:CreateTab("🎯 Автокликер", "mouse-pointer")

TabClick:CreateParagraph({
    Title = "🎯 Автокликер v6 — Простой и Рабочий",
    Content = table.concat({
        "Никаких Raycast, сканеров, лучей.",
        "Просто чистый клик по координатам маркера.",
        "",
        "Как работает:",
        "1. Добавьте маркер → перетащите на кнопку",
        "2. Включите кликер (тумблер или клавиша G)",
        "3. Кликер шлёт нажатия в фоне",
        "4. Ваша мышь СВОБОДНА",
        "",
        "Для игр с оружием используйте Auto-Swing.",
    }, "\n")
})

-- ═══════════════════════════════════════════════════════
-- GUI КОНТЕЙНЕР МАРКЕРОВ
-- ═══════════════════════════════════════════════════════

local markerGui
safe(function()
    markerGui = Instance.new("ScreenGui")
    markerGui.Name = "NexusMarkers6"
    markerGui.IgnoreGuiInset = true
    markerGui.ResetOnSpawn = false
    markerGui.DisplayOrder = 950
    pcall(function() markerGui.Parent = CoreGui end)
    if not markerGui.Parent then
        markerGui.Parent = LP:WaitForChild("PlayerGui")
    end
end)

-- ═══════════════════════════════════════════════════════
-- СОЗДАНИЕ МАРКЕРА (перетаскиваемый кружок)
-- ═══════════════════════════════════════════════════════

local function makeMarker(id, sx, sy)
    local vp = Camera.ViewportSize
    local px = sx or vp.X / 2
    local py = sy or vp.Y / 2

    local mk = {
        id = id,
        posX = px, posY = py,
        active = true,
        frame = nil,
        dot = nil,
        dragging = false,
        dragOff = Vector2.zero,
    }

    safe(function()
        local f = Instance.new("Frame")
        f.Name = "Marker" .. id
        f.Size = UDim2.new(0, 42, 0, 42)
        f.Position = UDim2.new(0, px - 21, 0, py - 21)
        f.BackgroundColor3 = Color3.fromRGB(90, 40, 220)
        f.BackgroundTransparency = 0.15
        f.BorderSizePixel = 0
        f.ZIndex = 90
        f.Active = true
        f.Parent = markerGui

        Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.new(1, 1, 1)
        stroke.Thickness = 2
        stroke.Parent = f

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, 0, 1, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = tostring(id)
        lbl.TextColor3 = Color3.new(1, 1, 1)
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 18
        lbl.ZIndex = 91
        lbl.Parent = f

        -- Индикатор клика (мигает при срабатывании)
        local dot = Instance.new("Frame")
        dot.Size = UDim2.new(0, 10, 0, 10)
        dot.Position = UDim2.new(1, -8, 0, -2)
        dot.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
        dot.BorderSizePixel = 0
        dot.ZIndex = 92
        dot.Parent = f
        Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

        mk.frame = f
        mk.dot = dot

        -- ═══════════════════════════════════════
        -- DRAG: InputBegan на фрейме маркера
        -- ═══════════════════════════════════════
        f.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                mk.dragging = true
                local mp = UIS:GetMouseLocation()
                mk.dragOff = Vector2.new(
                    mp.X - f.AbsolutePosition.X,
                    mp.Y - f.AbsolutePosition.Y
                )
            end
        end)

        f.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                mk.dragging = false
            end
        end)
    end)

    table.insert(G.markers, mk)
    return mk
end

-- ═══════════════════════════════════════════════════════
-- ГЛОБАЛЬНЫЙ DRAG-ОБРАБОТЧИК (один на все маркеры)
-- ═══════════════════════════════════════════════════════

UIS.InputChanged:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.MouseMovement
        and input.UserInputType ~= Enum.UserInputType.Touch then
        return
    end
    for _, mk in pairs(G.markers) do
        if mk.dragging and mk.frame then
            safe(function()
                local mp = UIS:GetMouseLocation()
                local nx = mp.X - mk.dragOff.X
                local ny = mp.Y - mk.dragOff.Y
                mk.frame.Position = UDim2.new(0, nx, 0, ny)
                -- Центр маркера (21 = половина от 42)
                mk.posX = nx + 21
                mk.posY = ny + 21
            end)
        end
    end
end)

-- Глобальное отпускание (если курсор ушёл)
UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        for _, mk in pairs(G.markers) do
            mk.dragging = false
        end
    end
end)

-- ═══════════════════════════════════════════════════════
-- ЯДРО АВТОКЛИКЕРА (ПРОСТОЕ И РАБОЧЕЕ)
-- ═══════════════════════════════════════════════════════

--[[
    ПОЧЕМУ ЭТО РАБОТАЕТ:
    
    1. mouse1click() — функция экзекутора.
       Делает ОДИН клик и ВОЗВРАЩАЕТ управление.
       НЕ перемещает курсор, НЕ блокирует мышь.
       
    2. VIM:SendMouseButtonEvent(x, y, 0, true/false, game, 0)
       Последний аргумент = 0 означает "не повторять".
       Клик идёт ВИРТУАЛЬНО по координатам.
       
    3. Между press и release — 16мс (один кадр).
       Roblox успевает зарегистрировать нажатие.
       
    4. Между циклами — configurable задержка.
    
    ЧЕГО ЗДЕСЬ НЕТ:
    - Нет Raycast
    - Нет сканирования ScreenGui
    - Нет fireclickdetector
    - Нет movemouse / mouse.Target
    - Нет НИЧЕГО, что ломает курсор
]]

local function doClick(x, y)
    -- Метод 1: mouse1click (если экзекутор поддерживает)
    -- Этот метод кликает ГДЕ СТОИТ КУРСОР, 
    -- поэтому используем только если маркер один и совпадает с курсором

    -- Метод 2: VIM (основной — кликает по КООРДИНАТАМ)
    if VIM then
        safe(function()
            -- Нажатие ЛКМ в точке (x, y)
            VIM:SendMouseButtonEvent(x, y, 0, true, game, 0)
            -- Микропауза — один кадр движка
            task.wait(0.016)
            -- Отпускание ЛКМ
            VIM:SendMouseButtonEvent(x, y, 0, false, game, 0)
        end)
        return true
    end

    -- Метод 3: Фоллбэк через mouse1click()
    if mouse1click then
        safe(function()
            mouse1click()
        end)
        return true
    end

    return false
end

-- ═══════════════════════════════════════════════════════
-- ГЛАВНЫЙ ЦИКЛ КЛИКЕРА
-- ═══════════════════════════════════════════════════════

task.spawn(function()
    while true do
        if G.clickerOn and #G.markers > 0 then
            for _, mk in ipairs(G.markers) do
                -- Проверяем на каждой итерации (можно выключить в процессе)
                if not G.clickerOn then break end
                if mk.active and not mk.dragging then
                    -- Визуальная вспышка
                    safe(function()
                        if mk.dot then
                            mk.dot.BackgroundColor3 = Color3.fromRGB(0, 255, 80)
                        end
                    end)

                    -- КЛИК!
                    doClick(mk.posX, mk.posY)

                    -- Убираем вспышку
                    task.delay(0.06, function()
                        safe(function()
                            if mk.dot then
                                mk.dot.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
                            end
                        end)
                    end)

                    -- Задержка между точками
                    task.wait(G.clickDelay)
                end
            end
        else
            -- Спим когда кликер выключен (не жрём CPU)
            task.wait(0.12)
        end
    end
end)

-- ═══════════════════════════════════════════════════════
-- AUTO-SWING (автоматическая активация инструмента)
-- ═══════════════════════════════════════════════════════

task.spawn(function()
    while true do
        if G.autoSwing then
            safe(function()
                local c = LP.Character
                if c then
                    local tool = c:FindFirstChildOfClass("Tool")
                    if tool then
                        tool:Activate()
                    end
                end
            end)
            task.wait(0.08)
        else
            task.wait(0.15)
        end
    end
end)

-- ═══════════════════════════════════════════════════════
-- КНОПКИ УПРАВЛЕНИЯ КЛИКЕРОМ
-- ═══════════════════════════════════════════════════════

TabClick:CreateButton({
    Name = "➕ Добавить маркер",
    Callback = function()
        safe(function()
            local id = G.nextId; G.nextId = G.nextId + 1
            makeMarker(id)
            Rayfield:Notify({
                Title = "Маркер #"..id,
                Content = "Перетащите на кнопку, которую нужно кликать",
                Duration = 3,
            })
        end)
    end,
})

TabClick:CreateButton({
    Name = "➕ 3 маркера (левый / центр / правый)",
    Callback = function()
        safe(function()
            local vp = Camera.ViewportSize
            for _, p in ipairs({
                {vp.X * 0.25, vp.Y * 0.5},
                {vp.X * 0.50, vp.Y * 0.5},
                {vp.X * 0.75, vp.Y * 0.5},
            }) do
                local id = G.nextId; G.nextId = G.nextId + 1
                makeMarker(id, p[1], p[2])
            end
            Rayfield:Notify({Title = "3 маркера", Content = "Перетащите на нужные кнопки", Duration = 2})
        end)
    end,
})

TabClick:CreateButton({
    Name = "🗑️ Удалить все маркеры",
    Callback = function()
        safe(function()
            for _, mk in pairs(G.markers) do
                if mk.frame then mk.frame:Destroy() end
            end
            G.markers = {}; G.nextId = 1
        end)
    end,
})

TabClick:CreateSlider({
    Name = "⏱️ Задержка между кликами",
    Range = {0.02, 2},
    Increment = 0.02,
    Suffix = " сек",
    CurrentValue = 0.12,
    Callback = function(v) G.clickDelay = v end,
})

TabClick:CreateToggle({
    Name = "▶️ Кликер ВКЛ/ВЫКЛ",
    CurrentValue = false,
    Callback = function(v)
        G.clickerOn = v
        safe(function()
            for _, mk in pairs(G.markers) do
                if mk.frame then
                    mk.frame.BackgroundColor3 = v
                        and Color3.fromRGB(0, 200, 80)
                        or Color3.fromRGB(90, 40, 220)
                end
            end
        end)
    end,
})

TabClick:CreateToggle({
    Name = "⚔️ Auto-Swing (авто-удар инструментом)",
    CurrentValue = false,
    Callback = function(v) G.autoSwing = v end,
})

TabClick:CreateLabel("⌨️ Горячая клавиша: G — переключатель кликера")

-- ═══════════════════════════════════════════════════════
-- ГОРЯЧАЯ КЛАВИША G (тройная защита)
-- ═══════════════════════════════════════════════════════

UIS.InputBegan:Connect(function(input, gameProcessed)
    -- Фильтр 1: игра обработала (чат, поиск и т.д.)
    if gameProcessed then return end
    -- Фильтр 2: только G
    if input.KeyCode ~= Enum.KeyCode.G then return end
    -- Фильтр 3: дебаунс 350мс
    if G.hkLock then return end
    G.hkLock = true

    G.clickerOn = not G.clickerOn

    safe(function()
        for _, mk in pairs(G.markers) do
            if mk.frame then
                mk.frame.BackgroundColor3 = G.clickerOn
                    and Color3.fromRGB(0, 200, 80)
                    or Color3.fromRGB(90, 40, 220)
            end
        end
        Rayfield:Notify({
            Title = "Кликер",
            Content = G.clickerOn and "✅ РАБОТАЕТ" or "⏹ Остановлен",
            Duration = 1.2,
        })
    end)

    task.delay(0.35, function() G.hkLock = false end)
end)

-- ═══════════════════════════════════════════════════════
-- ██████████████████████████████████████████████████████
--  ВКЛАДКА 2: ИГРОК
-- ██████████████████████████████████████████████████████
-- ═══════════════════════════════════════════════════════

local TabPlayer = Window:CreateTab("🏃 Игрок", "user")

-- Декларативные ползунки
for _, s in ipairs({
    {n="🚶 WalkSpeed", r={0,500}, d=16, sf=" ст/с", f=function(v)
        G.ws=v; safe(function() local h=getHum() if h then h.WalkSpeed=v end end)
    end},
    {n="🦘 JumpPower", r={0,500}, d=50, sf=" сила", f=function(v)
        G.jp=v; safe(function() local h=getHum() if h then h.UseJumpPower=true;h.JumpPower=v end end)
    end},
    {n="✈️ Скорость полёта", r={10,600}, d=80, sf=" ст/с", f=function(v) G.flySpd=v end},
}) do
    TabPlayer:CreateSlider({
        Name=s.n, Range=s.r, Increment=1, Suffix=s.sf, CurrentValue=s.d, Callback=s.f
    })
end

-- Декларативные тумблеры игрока
for _, t in ipairs({
    {n="✈️ Полёт (Fly) [Пробел↑ Ctrl↓]", f=function(v)
        G.fly = v
        safe(function()
            local hrp = getHRP(); if not hrp then return end
            if v then
                for _, o in pairs(hrp:GetChildren()) do
                    if o:IsA("BodyVelocity") or o:IsA("BodyGyro") then o:Destroy() end
                end
                local bv = Instance.new("BodyVelocity")
                bv.MaxForce = Vector3.new(1e5,1e5,1e5); bv.Velocity = Vector3.zero
                bv.Parent = hrp; G.flyBV = bv
                local bg = Instance.new("BodyGyro")
                bg.MaxTorque = Vector3.new(1e5,1e5,1e5); bg.D=200; bg.P=10000
                bg.Parent = hrp; G.flyBG = bg
                local h = getHum(); if h then h.PlatformStand = true end
            else
                if G.flyBV then safe(function() G.flyBV:Destroy() end) G.flyBV = nil end
                if G.flyBG then safe(function() G.flyBG:Destroy() end) G.flyBG = nil end
                local h = getHum(); if h then h.PlatformStand = false end
            end
        end)
    end},
    {n="🔄 Бесконечный прыжок", f=function(v) G.infJump = v end},
    {n="👻 Noclip (сквозь стены)", f=function(v) G.noclip = v end},
}) do
    TabPlayer:CreateToggle({Name=t.n, CurrentValue=false, Callback=t.f})
end

-- Полёт: RenderStepped
RS.RenderStepped:Connect(function()
    if not G.fly or not G.flyBV or not G.flyBG then return end
    safe(function()
        if not G.flyBV.Parent then return end
        local cf = Camera.CFrame; local d = Vector3.zero
        if UIS:IsKeyDown(Enum.KeyCode.W) then d=d+cf.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.S) then d=d-cf.LookVector end
        if UIS:IsKeyDown(Enum.KeyCode.A) then d=d-cf.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.D) then d=d+cf.RightVector end
        if UIS:IsKeyDown(Enum.KeyCode.Space) then d=d+Vector3.yAxis end
        if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then d=d-Vector3.yAxis end
        G.flyBV.Velocity = d.Magnitude > 0 and d.Unit * G.flySpd or Vector3.zero
        G.flyBG.CFrame = cf
    end)
end)

-- InfJump
UIS.JumpRequest:Connect(function()
    if G.infJump then safe(function()
        local h = getHum()
        if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
    end) end
end)

-- Noclip
RS.Stepped:Connect(function()
    if not G.noclip then return end
    safe(function()
        local c = LP.Character; if not c then return end
        for _, p in pairs(c:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = false end
        end
    end)
end)

-- ═══════════════════════════════════════════════════════
-- ██████████████████████████████████████████████████████
--  ВКЛАДКА 3: БОЙ
-- ██████████████████████████████████████████████████████
-- ═══════════════════════════════════════════════════════

local TabCombat = Window:CreateTab("⚔️ Бой", "swords")

TabCombat:CreateSlider({
    Name = "📦 Размер хитбокса",
    Range = {1, 60}, Increment = 1, Suffix = " st",
    CurrentValue = 15,
    Callback = function(v) G.hitboxSz = v end,
})

for _, t in ipairs({
    {n="📦 Hitbox Expander", f=function(v)
        G.hitbox = v
        if not v then safe(function()
            for _, p in pairs(Players:GetPlayers()) do
                if p~=LP and p.Character then
                    local h = p.Character:FindFirstChild("HumanoidRootPart")
                    if h then h.Size=Vector3.new(2,2,1); h.Transparency=1 end
                end
            end
        end) end
    end},
    {n="⚡ Instant ProximityPrompt", f=function(v) G.proxPrompt = v end},
}) do
    TabCombat:CreateToggle({Name=t.n, CurrentValue=false, Callback=t.f})
end

-- Hitbox loop
task.spawn(function()
    while true do task.wait(0.5)
        if G.hitbox then safe(function()
            for _, p in pairs(Players:GetPlayers()) do
                if p~=LP and p.Character then safe(function()
                    local h = p.Character:FindFirstChild("HumanoidRootPart")
                    if h then
                        h.Size = Vector3.new(G.hitboxSz, G.hitboxSz, G.hitboxSz)
                        h.Transparency = 0.7
                        h.Color = Color3.fromRGB(255,0,80)
                        h.Material = Enum.Material.ForceField
                        h.CanCollide = false
                    end
                end) end
            end
        end) end
    end
end)

-- ProximityPrompt loop
task.spawn(function()
    while true do task.wait(0.5)
        if G.proxPrompt then safe(function()
            for _, o in pairs(WS:GetDescendants()) do
                if o:IsA("ProximityPrompt") then
                    o.HoldDuration = 0
                    o.MaxActivationDistance = 60
                end
            end
        end) end
    end
end)
WS.DescendantAdded:Connect(function(o)
    if G.proxPrompt and o:IsA("ProximityPrompt") then
        safe(function() o.HoldDuration=0; o.MaxActivationDistance=60 end)
    end
end)

-- ═══════════════════════════════════════════════════════
-- ██████████████████████████████████████████████████████
--  ВКЛАДКА 4: ВИЗУАЛЫ
-- ██████████████████████████████████████████████████████
-- ═══════════════════════════════════════════════════════

local TabVis = Window:CreateTab("👁️ Визуалы", "eye")

-- ESP
local function clearESP()
    for _, o in pairs(G.espObjs) do safe(function() if o and o.Parent then o:Destroy() end end) end
    G.espObjs = {}
end

local function buildESP()
    clearESP(); if not G.esp then return end
    safe(function()
        for _, p in pairs(Players:GetPlayers()) do
            if p~=LP and p.Character then safe(function()
                local c = p.Character
                local hrp = c:FindFirstChild("HumanoidRootPart"); if not hrp then return end

                -- Highlight
                local hl = Instance.new("Highlight")
                hl.FillColor = Color3.fromRGB(255,50,50)
                hl.FillTransparency = 0.6
                hl.OutlineColor = Color3.fromRGB(255,255,0)
                hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                hl.Adornee = c; hl.Parent = c
                table.insert(G.espObjs, hl)

                -- Billboard
                local bb = Instance.new("BillboardGui")
                bb.Adornee = hrp; bb.Size = UDim2.new(0,200,0,50)
                bb.StudsOffset = Vector3.new(0,3.5,0); bb.AlwaysOnTop = true
                bb.Parent = hrp; table.insert(G.espObjs, bb)

                local nl = Instance.new("TextLabel")
                nl.Size = UDim2.new(1,0,0.5,0)
                nl.BackgroundTransparency = 1
                nl.Font = Enum.Font.GothamBold; nl.TextSize = 14
                nl.TextStrokeTransparency = 0
                nl.Parent = bb

                -- HP Bar
                local hpBg = Instance.new("Frame")
                hpBg.Size = UDim2.new(0.8,0,0,5)
                hpBg.Position = UDim2.new(0.1,0,0.7,0)
                hpBg.BackgroundColor3 = Color3.fromRGB(30,30,30)
                hpBg.BorderSizePixel = 0; hpBg.Parent = bb
                Instance.new("UICorner", hpBg).CornerRadius = UDim.new(0,3)
                local hpF = Instance.new("Frame")
                hpF.Size = UDim2.new(1,0,1,0)
                hpF.BackgroundColor3 = Color3.fromRGB(0,255,0)
                hpF.BorderSizePixel = 0; hpF.Parent = hpBg
                Instance.new("UICorner", hpF).CornerRadius = UDim.new(0,3)

                -- Обновление
                task.spawn(function()
                    while bb and bb.Parent and G.esp do
                        safe(function()
                            local myH = getHRP()
                            if myH and hrp.Parent then
                                local d = math.floor((myH.Position - hrp.Position).Magnitude)
                                local hum = c:FindFirstChildOfClass("Humanoid")
                                local hp = hum and math.clamp(hum.Health/hum.MaxHealth, 0, 1) or 1
                                nl.Text = p.Name .. " [" .. d .. "m]"
                                nl.TextColor3 = Color3.fromRGB(255*(1-hp), 255*hp, 50)
                                hpF.Size = UDim2.new(hp, 0, 1, 0)
                                hpF.BackgroundColor3 = Color3.fromRGB(255*(1-hp), 255*hp, 0)
                            end
                        end)
                        task.wait(0.5)
                    end
                end)
            end) end
        end
    end)
end

TabVis:CreateToggle({
    Name = "🔴 ESP (подсветка + имя + HP + дистанция)",
    CurrentValue = false,
    Callback = function(v) G.esp = v; buildESP() end,
})

-- ESP автообновление
task.spawn(function()
    while true do task.wait(4)
        if G.esp then safe(function() buildESP() end) end
    end
end)

-- Tracers
local tracerGui
safe(function()
    tracerGui = Instance.new("ScreenGui")
    tracerGui.Name = "NexusTracers6"
    tracerGui.IgnoreGuiInset = true
    tracerGui.ResetOnSpawn = false; tracerGui.DisplayOrder = 900
    pcall(function() tracerGui.Parent = CoreGui end)
    if not tracerGui.Parent then tracerGui.Parent = LP:WaitForChild("PlayerGui") end
end)

TabVis:CreateToggle({
    Name = "📐 Tracers (линии к игрокам)",
    CurrentValue = false,
    Callback = function(v)
        G.tracers = v
        if not v and tracerGui then tracerGui:ClearAllChildren() end
    end,
})

RS.RenderStepped:Connect(function()
    if not G.tracers or not tracerGui then return end
    safe(function()
        tracerGui:ClearAllChildren()
        local vp = Camera.ViewportSize
        local st = Vector2.new(vp.X/2, vp.Y)
        for _, p in pairs(Players:GetPlayers()) do
            if p~=LP and p.Character then safe(function()
                local h = p.Character:FindFirstChild("HumanoidRootPart"); if not h then return end
                local sp, vis = Camera:WorldToViewportPoint(h.Position)
                if not vis then return end
                local ep = Vector2.new(sp.X, sp.Y)
                local delta = ep - st
                local line = Instance.new("Frame")
                line.Size = UDim2.new(0, delta.Magnitude, 0, 1.5)
                line.Position = UDim2.new(0, (st.X+ep.X)/2, 0, (st.Y+ep.Y)/2)
                line.AnchorPoint = Vector2.new(0.5, 0.5)
                line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
                line.BackgroundColor3 = Color3.fromRGB(255,80,80)
                line.BorderSizePixel = 0; line.Parent = tracerGui
            end) end
        end
    end)
end)

-- FullBright / ClearFog (декларативно)
for _, t in ipairs({
    {n="☀️ FullBright", f=function(v)
        G.fullbright = v
        safe(function()
            if v then
                G.lightBak = {
                    A=Lighting.Ambient, B=Lighting.Brightness,
                    OA=Lighting.OutdoorAmbient, GS=Lighting.GlobalShadows, CT=Lighting.ClockTime
                }
                Lighting.Ambient = Color3.new(1,1,1); Lighting.Brightness = 3
                Lighting.OutdoorAmbient = Color3.new(1,1,1)
                Lighting.GlobalShadows = false; Lighting.ClockTime = 12
                for _, e in pairs(Lighting:GetDescendants()) do safe(function()
                    if e:IsA("Atmosphere") or e:IsA("ColorCorrectionEffect")
                        or e:IsA("BloomEffect") or e:IsA("SunRaysEffect") then
                        e.Enabled = false
                    end
                end) end
            else
                local b = G.lightBak
                if b.A then
                    Lighting.Ambient=b.A; Lighting.Brightness=b.B
                    Lighting.OutdoorAmbient=b.OA; Lighting.GlobalShadows=b.GS
                    Lighting.ClockTime=b.CT
                end
                for _, e in pairs(Lighting:GetDescendants()) do safe(function()
                    if e:IsA("Atmosphere") or e:IsA("ColorCorrectionEffect")
                        or e:IsA("BloomEffect") or e:IsA("SunRaysEffect") then
                        e.Enabled = true
                    end
                end) end
            end
        end)
    end},
    {n="🌫️ Clear Fog", f=function(v)
        G.clearfog = v
        safe(function()
            if v then
                G.fogBak = {FS=Lighting.FogStart, FE=Lighting.FogEnd}
                Lighting.FogStart = 1e9; Lighting.FogEnd = 1e9
                for _, a in pairs(Lighting:GetDescendants()) do
                    if a:IsA("Atmosphere") then a.Density=0 end
                end
            else
                if G.fogBak.FS then
                    Lighting.FogStart=G.fogBak.FS; Lighting.FogEnd=G.fogBak.FE
                end
            end
        end)
    end},
}) do
    TabVis:CreateToggle({Name=t.n, CurrentValue=false, Callback=t.f})
end

TabVis:CreateSlider({
    Name = "🔭 FOV", Range = {30,120}, Increment = 1, Suffix = "°",
    CurrentValue = 70,
    Callback = function(v) safe(function() Camera.FieldOfView=v end) end,
})

-- ═══════════════════════════════════════════════════════
-- ██████████████████████████████████████████████████████
--  ВКЛАДКА 5: ТЕЛЕПОРТ
-- ██████████████████████████████████████████████████████
-- ═══════════════════════════════════════════════════════

local TabTP = Window:CreateTab("📍 Телепорт", "map-pin")

local selTP = ""
local function pNames()
    local n = {}
    for _, p in pairs(Players:GetPlayers()) do
        if p~=LP then table.insert(n, p.Name) end
    end
    if #n==0 then n={"---"} end; return n
end

TabTP:CreateDropdown({
    Name = "🎯 Игрок", Options = pNames(), CurrentOption = {},
    MultipleOptions = false,
    Callback = function(o) selTP = type(o)=="table" and o[1] or o end,
})

TabTP:CreateButton({
    Name = "⚡ ТП к игроку",
    Callback = function() safe(function()
        if selTP=="" or selTP=="---" then return end
        local t = Players:FindFirstChild(selTP)
        if t and t.Character then
            local th = t.Character:FindFirstChild("HumanoidRootPart")
            local h = getHRP()
            if th and h then h.CFrame = th.CFrame + Vector3.new(0,3,0) end
        end
    end) end,
})

-- Сохранение позиции
local savedCF
TabTP:CreateButton({
    Name = "💾 Сохранить позицию",
    Callback = function() safe(function()
        local h = getHRP(); if h then savedCF = h.CFrame
            Rayfield:Notify({Title="OK",
                Content=string.format("%.0f, %.0f, %.0f", savedCF.X, savedCF.Y, savedCF.Z), Duration=2})
        end
    end) end,
})

TabTP:CreateButton({
    Name = "📍 Загрузить позицию",
    Callback = function() safe(function()
        if savedCF then local h=getHRP(); if h then h.CFrame=savedCF end end
    end) end,
})

-- Click-TP
local ctpOn = false
TabTP:CreateToggle({
    Name = "🖱️ Click-TP (Ctrl+Клик)",
    CurrentValue = false, Callback = function(v) ctpOn=v end,
})
Mouse.Button1Down:Connect(function()
    if not ctpOn or not UIS:IsKeyDown(Enum.KeyCode.LeftControl) then return end
    safe(function()
        local h = getHRP()
        if h and Mouse.Hit then h.CFrame = Mouse.Hit + Vector3.new(0,5,0) end
    end)
end)

-- ═══════════════════════════════════════════════════════
-- ██████████████████████████████████████████████████████
--  ВКЛАДКА 6: УТИЛИТЫ
-- ██████████████████████████████████████████████████████
-- ═══════════════════════════════════════════════════════

local TabUtil = Window:CreateTab("🛠️ Утилиты", "settings")

TabUtil:CreateToggle({
    Name = "🛡️ Anti-AFK",
    CurrentValue = false,
    Callback = function(v)
        G.antiAfk = v
        if v then safe(function()
            local VU = game:GetService("VirtualUser")
            LP.Idled:Connect(function()
                if G.antiAfk then safe(function()
                    VU:CaptureController(); VU:ClickButton2(Vector2.new())
                end) end
            end)
        end) end
    end,
})

-- Кнопки утилит (декларативно)
for _, b in ipairs({
    {n="🔄 Server Hop", f=function() safe(function()
        Rayfield:Notify({Title="Hop",Content="Поиск...",Duration=2})
        local pid = game.PlaceId
        local ok, data = pcall(function()
            return Http:JSONDecode(game:HttpGet(
                "https://games.roblox.com/v1/games/"..pid.."/servers/Public?sortOrder=Asc&limit=100"))
        end)
        if ok and data and data.data then
            for _, s in pairs(data.data) do
                if s.playing < s.maxPlayers and s.id ~= game.JobId then
                    TPS:TeleportToPlaceInstance(pid, s.id, LP); return
                end
            end
        end
        TPS:Teleport(pid, LP)
    end) end},

    {n="🔁 Rejoin", f=function() safe(function()
        TPS:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
    end) end},

    {n="💎 Infinite Yield", f=function() safe(function()
        Rayfield:Notify({Title="IY",Content="Загрузка...",Duration=2})
        loadstring(game:HttpGet(
            "https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source"))()
    end) end},

    {n="🧹 Очистка памяти", f=function() safe(function()
        local b = collectgarbage("count")
        collectgarbage("collect"); collectgarbage("collect"); collectgarbage("collect")
        local a = collectgarbage("count")
        Rayfield:Notify({Title="GC",
            Content=string.format("%.0f → %.0f KB (−%.0f)", b, a, b-a), Duration=3})
    end) end},

    {n="🚀 FPS Boost", f=function() safe(function()
        local cnt = 0
        local heavy = {
            ParticleEmitter=1,Trail=1,Smoke=1,Fire=1,Sparkles=1,
            PointLight=1,SpotLight=1,SurfaceLight=1,Beam=1
        }
        for _, o in pairs(WS:GetDescendants()) do safe(function()
            if heavy[o.ClassName] then o.Enabled=false; cnt=cnt+1 end
            if o:IsA("Decal") or o:IsA("Texture") then o.Transparency=1; cnt=cnt+1 end
        end) end
        for _, e in pairs(Lighting:GetChildren()) do safe(function()
            if e:IsA("BlurEffect") or e:IsA("SunRaysEffect")
                or e:IsA("BloomEffect") or e:IsA("DepthOfFieldEffect") then
                e.Enabled=false; cnt=cnt+1
            end
        end) end
        safe(function()
            WS.Terrain.WaterWaveSize=0; WS.Terrain.WaterWaveSpeed=0
        end)
        collectgarbage("collect")
        Rayfield:Notify({Title="FPS Boost", Content=cnt.." объектов", Duration=3})
    end) end},

    {n="📋 Копировать JobId", f=function() safe(function()
        if setclipboard then
            setclipboard(game.JobId)
            Rayfield:Notify({Title="OK", Content=game.JobId, Duration=2})
        end
    end) end},
}) do
    TabUtil:CreateButton({Name=b.n, Callback=b.f})
end

-- ═══════════════════════════════════════════════════════
-- ██████████████████████████████████████████████████████
--  ВКЛАДКА 7: ИНФО
-- ██████████████████████████████████████████████████████
-- ═══════════════════════════════════════════════════════

local TabInfo = Window:CreateTab("ℹ️ Инфо", "info")

for _, l in ipairs({
    "⚡ NEXUS HUB v6.0 — Cloud Edition",
    "🎮 Place: " .. game.PlaceId,
    "🌐 " .. string.sub(game.JobId,1,16) .. "...",
    "👤 " .. LP.Name,
}) do TabInfo:CreateLabel(l) end

TabInfo:CreateParagraph({
    Title = "📖 Руководство",
    Content = table.concat({
        "═══ АВТОКЛИКЕР ═══",
        "Просто добавьте маркер, перетащите на кнопку,",
        "включите тумблер или нажмите G.",
        "Кликер шлёт VIM-нажатия в координаты маркера.",
        "Мышь свободна. Без Raycast, без сканеров.",
        "",
        "═══ AUTO-SWING ═══",
        "Для игр с оружием/инструментом.",
        "Автоматически вызывает Tool:Activate().",
        "",
        "═══ ИГРОК ═══",
        "WalkSpeed/JumpPower восстанавливаются после смерти.",
        "Fly: WASD + Пробел/Ctrl. Noclip: сквозь стены.",
        "",
        "═══ БОЙ ═══",
        "Hitbox Expander, Instant ProximityPrompt.",
        "",
        "═══ ВИЗУАЛЫ ═══",
        "ESP, Tracers, FullBright, ClearFog, FOV.",
        "",
        "═══ УТИЛИТЫ ═══",
        "Anti-AFK, Server Hop, Rejoin, IY, GC, FPS Boost.",
    }, "\n")
})

-- Кнопка выгрузки
TabInfo:CreateButton({
    Name = "❌ Выгрузить скрипт",
    Callback = function() safe(function()
        G.fly=false; G.noclip=false; G.infJump=false
        G.esp=false; G.tracers=false; G.hitbox=false
        G.autoSwing=false; G.clickerOn=false
        if G.flyBV then safe(function() G.flyBV:Destroy() end) end
        if G.flyBG then safe(function() G.flyBG:Destroy() end) end
        clearESP()
        if markerGui then markerGui:Destroy() end
        if tracerGui then tracerGui:Destroy() end
        for _, p in pairs(Players:GetPlayers()) do
            if p~=LP and p.Character then safe(function()
                local h = p.Character:FindFirstChild("HumanoidRootPart")
                if h then h.Size=Vector3.new(2,2,1); h.Transparency=1 end
            end) end
        end
        if G.lightBak.A then
            Lighting.Ambient=G.lightBak.A; Lighting.Brightness=G.lightBak.B
        end
        safe(function() local h=getHum(); if h then h.WalkSpeed=16; h.JumpPower=50 end end)
        Rayfield:Destroy()
    end) end,
})

-- ═══════════════════════════════════════════════════════
-- ФИНАЛИЗАЦИЯ
-- ═══════════════════════════════════════════════════════

collectgarbage("collect")

safe(function()
    Rayfield:Notify({
        Title = "⚡ NEXUS HUB v6.0 загружен!",
        Content = "Кликер: простой VIM, мышь свободна\nG — горячая клавиша\nCloud Edition",
        Duration = 5,
    })
end)

print("════════════════════════════════════")
print("  ⚡ NEXUS HUB v6.0 — CLOUD ACTIVE")
print("  🎯 Simple VIM Clicker")
print("  🖱️ Mouse: FREE")
print("  📦 Tabs: 7 | pcall-wrapped")
print("════════════════════════════════════")
