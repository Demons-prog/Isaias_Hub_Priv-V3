--==================================================
-- ISAÍAS HUB PRIV v2 (ELERIUM) - Optimizado y corregido
-- UI: Elerium v2 | Créditos: Isaías

-- ÍNDICE (busca el título con Ctrl+F)
--   JUEGO / ESTADO / CARGAR ELERIUM / UTILIDADES
--   REPS · PETS · PET/AURA 2x · FAST PUNCH · BOSSES · REBIRTH
--   JUGADORES / KILL · CONTADOR DE RENAS · EVENTO DE NAVIDAD
--   BARRAS DE VIDA · ANTI LAG · TELEPORT A PORTALES · GIMNASIO CERO
--   OPTIMIZAR RENDIMIENTO · UI (pestañas) · CONEXIONES y bucles

-- Los módulos nuevos usan una sola tabla cada uno (PORTAL, GYM, PERF)
-- para mantener el orden y no pasar el límite de variables locales de Lua.
--==================================================

local env = (getgenv and getgenv()) or _G
if env.IsaiasHubDestroy then pcall(env.IsaiasHubDestroy) end -- evita cargas duplicadas

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local VU = game:GetService("VirtualUser")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local StarterGui = game:GetService("StarterGui")
local player = Players.LocalPlayer

-- === JUEGO ===
local MUSCLE_LEGENDS_PLACE_ID = 3623096087

if game.PlaceId ~= MUSCLE_LEGENDS_PLACE_ID then
    return warn("[Hub] Solo funciona en Muscle Legends.")
end

-- === ESTADO ===
local State = {
    Alive = true,
    AutoRepFarm = false, RepMode = "normal",
    AutoSell = { Enabled = false, SelectedPets = {}, KeepOnePerType = false },
    AutoEvo = { Enabled = false, SelectedPets = {}, KeepOneBase = false },
    AutoFarmBoss = false,
    BossSelection = { Boss1 = true, Boss2 = true, Boss3 = true, Boss4 = true, Boss5 = true, RainbowBoss = true },
    AutoFarmingNormal = false, AutoFarmingRebirth = false, FastRebirth = false,
    AutoKill = false, AutoWhitelistFriends = true,
    AutoKillWhitelist = {}, -- por UserId
    FastPunch = false, SpamPack = false, SpamPackType = "dano", ShowHealth = false,
    RebirthBoost = true, BoostTerms = {}, AntiLag = false,
    ShowOwnHP = true, ShowBossHP = false,
    KillTarget = nil, KillTargetEnabled = false,
    AutoSpinWheel = false, AntiAFK = true,
    Noclip = false, InfJump = false,
    AutoChristmasBoss = false, AutoChristmasSpots = false,
    AutoEquipWeight = false, ReequipWeightAfterRebirth = true,
    WalkSpeed = nil, JumpPower = nil, LowGraphics = false,
}

local Connections = {}
local function Track(c) table.insert(Connections, c); return c end

-- === CARGAR ELERIUM ===
-- Consejo: reemplaza "main" por el hash de un commit para fijar la versión.
local library
for _, url in ipairs({
    "https://raw.githubusercontent.com/memejames/elerium-v2-ui-library/main/Library",
    "https://raw.githubusercontent.com/memejames/elerium-v2-ui-library/refs/heads/main/Library",
}) do
    local ok, lib = pcall(function() return loadstring(game:HttpGet(url, true))() end)
    if ok and lib then library = lib; break end
end
if not library then
    return warn("[Hub] No se pudo cargar Elerium.")
end

local function Notify(titulo, texto)
    pcall(function()
        StarterGui:SetCore("SendNotification", { Title = titulo, Text = texto, Duration = 4 })
    end)
end

-- === UTILIDADES (con caché) ===
local cache = { hrp = nil, hum = nil }

local function GetCharacter() return player.Character end

local function GetHRP()
    local c = player.Character
    if not c then return nil end
    local h = cache.hrp
    if h and h.Parent == c then return h end
    h = c:FindFirstChild("HumanoidRootPart")
    cache.hrp = h
    return h
end

local function GetHum()
    local c = player.Character
    if not c then return nil end
    local h = cache.hum
    if h and h.Parent == c then return h end
    h = c:FindFirstChildOfClass("Humanoid")
    cache.hum = h
    return h
end

-- Aplica velocidad/salto guardados (se reaplica al reaparecer)
local function ApplyMovement()
    local h = GetHum()
    if not h then return end
    if State.WalkSpeed then h.WalkSpeed = State.WalkSpeed end
    if State.JumpPower then h.UseJumpPower = true; h.JumpPower = State.JumpPower end
end

Track(player.CharacterAdded:Connect(function(char)
    char:WaitForChild("Humanoid", 5)
    task.wait(0.2)
    ApplyMovement()
end))

local SUFFIX = { K = 1e3, M = 1e6, B = 1e9, T = 1e12 }
local function ToNum(v)
    if type(v) == "number" then return v end
    if type(v) ~= "string" then return tonumber(v) or 0 end
    local clean = v:gsub(",", "")
    local n = tonumber(clean)
    if n then return n end
    local num, suf = clean:match("^([%d%.]+)%s*(%a+)$")
    local mult = suf and SUFFIX[suf:upper()]
    if num and mult then return (tonumber(num) or 0) * mult end
    return 0
end

local function GetStats() -- devuelve fuerza, rebirths
    local ls = player:FindFirstChild("leaderstats")
    if not ls then return 0, 0 end
    local s, r = ls:FindFirstChild("Strength"), ls:FindFirstChild("Rebirths")
    return s and ToNum(s.Value) or 0, r and ToNum(r.Value) or 0
end
local function GetRequiredStrength(reb) return math.floor(5000 + 2500 * reb) end

-- Remotes en caché
local RemoteCache = {}
local function FindRemote(key, folders, names)
    local r = RemoteCache[key]
    if r and r.Parent then return r end
    for _, fname in ipairs(folders) do
        local f = RS:FindFirstChild(fname)
        if f then
            for _, n in ipairs(names) do
                local o = f:FindFirstChild(n)
                if o and (o:IsA("RemoteEvent") or o:IsA("RemoteFunction")) then
                    RemoteCache[key] = o
                    return o
                end
            end
        end
    end
    return nil
end

local function GetMuscleEvent()
    local e = RemoteCache.muscle
    if e and e.Parent then return e end
    e = player:FindFirstChild("muscleEvent")
    RemoteCache.muscle = e
    return e
end

local function FirePunch()
    local ev = GetMuscleEvent()
    if ev then pcall(function() ev:FireServer("punch", "leftHand"); ev:FireServer("punch", "rightHand") end) end
end

local function FireRep(n)
    local ev = GetMuscleEvent()
    if not ev then return end
    pcall(function() for _ = 1, n or 1 do ev:FireServer("rep") end end)
end

local function CallRemote(remote, action, arg)
    return pcall(function()
        if remote:IsA("RemoteFunction") then remote:InvokeServer(action, arg)
        else remote:FireServer(action, arg) end
    end)
end

local function EquipWeightOnce()
    local bp = player:FindFirstChild("Backpack")
    local char = player.Character
    if not bp or not char then return end
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") and string.find(string.lower(t.Name), "weight", 1, true) then
            t.Parent = char
        end
    end
end

-- Convierte "a, b, c" en un set { ["a"]=true, ... } (minúsculas)
local function ParseNames(text)
    local set = {}
    for name in string.gmatch(text or "", "[^,]+") do
        local clean = string.lower((name:gsub("^%s+", ""):gsub("%s+$", "")))
        if clean ~= "" then set[clean] = true end
    end
    return set
end

-- === RENDIMIENTO (ping / FPS) ===
local Perf = { Ping = nil, Fps = 0, Lag = false }
local pingItem
local function ReadPing()
    if not pingItem then
        pcall(function() pingItem = Stats.Network.ServerStatsItem["Data Ping"] end)
    end
    if pingItem then
        local ok, v = pcall(pingItem.GetValue, pingItem)
        if ok and type(v) == "number" then return v end
    end
    return nil
end

local frames = 0
Track(RunService.Heartbeat:Connect(function() frames = frames + 1 end))

-- === AUTO REP ===
-- Cantidad de reps por tanda y pausa entre tandas (velocidad real aproximada)
local REP_MODES = {
    normal = { batch = 55,  delay = 0.05 }, -- ~1100/s
    fast   = { batch = 100, delay = 0.05 }, -- ~2000/s
    ultra  = { batch = 100, delay = 0.01 }, -- lo máximo que permita el scheduler
}

local repThread = nil
local function StopAutoRep()
    State.AutoRepFarm = false
    Perf.Lag = false
    if repThread then
        pcall(task.cancel, repThread)
        repThread = nil
    end
end

local function StartAutoRep()
    if repThread then pcall(task.cancel, repThread); repThread = nil end
    State.AutoRepFarm = true
    repThread = task.spawn(function()
        local nextPing, lag = 0, false
        while State.Alive and State.AutoRepFarm do
            local now = os.clock()
            if now >= nextPing then -- el ping se revisa cada 0.5s, no en cada tanda
                nextPing = now + 0.5
                local p = ReadPing() or 0
                if p > 500 then lag = true elseif p <= 250 then lag = false end
                Perf.Lag = lag
            end
            if lag then
                task.wait(0.2)
            else
                local m = REP_MODES[State.RepMode] or REP_MODES.normal
                FireRep(m.batch)
                task.wait(m.delay)
            end
        end
    end)
end

-- === PETS ===
local function GetAllPets()
    local out = {}
    local f = player:FindFirstChild("petsFolder")
    if not f then return out end
    for _, s in ipairs(f:GetChildren()) do
        if not string.find(string.lower(s.Name), "aura", 1, true) then
            if s:IsA("Folder") then
                for _, p in ipairs(s:GetChildren()) do out[#out + 1] = p end
            else
                out[#out + 1] = s
            end
        end
    end
    return out
end

-- Se calcula una sola vez por ciclo en vez de por cada mascota
local function GetEquippedSet()
    local set = {}
    local eq = player:FindFirstChild("equippedPets")
    if not eq then return set end
    for _, h in ipairs(eq:GetChildren()) do
        set[h] = true
        for _, d in ipairs(h:GetDescendants()) do
            if d:IsA("ObjectValue") and d.Value then set[d.Value] = true end
        end
    end
    return set
end

local SELL_NAMES = { "sellPetEvent", "sellPetRemote", "sellPet", "sellPetsEvent", "sellPetFunction" }
local EVO_NAMES = { "evolvePetEvent", "evolvePetRemote", "evoPetEvent", "evoPetRemote", "petEvolutionEvent" }
local EQUIP_NAMES = { "equipPetEvent", "equipPetRemote", "equipPet", "EquipPet", "equipPetsEvent", "EquipPetEvent" }

local function GetSellRemote() return FindRemote("sell", { "rEvents" }, SELL_NAMES) end
local function GetEvoRemote() return FindRemote("evo", { "rEvents" }, EVO_NAMES) end
local function GetEquipRemote() return FindRemote("equip", { "rEvents", "Remotes" }, EQUIP_NAMES) end

local function StartAutoSell()
    if State.AutoSell.Enabled then return end
    State.AutoSell.Enabled = true
    task.spawn(function()
        local remote = GetSellRemote()
        if not remote then
            State.AutoSell.Enabled = false
            return Notify("Auto Sell", "Remote de venta no encontrado.")
        end
        while State.Alive and State.AutoSell.Enabled do
            local selected = State.AutoSell.SelectedPets
            if next(selected) then
                local equipped = GetEquippedSet()
                local groups = {}
                for _, p in ipairs(GetAllPets()) do
                    if selected[string.lower(p.Name)] and not equipped[p] then
                        local g = groups[p.Name]
                        if not g then g = {}; groups[p.Name] = g end
                        g[#g + 1] = p
                    end
                end
                for _, list in pairs(groups) do
                    local limit = State.AutoSell.KeepOnePerType and (#list - 1) or #list
                    for i = 1, math.max(0, limit) do
                        if not State.AutoSell.Enabled then break end
                        if list[i] and list[i].Parent then CallRemote(remote, "sellPet", list[i]) end
                        task.wait(0.03)
                    end
                end
            end
            task.wait(0.5)
        end
    end)
end

local function StartAutoEvo()
    if State.AutoEvo.Enabled then return end
    State.AutoEvo.Enabled = true
    task.spawn(function()
        local remote = GetEvoRemote()
        if not remote then
            State.AutoEvo.Enabled = false
            return Notify("Auto Evo", "Remote de evolución no encontrado.")
        end
        while State.Alive and State.AutoEvo.Enabled do
            local selected = State.AutoEvo.SelectedPets
            if next(selected) then
                local groups = {}
                for _, p in ipairs(GetAllPets()) do
                    if selected[string.lower(p.Name)] then
                        local g = groups[p.Name]
                        if not g then g = {}; groups[p.Name] = g end
                        g[#g + 1] = p
                    end
                end
                for _, list in pairs(groups) do
                    local keep = State.AutoEvo.KeepOneBase and 1 or 0
                    for i = 1, #list - keep do
                        if not State.AutoEvo.Enabled then break end
                        if list[i] and list[i].Parent then CallRemote(remote, "evolvePet", list[i]) end
                        task.wait(0.08)
                    end
                end
            end
            task.wait(0.6)
        end
    end)
end

-- Equipa hasta "count" mascotas por nombre; no reenvía las que ya están puestas
local function EquipPetsByName(names, count)
    local folder = player:FindFirstChild("petsFolder")
    local eq = GetEquipRemote()
    if not folder or not eq then return end
    local equipped = GetEquippedSet()
    local n = 0
    local function try(pet)
        if not equipped[pet] then CallRemote(eq, "equipPet", pet) end
        n = n + 1
        return n >= count
    end
    for _, want in ipairs(names) do
        for _, sub in ipairs(folder:GetChildren()) do
            if sub:IsA("Folder") then
                for _, pet in ipairs(sub:GetChildren()) do
                    if pet.Name == want and try(pet) then return end
                end
            elseif sub.Name == want and try(sub) then
                return
            end
        end
    end
end

-- === CHAOS PACK ===
local CHAOS_HEALTH = { "Mighty Monster" }
local CHAOS_DAMAGE = { "Wild Wizard" }

local function EquipChaosPack(tipo)
    if tipo == "vida" then EquipPetsByName(CHAOS_HEALTH, 12)
    elseif tipo == "dano" then EquipPetsByName(CHAOS_DAMAGE, 12) end
end

-- === PET/AURA 2x RENACIMIENTOS ===
local boostWarned = false

-- Equipa hasta "count" pets/auras cuyo nombre (en minúsculas) cumpla matchFn
local function EquipOwned(matchFn, count)
    local folder = player:FindFirstChild("petsFolder")
    local eq = GetEquipRemote()
    if not folder or not eq then return 0 end
    local equipped = GetEquippedSet()
    local n, targets = 0, {}
    local function visit(item)
        if n < count and matchFn(string.lower(item.Name), item) then
            if not equipped[item] then CallRemote(eq, "equipPet", item) end
            n = n + 1
            targets[#targets + 1] = item
        end
    end
    for _, sub in ipairs(folder:GetChildren()) do
        visit(sub)
        if sub:IsA("Folder") then
            for _, it in ipairs(sub:GetChildren()) do visit(it) end
        end
    end
    return n, targets
end

-- true si alguno de los pets/auras dados ya figura como equipado
local function AnyEquipped(list)
    local set = GetEquippedSet()
    for _, p in ipairs(list) do
        if set[p] then return true end
    end
    return false
end

-- Un pet/aura es "de renacimientos" si lo dice el nombre o si su perksFolder tiene un perk con "rebirth"
local function IsRebirthItem(name, item)
    if string.find(name, "rebirth", 1, true) or string.find(name, "renac", 1, true) then return true end
    local pf = item and item:FindFirstChild("perksFolder")
    if pf then
        for _, c in ipairs(pf:GetChildren()) do
            if string.find(string.lower(c.Name), "rebirth", 1, true) then return true end
        end
    end
    return false
end

-- Auras (powerUpsFolder): se equipan con equipPowerUpEvent; se confirma con equippedPowerUp.
-- El formato exacto del remote (FireServer("equipPowerUp", aura)) NO está confirmado: si no se equipa, avisa.
local auraWarned = false
local function EquipRebirthAura()
    local folder = player:FindFirstChild("powerUpsFolder")
    local ev = player:FindFirstChild("equipPowerUpEvent")
    if not folder or not ev then return false end
    local current = player:FindFirstChild("equippedPowerUp")
    local function try(aura)
        if not IsRebirthItem(string.lower(aura.Name), aura) then return false end
        if current and current.Value == aura then return true end
        pcall(function() ev:FireServer("equipPowerUp", aura) end)
        task.wait(0.3)
        if current and current.Value ~= aura and not auraWarned then
            auraWarned = true
            Notify("Rebirth", "Encontré un aura de renacimientos pero el juego no la equipó (formato del remote sin confirmar).")
        end
        return true
    end
    for _, child in ipairs(folder:GetChildren()) do
        if child:IsA("Folder") then
            for _, aura in ipairs(child:GetChildren()) do
                if try(aura) then return true end
            end
        elseif try(child) then
            return true
        end
    end
    return false
end

-- Automático: equipa cualquier pet/aura de renacimientos (hasta 12 pets). Sin opciones.
-- Reintenta hasta 3 veces y espera a que el juego los marque como equipados antes de seguir.
local function EquipRebirthBoost()
    local found = 0
    for _ = 1, 3 do
        local n, targets = EquipOwned(IsRebirthItem, 12)
        found = n
        if n == 0 or AnyEquipped(targets) then break end
        task.wait(0.25)
        if AnyEquipped(targets) then break end
    end
    local auraOk = false
    pcall(function() auraOk = EquipRebirthAura() end)
    if found == 0 and not auraOk and not boostWarned then
        boostWarned = true
        Notify("Rebirth", "No se encontró ningún pet/aura de renacimientos en tu inventario.")
    end
    return found
end

-- === FAST PUNCH / SPAM PACK ===
local fastPunchRunning = false
local function StartFastPunch()
    if fastPunchRunning then return end
    fastPunchRunning = true
    task.spawn(function()
        while State.Alive and State.FastPunch do
            if (Perf.Ping or 0) <= 500 then -- se pausa si hay mucho lag
                local ev = GetMuscleEvent()
                if ev then
                    pcall(function()
                        for _ = 1, 6 do
                            ev:FireServer("punch", "leftHand")
                            ev:FireServer("punch", "rightHand")
                        end
                    end)
                end
                local char, hum = player.Character, GetHum()
                if char and hum and hum.Health > 0 then
                    local punch = char:FindFirstChild("Punch")
                    if not punch then
                        local bp = player:FindFirstChild("Backpack")
                        punch = bp and bp:FindFirstChild("Punch")
                        if punch then pcall(function() hum:EquipTool(punch) end) end
                    end
                    if punch and punch.Parent == char then pcall(function() punch:Activate() end) end
                end
            end
            task.wait(0.03)
        end
        fastPunchRunning = false
    end)
end

-- Mantiene equipado el pack elegido (Daño o Vida); no reenvía las pets que ya están puestas
local spamPackRunning = false
local function StartSpamPack()
    if spamPackRunning then return end
    spamPackRunning = true
    task.spawn(function()
        while State.Alive and State.SpamPack do
            pcall(EquipChaosPack, State.SpamPackType or "dano")
            task.wait(2)
        end
        spamPackRunning = false
    end)
end

-- === POSICIONES / TAGS ===
local function PosOf(inst)
    if not inst then return nil end
    if inst:IsA("BasePart") then return inst.Position end
    if inst:IsA("Attachment") then return inst.WorldPosition end
    if inst:IsA("Model") then
        local ok, cf = pcall(function() return inst:GetPivot() end)
        if ok and cf then return cf.Position end
        local pp = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
        return pp and pp.Position or nil
    end
    return nil
end

local function GetBossList()
    local list, seen = {}, {}
    local function add(c)
        if not seen[c] and State.BossSelection[c.Name] then
            seen[c] = true
            table.insert(list, c)
        end
    end
    local ev = Workspace:FindFirstChild("Events")
    local arena = ev and ev:FindFirstChild("BossArena")
    if arena then
        for _, c in ipairs(arena:GetChildren()) do
            if c:IsA("Model") then add(c) end
        end
    end
    for _, c in ipairs(CollectionService:GetTagged("BossEventBoss")) do add(c) end
    return list
end

local function GetBossHealth(boss)
    local s = boss:FindFirstChild("stats")
    local hp = s and s:FindFirstChild("Health")
    if hp and hp:IsA("ValueBase") and type(hp.Value) == "number" then return hp.Value end
    local hum = boss:FindFirstChildOfClass("Humanoid")
    if hum then return hum.Health end
end

local function MakeHitbox(boss)
    if not boss then return nil end
    local e = boss:FindFirstChild("Hitbox")
    if e and e:IsA("BasePart") then return e end
    local base = boss:FindFirstChild("BossDamageHitbox", true) or boss:FindFirstChild("HumanoidRootPart", true) or boss.PrimaryPart or boss:FindFirstChildWhichIsA("BasePart")
    if not base then return nil end
    local hb = Instance.new("Part")
    hb.Name = "Hitbox"; hb.Size = Vector3.new(12,12,12); hb.Transparency = 1; hb.CanCollide = false; hb.CanTouch = true
    hb.Massless = true; hb.Anchored = false; hb.CFrame = base.CFrame
    local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = hb; w.Parent = hb
    hb.Parent = boss
    return hb
end

-- === ATAQUE / BOSSES ===
local function AttackTarget(target, hitbox)
    local char = GetCharacter()
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum or hum.Health <= 0 then return end
    local bp = player:FindFirstChild("Backpack")
    local punch = char:FindFirstChild("Punch") or (bp and bp:FindFirstChild("Punch"))
    if punch and punch.Parent == bp then hum:EquipTool(punch) end
    local head = target:FindFirstChild("Head", true)
    local pos = head and head.Position or (hitbox.Position + Vector3.new(0, hitbox.Size.Y * 0.35, 0))
    hrp.CFrame = CFrame.lookAt(pos + Vector3.new(0, 8, 0), pos)
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.AssemblyAngularVelocity = Vector3.zero
    local lh, rh = char:FindFirstChild("LeftHand"), char:FindFirstChild("RightHand")
    if lh and rh then
        pcall(function()
            firetouchinterest(hitbox, rh, 0); firetouchinterest(hitbox, rh, 1)
            firetouchinterest(hitbox, lh, 0); firetouchinterest(hitbox, lh, 1)
        end)
    end
    FirePunch()
    if punch and punch.Parent == char then pcall(function() punch:Activate() end) end
end

local ChestSeen = setmetatable({}, { __mode = "k" })

local function FindChest()
    for _, c in ipairs(CollectionService:GetTagged("BossEventChest")) do
        if c:IsDescendantOf(Workspace) and not ChestSeen[c] then
            local p = c:FindFirstChild("bossChestPrompt", true)
            local part = p and p.Parent or c:FindFirstChildWhichIsA("BasePart", true)
            if part and part:IsA("BasePart") then return c, p, part end
        end
    end
end

local function ClaimChest(boss, prompt, part)
    ChestSeen[boss] = true
    task.wait(0.3)
    local hrp = GetHRP()
    if hrp and part.Parent then
        pcall(function()
            hrp.CFrame = CFrame.lookAt(part.Position + Vector3.new(0,3,4), part.Position)
            hrp.AssemblyLinearVelocity = Vector3.zero
        end)
    end
    task.wait(0.2)
    for _ = 1, 6 do
        if not State.AutoFarmBoss or not boss.Parent then break end
        local ok = false
        if prompt and prompt.Parent and type(fireproximityprompt) == "function" then ok = pcall(fireproximityprompt, prompt) end
        if not ok then
            pcall(function()
                VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
                task.wait(0.1)
                VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
            end)
        end
        task.wait(0.5)
    end
end

local function StartBossFarm()
    if State.AutoFarmBoss then return end
    State.AutoFarmBoss = true
    task.spawn(function()
        while State.Alive and State.AutoFarmBoss do
            pcall(function()
                local chest, prompt, part = FindChest()
                if chest and part then ClaimChest(chest, prompt, part); return end
                local hrp = GetHRP()
                local best, bestD = nil, math.huge
                for _, b in ipairs(GetBossList()) do
                    local hp = GetBossHealth(b)
                    if hp == nil or hp > 0 then
                        local base = b:FindFirstChild("BossDamageHitbox", true) or b.PrimaryPart or b:FindFirstChildWhichIsA("BasePart", true)
                        local d = (hrp and base) and (hrp.Position - base.Position).Magnitude or 0
                        if d < bestD then best = b; bestD = d end
                    end
                end
                if not best then return end
                local hb = best:FindFirstChild("BossDamageHitbox", true)
                if not (hb and hb:IsA("BasePart")) then hb = MakeHitbox(best) end
                if hb then AttackTarget(best, hb) end
            end)
            task.wait(0.02)
        end
    end)
end

-- === REBIRTH ===
local REBIRTH_PACK_PETS = {"Swift Samurai","Omega Overlord","Mythic Boss Pet","Legendary Boss Pet","Rainbow Boss Pet","Zeus Spark","Epic Boss Pet"}

local function DoRebirthLoop(flagKey, usePacks, fast)
    task.spawn(function()
        while State.Alive and State[flagKey] do
            if usePacks then pcall(function() EquipPetsByName(REBIRTH_PACK_PETS, 12) end) end
            if State.RebirthBoost then pcall(EquipRebirthBoost) end
            task.wait(fast and 0.1 or 0.5)
            local need = GetRequiredStrength(select(2, GetStats()))
            while GetStats() < need and State[flagKey] do
                FireRep(fast and 100 or 31)
                task.wait(fast and 0.01 or 0.05)
            end
            if not State[flagKey] then break end
            local _, before = GetStats()
            local rEvents = RS:FindFirstChild("rEvents")
            local rr = rEvents and rEvents:FindFirstChild("rebirthRemote")
            if not rr then break end
            local attempts = 0
            repeat
                pcall(function() rr:InvokeServer("rebirthRequest") end)
                task.wait(fast and 0.1 or 0.3)
                attempts = attempts + 1
            until select(2, GetStats()) > before or not State[flagKey] or attempts > 20
            if State.ReequipWeightAfterRebirth then
                task.wait(0.5)
                pcall(EquipWeightOnce)
            end
            task.wait(fast and 0.3 or 1)
        end
    end)
end

-- === CONTADOR DE RENAS ===
local RebirthCounter = { Start = nil, Last = nil, Reb = nil }
local function UpdateRebirthCounter()
    local _, reb = GetStats()
    if RebirthCounter.Reb == nil then
        RebirthCounter.Reb = reb
        RebirthCounter.Start = tick()
        RebirthCounter.Last = tick()
    elseif reb > RebirthCounter.Reb then
        RebirthCounter.Reb = reb
        RebirthCounter.Last = tick()
    end
end

-- === JUGADORES / KILL ===
local function IsWhitelisted(plr)
    if State.AutoWhitelistFriends and player:IsFriendsWith(plr.UserId) then return true end
    return State.AutoKillWhitelist[plr.UserId] == true
end

local killThread = nil
local function StartAutoKill()
    if killThread then return end
    killThread = task.spawn(function()
        while State.Alive and (State.AutoKill or State.KillTargetEnabled) do
            pcall(function()
                local char = GetCharacter()
                local hrp = char and char:FindFirstChild("HumanoidRootPart")
                if not hrp then return end

                -- Target Kill primero
                if State.KillTargetEnabled and State.KillTarget then
                    local targetPlr = Players:FindFirstChild(State.KillTarget)
                    if targetPlr and targetPlr.Character and targetPlr ~= player then
                        local thrp = targetPlr.Character:FindFirstChild("HumanoidRootPart")
                        local hum = targetPlr.Character:FindFirstChildOfClass("Humanoid")
                        if thrp and hum and hum.Health > 0 then
                            hrp.CFrame = thrp.CFrame * CFrame.new(0, 0, 2)
                            task.wait(0.05)
                            if hum.Health > 0 then
                                FirePunch()
                                local punch = char:FindFirstChild("Punch") or (player:FindFirstChild("Backpack") and player.Backpack:FindFirstChild("Punch"))
                                if punch and punch.Parent == char then pcall(function() punch:Activate() end) end
                            end
                            return
                        end
                    end
                end

                -- Auto Kill normal
                if State.AutoKill then
                    for _, plr in ipairs(Players:GetPlayers()) do
                        if plr ~= player and not IsWhitelisted(plr) and plr.Character then
                            local thrp = plr.Character:FindFirstChild("HumanoidRootPart")
                            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                            if thrp and hum and hum.Health > 0 then
                                hrp.CFrame = thrp.CFrame * CFrame.new(0, 0, 2)
                                task.wait(0.05)
                                if hum.Health > 0 then
                                    FirePunch()
                                    local punch = char:FindFirstChild("Punch") or (player:FindFirstChild("Backpack") and player.Backpack:FindFirstChild("Punch"))
                                    if punch and punch.Parent == char then pcall(function() punch:Activate() end) end
                                end
                                break
                            end
                        end
                    end
                end
            end)
            task.wait(0.1)
        end
        killThread = nil
    end)
end

-- === EVENTO DE NAVIDAD (SIN LÓGICA CONFIRMADA) ===
-- El escaneo del Workspace se cachea 10 s (antes se hacía cada segundo) y
-- se ignoran objetos que pertenecen al personaje de cualquier jugador.
local xmasCache, xmasLast = {}, -100

local function IsInAnyCharacter(obj)
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character and obj:IsDescendantOf(p.Character) then return true end
    end
    return false
end

local function FindChristmasObjects()
    local now = os.clock()
    if now - xmasLast >= 10 then
        xmasLast = now
        xmasCache = {}
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("Model") or obj:IsA("BasePart") then
                local n = string.lower(obj.Name)
                if (string.find(n, "christmas", 1, true) or string.find(n, "gift", 1, true)
                    or string.find(n, "navidad", 1, true) or string.find(n, "santa", 1, true))
                    and not IsInAnyCharacter(obj) then
                    xmasCache[#xmasCache + 1] = obj
                end
            end
        end
    end
    return xmasCache
end

local christmasThread = nil
local function StartChristmas()
    if christmasThread then return end
    christmasThread = task.spawn(function()
        while State.Alive and (State.AutoChristmasBoss or State.AutoChristmasSpots) do
            pcall(function()
                local hrp = GetHRP()
                if not hrp then return end
                -- va al objeto vigente más cercano
                local bestPos, bestD = nil, math.huge
                for _, obj in ipairs(FindChristmasObjects()) do
                    if obj.Parent then
                        local pos = PosOf(obj)
                        if pos then
                            local d = (hrp.Position - pos).Magnitude
                            if d < bestD then bestPos, bestD = pos, d end
                        end
                    end
                end
                if bestPos then
                    hrp.CFrame = CFrame.new(bestPos + Vector3.new(0, 5, 0))
                    hrp.AssemblyLinearVelocity = Vector3.zero
                end
            end)
            task.wait(1)
        end
        christmasThread = nil
    end)
end

-- === BARRAS DE VIDA (jugadores, no bosses) ===
local healthGui = Instance.new("ScreenGui")
healthGui.Name = "IsaiasHealthBars"
healthGui.ResetOnSpawn = false
healthGui.Parent = player:WaitForChild("PlayerGui")

local healthBars = {}

local function RemoveHealthBar(plr)
    local data = healthBars[plr]
    if data and data.gui then pcall(function() data.gui:Destroy() end) end
    healthBars[plr] = nil
end

local function CreateHealthBar(plr)
    if not plr or plr == player then return end
    local char = plr.Character
    local head = char and char:FindFirstChild("Head")
    if not head then return end
    local old = healthBars[plr]
    if old and old.gui and old.gui.Parent == head then return end
    RemoveHealthBar(plr)

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "HPBar"
    billboard.Adornee = head
    billboard.Size = UDim2.new(4, 0, 0.5, 0)
    billboard.StudsOffset = Vector3.new(0, 2.5, 0)
    billboard.AlwaysOnTop = true
    billboard.Parent = head

    local bg = Instance.new("Frame")
    bg.Size = UDim2.new(1, 0, 1, 0)
    bg.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    bg.BorderSizePixel = 0
    bg.Parent = billboard

    local fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.Size = UDim2.new(1, 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(0, 200, 0)
    fill.BorderSizePixel = 0
    fill.Parent = bg

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.fromRGB(255, 255, 255)
    label.TextStrokeTransparency = 0.5
    label.TextScaled = true
    label.Font = Enum.Font.GothamBold
    label.Text = plr.Name
    label.Parent = bg

    healthBars[plr] = { gui = billboard, fill = fill, label = label }
end

local function UpdateHealthBars()
    if not State.ShowHealth then return end
    for plr, data in pairs(healthBars) do
        if not plr.Parent or not data.gui or not data.gui.Parent then
            RemoveHealthBar(plr) -- barra huérfana (jugador salió o murió)
        else
            local char = plr.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum and data.fill then
                local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
                data.fill.Size = UDim2.new(ratio, 0, 1, 0)
                data.fill.BackgroundColor3 = Color3.fromRGB(255 * (1 - ratio), 200 * ratio, 0)
                data.label.Text = string.format("%s [%d/%d]", plr.Name, math.floor(hum.Health), math.floor(hum.MaxHealth))
            end
        end
    end
end

local function RefreshHealthBars()
    for plr in pairs(healthBars) do
        if not plr.Parent or not plr.Character then RemoveHealthBar(plr) end
    end
    if State.ShowHealth then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player and plr.Character then CreateHealthBar(plr) end
        end
    end
end

-- Conecta a TODOS los jugadores (los que ya estaban y los nuevos) para recrear la barra al reaparecer
local function HookPlayerHealth(plr)
    if plr == player then return end
    Track(plr.CharacterAdded:Connect(function(char)
        RemoveHealthBar(plr)
        if not State.ShowHealth then return end
        char:WaitForChild("Head", 5)
        task.wait(0.2)
        CreateHealthBar(plr)
    end))
end
for _, plr in ipairs(Players:GetPlayers()) do HookPlayerHealth(plr) end
Track(Players.PlayerAdded:Connect(HookPlayerHealth))
Track(Players.PlayerRemoving:Connect(RemoveHealthBar))
Track(RunService.Heartbeat:Connect(function()
    if State.ShowHealth then UpdateHealthBars() end
end))

-- === ANTI LAG ===
local antiLagThread = nil
local function StartAntiLag()
    if antiLagThread then return end
    antiLagThread = task.spawn(function()
        while State.Alive and State.AntiLag do
            pcall(function()
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if obj:IsA("ParticleEmitter") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
                        obj.Enabled = false
                    elseif obj:IsA("BasePart") and obj.Material == Enum.Material.Neon and obj.Transparency < 1 then
                        obj.Material = Enum.Material.SmoothPlastic
                    end
                end
                for _, light in ipairs(Lighting:GetChildren()) do
                    if light:IsA("BlurEffect") or light:IsA("BloomEffect") or light:IsA("SunRaysEffect") then
                        light.Enabled = false
                    end
                end
            end)
            task.wait(5)
        end
        antiLagThread = nil
    end)
end

-- === TELEPORT A PORTALES ===
local PORTAL = { Saved = nil }
local function SavePortalPos()
    local hrp = GetHRP()
    if hrp then
        PORTAL.Saved = hrp.CFrame
        Notify("Portal", "Posición guardada.")
    end
end
local function TeleportToPortal()
    local hrp = GetHRP()
    if hrp and PORTAL.Saved then
        hrp.CFrame = PORTAL.Saved
        hrp.AssemblyLinearVelocity = Vector3.zero
        Notify("Portal", "Teletransportado.")
    else
        Notify("Portal", "Primero guarda una posición.")
    end
end

-- === GIMNASIO CERO ===
local GYM = { Saved = nil }
local function SaveGymPos()
    local hrp = GetHRP()
    if hrp then
        GYM.Saved = hrp.CFrame
        Notify("Gimnasio", "Posición guardada.")
    end
end
local function TeleportToGym()
    local hrp = GetHRP()
    if hrp and GYM.Saved then
        hrp.CFrame = GYM.Saved
        hrp.AssemblyLinearVelocity = Vector3.zero
        Notify("Gimnasio", "Teletransportado al gimnasio cero.")
    else
        Notify("Gimnasio", "Primero guarda una posición.")
    end
end

-- === OPTIMIZAR RENDIMIENTO ===
local PERF = { Original = {} }
local function OptimizeGraphics()
    if State.LowGraphics then return end
    State.LowGraphics = true
    pcall(function()
        for _, v in ipairs(Lighting:GetDescendants()) do
            if v:IsA("PostEffect") then
                PERF.Original[v] = v.Enabled
                v.Enabled = false
            end
        end
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
    end)
    Notify("Rendimiento", "Gráficos bajados al mínimo.")
end
local function RestoreGraphics()
    if not State.LowGraphics then return end
    State.LowGraphics = false
    pcall(function()
        for v, enabled in pairs(PERF.Original) do
            if v and v.Parent then v.Enabled = enabled end
        end
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level21
    end)
    Notify("Rendimiento", "Gráficos restaurados.")
end

-- === UI (pestañas) ===
local Window
local okW, errW = pcall(function()
    Window = library:CreateWindow({
        Title = "ISAÍAS HUB PRIV v2",
        Subtitle = "Créditos: Isaías | Elerium v2",
        Icon = "skull",
        Size = UDim2.fromOffset(620, 480),
    })
end)
if not okW then warn("[Hub] CreateWindow falló: " .. tostring(errW)) end

local function SafeCall(fn, ...)
    local ok, res = pcall(fn, ...)
    if not ok then warn("[Hub UI] " .. tostring(res)) end
    return ok and res or nil
end

if Window then
    -- Pestaña: FARM & REPS
    local tabFarm = SafeCall(function() return Window:Tab({ Title = "Farm & Reps", Icon = "dumbbell" }) end)
    if tabFarm then
        SafeCall(function() tabFarm:Dropdown({
            Title = "Velocidad de Reps",
            Values = { "Normal", "Fast", "Ultra" },
            Value = "Normal",
            Callback = function(o)
                State.RepMode = (o == "Fast" and "fast") or (o == "Ultra" and "ultra") or "normal"
            end,
        }) end)
        SafeCall(function() tabFarm:Toggle({
            Title = "Auto Rep Farm",
            Value = false,
            Callback = function(e) if e then StartAutoRep() else StopAutoRep() end end,
        }) end)
        SafeCall(function() tabFarm:Toggle({
            Title = "Auto Equipar Pesa",
            Value = false,
            Callback = function(e)
                State.AutoEquipWeight = e
                if e then
                    task.spawn(function()
                        while State.Alive and State.AutoEquipWeight do
                            pcall(EquipWeightOnce)
                            task.wait(1)
                        end
                    end)
                end
            end,
        }) end)
    end

    -- Pestaña: REBIRTHS
    local tabReb = SafeCall(function() return Window:Tab({ Title = "Rebirths", Icon = "refresh-cw" }) end)
    if tabReb then
        SafeCall(function() tabReb:Toggle({
            Title = "Auto Rebirth Normal",
            Value = false,
            Callback = function(e) State.AutoFarmingNormal = e; if e then DoRebirthLoop("AutoFarmingNormal", false, false) end end,
        }) end)
        SafeCall(function() tabReb:Toggle({
            Title = "Auto Rebirth Packs",
            Value = false,
            Callback = function(e) State.AutoFarmingRebirth = e; if e then DoRebirthLoop("AutoFarmingRebirth", true, false) end end,
        }) end)
        SafeCall(function() tabReb:Toggle({
            Title = "⚡ Fast Rebirth",
            Value = false,
            Callback = function(e) State.FastRebirth = e; if e then DoRebirthLoop("FastRebirth", true, true) end end,
        }) end)
        SafeCall(function() tabReb:Toggle({
            Title = "Reequipar pesa al renacer",
            Value = true,
            Callback = function(e) State.ReequipWeightAfterRebirth = e end,
        }) end)
        SafeCall(function() tabReb:Toggle({
            Title = "Pet/Aura 2x renacimientos",
            Value = true,
            Callback = function(e) State.RebirthBoost = e end,
        }) end)
    end

    -- Pestaña: PETS
    local tabPets = SafeCall(function() return Window:Tab({ Title = "Pets", Icon = "paw-print" }) end)
    if tabPets then
        SafeCall(function() tabPets:Input({
            Title = "Mascotas a vender (separadas por coma)",
            Value = "",
            Callback = function(txt) State.AutoSell.SelectedPets = ParseNames(txt) end,
        }) end)
        SafeCall(function() tabPets:Toggle({
            Title = "Mantener 1 por tipo",
            Value = false,
            Callback = function(e) State.AutoSell.KeepOnePerType = e end,
        }) end)
        SafeCall(function() tabPets:Toggle({
            Title = "AUTO SELL",
            Value = false,
            Callback = function(e) if e then StartAutoSell() else State.AutoSell.Enabled = false end end,
        }) end)
        SafeCall(function() tabPets:Input({
            Title = "Mascotas a evolucionar (separadas por coma)",
            Value = "",
            Callback = function(txt) State.AutoEvo.SelectedPets = ParseNames(txt) end,
        }) end)
        SafeCall(function() tabPets:Toggle({
            Title = "AUTO EVO",
            Value = false,
            Callback = function(e) if e then StartAutoEvo() else State.AutoEvo.Enabled = false end end,
        }) end)
    end

    -- Pestaña: CHAOS PACK
    -- Los dos packs son excluyentes: encender uno cambia el tipo activo, y
    -- apagar un toggle solo detiene el bucle si ese pack era el activo.
    local tabChaos = SafeCall(function() return Window:Tab({ Title = "Pack del Caos", Icon = "flame" }) end)
    if tabChaos then
        SafeCall(function() tabChaos:Toggle({
            Title = "Equipar Pack Vida (Mighty Monster)",
            Value = false,
            Callback = function(e)
                if e then
                    State.SpamPackType = "vida"; State.SpamPack = true; StartSpamPack()
                elseif State.SpamPackType == "vida" then
                    State.SpamPack = false
                end
            end,
        }) end)
        SafeCall(function() tabChaos:Toggle({
            Title = "Equipar Pack Daño (Wild Wizard)",
            Value = false,
            Callback = function(e)
                if e then
                    State.SpamPackType = "dano"; State.SpamPack = true; StartSpamPack()
                elseif State.SpamPackType == "dano" then
                    State.SpamPack = false
                end
            end,
        }) end)
        SafeCall(function() tabChaos:Button({
            Title = "Equipar Vida una vez",
            Callback = function() pcall(function() EquipChaosPack("vida") end) end,
        }) end)
        SafeCall(function() tabChaos:Button({
            Title = "Equipar Daño una vez",
            Callback = function() pcall(function() EquipChaosPack("dano") end) end,
        }) end)
    end

    -- Pestaña: KILLS & BRAWL
    local tabKills = SafeCall(function() return Window:Tab({ Title = "Kills & Brawl", Icon = "skull" }) end)
    if tabKills then
        SafeCall(function() tabKills:Toggle({
            Title = "Auto Kill Jugadores",
            Value = false,
            Callback = function(e) State.AutoKill = e; if e then StartAutoKill() end end,
        }) end)
        SafeCall(function() tabKills:Toggle({
            Title = "Whitelist automática (amigos)",
            Value = true,
            Callback = function(e) State.AutoWhitelistFriends = e end,
        }) end)
        SafeCall(function() tabKills:Input({
            Title = "Nombre del objetivo (Target Kill)",
            Value = "",
            Callback = function(txt) State.KillTarget = (txt ~= "" and txt) or nil end,
        }) end)
        SafeCall(function() tabKills:Toggle({
            Title = "🎯 Target Kill",
            Value = false,
            Callback = function(e) State.KillTargetEnabled = e; if e then StartAutoKill() end end,
        }) end)
        SafeCall(function() tabKills:Toggle({
            Title = "Fast Punch",
            Value = false,
            Callback = function(e) State.FastPunch = e; if e then StartFastPunch() end end,
        }) end)
    end

    -- Pestaña: JUGADOR
    local tabPlayer = SafeCall(function() return Window:Tab({ Title = "Jugador", Icon = "user" }) end)
    if tabPlayer then
        SafeCall(function() tabPlayer:Slider({
            Title = "Velocidad",
            Value = 16, Min = 16, Max = 250,
            Callback = function(v) State.WalkSpeed = v; ApplyMovement() end,
        }) end)
        SafeCall(function() tabPlayer:Slider({
            Title = "Salto",
            Value = 50, Min = 50, Max = 300,
            Callback = function(v) State.JumpPower = v; ApplyMovement() end,
        }) end)
        SafeCall(function() tabPlayer:Toggle({
            Title = "Noclip",
            Value = false,
            Callback = function(e) State.Noclip = e end,
        }) end)
        SafeCall(function() tabPlayer:Toggle({
            Title = "Salto Infinito",
            Value = false,
            Callback = function(e) State.InfJump = e end,
        }) end)
        SafeCall(function() tabPlayer:Toggle({
            Title = "Anti-AFK",
            Value = true,
            Callback = function(e) State.AntiAFK = e end,
        }) end)
        SafeCall(function() tabPlayer:Toggle({
            Title = "Mostrar barras de vida",
            Value = false,
            Callback = function(e)
                State.ShowHealth = e
                if e then RefreshHealthBars()
                else for plr in pairs(healthBars) do RemoveHealthBar(plr) end end
            end,
        }) end)
        SafeCall(function() tabPlayer:Toggle({
            Title = "Anti Lag",
            Value = false,
            Callback = function(e) State.AntiLag = e; if e then StartAntiLag() end end,
        }) end)
        SafeCall(function() tabPlayer:Button({
            Title = "Optimizar rendimiento",
            Callback = OptimizeGraphics,
        }) end)
        SafeCall(function() tabPlayer:Button({
            Title = "Restaurar gráficos",
            Callback = RestoreGraphics,
        }) end)
    end

    -- Pestaña: UTILIDADES
    local tabUtil = SafeCall(function() return Window:Tab({ Title = "Utilidades", Icon = "wrench" }) end)
    if tabUtil then
        SafeCall(function() tabUtil:Button({
            Title = "Guardar posición del portal",
            Callback = SavePortalPos,
        }) end)
        SafeCall(function() tabUtil:Button({
            Title = "Ir al portal",
            Callback = TeleportToPortal,
        }) end)
        SafeCall(function() tabUtil:Button({
            Title = "Guardar posición del gimnasio cero",
            Callback = SaveGymPos,
        }) end)
        SafeCall(function() tabUtil:Button({
            Title = "Ir al gimnasio cero",
            Callback = TeleportToGym,
        }) end)
        SafeCall(function() tabUtil:Toggle({
            Title = "Auto Girar Ruleta",
            Value = false,
            Callback = function(e) State.AutoSpinWheel = e end,
        }) end)
    end

    -- Pestaña: EVENTO NAVIDAD (sin lógica remota confirmada)
    local tabXmas = SafeCall(function() return Window:Tab({ Title = "Evento Navidad", Icon = "gift" }) end)
    if tabXmas then
        SafeCall(function() tabXmas:Toggle({
            Title = "Auto Christmas Boss (solo teletransporte)",
            Value = false,
            Callback = function(e) State.AutoChristmasBoss = e; if e then StartChristmas() end end,
        }) end)
        SafeCall(function() tabXmas:Toggle({
            Title = "Auto Christmas Spots (solo teletransporte)",
            Value = false,
            Callback = function(e) State.AutoChristmasSpots = e; if e then StartChristmas() end end,
        }) end)
    end
end

-- === CONEXIONES y bucles ===
-- Noclip + InfJump
Track(RunService.Stepped:Connect(function()
    if State.Noclip then
        local char = player.Character
        if char then
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
        end
    end
end))

Track(UIS.JumpRequest:Connect(function()
    if State.InfJump then
        local hum = GetHum()
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end))

-- Anti-AFK
Track(player.Idled:Connect(function()
    if State.AntiAFK then
        pcall(function() VU:CaptureController(); VU:ClickButton2(Vector2.new()) end)
    end
end))

-- FPS / Ping / Contador de renas
local lastFpsTime = tick()
local lastFrames = 0
Track(RunService.Heartbeat:Connect(function()
    local now = tick()
    if now - lastFpsTime >= 1 then
        Perf.Fps = frames - lastFrames
        lastFrames = frames
        lastFpsTime = now
        Perf.Ping = ReadPing()
        UpdateRebirthCounter()
    end
end))

-- Auto Spin Wheel
task.spawn(function()
    while State.Alive do
        if State.AutoSpinWheel then
            pcall(function()
                local r = RS:FindFirstChild("rEvents")
                local rf = r and r:FindFirstChild("openFortuneWheelRemote")
                if rf then rf:InvokeServer("openFortuneWheel") end
            end)
        end
        task.wait(0.5)
    end
end)

-- === DESTROY ===
env.IsaiasHubDestroy = function()
    State.Alive = false
    for _, c in ipairs(Connections) do
        pcall(function() c:Disconnect() end)
    end
    for plr in pairs(healthBars) do RemoveHealthBar(plr) end
    pcall(function() healthGui:Destroy() end)
    pcall(function() if Window and Window.Destroy then Window:Destroy() end end)
    pcall(function() if library and library.Unload then library:Unload() end end)
    env.IsaiasHubDestroy = nil
    Notify("Hub", "Script detenido correctamente.")
end

Track(player.AncestryChanged:Connect(function()
    if not player:IsDescendantOf(game) then
        pcall(env.IsaiasHubDestroy)
    end
end))

Notify("ISAÍAS HUB PRIV v2", "Cargado correctamente. Créditos: Isaías.")
