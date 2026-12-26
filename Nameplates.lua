-- BigDebuffs: nameplates
--
-- Nameplate support by Schaka.
--
-- The 3.3.5a client never tells which unit a nameplate belongs to. A plate is matched to a unit the
-- player already has a token for (target, focus, arena, group...) by comparing what the plate shows:
-- the name, the health and, to discard Mirror Images, the color of the health bar.

local _, addon = ...

local BigDebuffs = BigDebuffs
local LibSharedMedia = LibStub("LibSharedMedia-3.0")

local WorldFrame = WorldFrame
local GetTime = GetTime
local UnitExists, UnitIsPlayer, UnitIsUnit, UnitCanAttack = UnitExists, UnitIsPlayer, UnitIsUnit, UnitCanAttack
local UnitName, UnitHealth, UnitHealthMax = UnitName, UnitHealth, UnitHealthMax
local abs, floor, max, format = math.abs, math.floor, math.max, string.format

local UPDATE_INTERVAL = 0.1 -- Match plates to units and read their auras
local SCAN_INTERVAL = 2     -- Look for new plates even if the number of frames did not change
local TIMER_INTERVAL = 0.033 -- Redraw the swipe
local HEALTH_TOLERANCE = 5

local DEFAULT_FONT = "Fonts\\FRIZQT__.TTF"

-- Any of these identifies a native nameplate
local NAMEPLATE_TEXTURES = {
    ["Interface\\TargetingFrame\\UI-TargetingFrame-Flash"] = true,
    ["Interface\\Tooltips\\Nameplate-Border"] = true,
}

-- In order of preference. The last three don't get reliable UNIT_AURA events, so a plate only uses
-- them when no other unit matches, and their icons wait for the next update.
local UNITS = { "target", "focus" }
local ARENA_UNITS = {}
for i = 1, 5 do
    ARENA_UNITS[i] = "arena" .. i
    tinsert(UNITS, ARENA_UNITS[i])
end
for i = 1, 4 do tinsert(UNITS, "party" .. i) end
for i = 1, 40 do tinsert(UNITS, "raid" .. i) end
tinsert(UNITS, "targettarget")
tinsert(UNITS, "mouseover")
tinsert(UNITS, "mouseovertarget")

--------------------------------------------------------------------------------
-- Native pieces of a plate
--------------------------------------------------------------------------------

-- Nameplates are never destroyed, so each one has to be recognized only once.
local plates = {} -- [plate] = { content = frame, healthBar = StatusBar, nameRegion = FontString }

-- ZaintPlates and MoveNameplates move the native pieces to a container of their own.
local function GetContent(plate)
    return plate.MoveNameplatesVisual or plate
end

local function IsNameplate(frame)
    if frame:GetName() then return false end
    for _, region in ipairs({ GetContent(frame):GetRegions() }) do
        if region:GetObjectType() == "Texture" and NAMEPLATE_TEXTURES[region:GetTexture() or ""] then
            return true
        end
    end
    return false
end

local function FindNewPlates()
    for _, frame in ipairs({ WorldFrame:GetChildren() }) do
        if not plates[frame] and IsNameplate(frame) then
            plates[frame] = {}
        end
    end
end

-- What was found before is only valid while the pieces stay in the same container.
local function GetParts(plate)
    local parts, content = plates[plate], GetContent(plate)
    if parts.content ~= content then
        parts.content, parts.healthBar, parts.nameRegion = content, nil, nil
    end
    return parts, content
end

local function GetHealthBar(plate)
    local parts, content = GetParts(plate)
    if not parts.healthBar then
        for _, child in ipairs({ content:GetChildren() }) do
            if child:GetObjectType() == "StatusBar" then
                parts.healthBar = child
                break
            end
        end
    end
    return parts.healthBar
end

local function GetNameRegion(plate)
    -- Other addons may publish the region that holds the name
    if plate.npNameTextProxy and plate.npNameTextProxy.GetText then return plate.npNameTextProxy end
    if plate.defaultNameText and plate.defaultNameText.GetText then return plate.defaultNameText end

    local parts, content = GetParts(plate)
    if parts.nameRegion then return parts.nameRegion end

    local first
    for _, region in ipairs({ content:GetRegions() }) do
        if region:GetObjectType() == "FontString" then
            first = first or region
            local text = region:GetText()
            -- Skip the level
            if text and text ~= "" and not text:match("^[%d?%s]+$") then
                if region == first then parts.nameRegion = region end
                return region
            end
        end
    end
    return first
end

--------------------------------------------------------------------------------
-- Matching plates to units
--------------------------------------------------------------------------------

-- Units that may show an icon in this update
local knownUnits, knownNames, numKnown = {}, {}, 0

local function CanShowIcon(unit)
    local config = BigDebuffs.db.profile.nameplates
    if UnitIsUnit("player", unit) then return false end
    if not UnitIsPlayer(unit) and not config.npc then return false end
    if UnitCanAttack("player", unit) then return config.enemy end
    return config.friendly
end

local function CollectUnits()
    numKnown = 0
    for i = 1, #UNITS do
        local unit = UNITS[i]
        if UnitExists(unit) and CanShowIcon(unit) then
            numKnown = numKnown + 1
            knownUnits[numKnown] = unit
            knownNames[numKnown] = UnitName(unit)
        end
    end
end

local function MaxHealthMatches(healthBar, unit)
    local _, plateMax = healthBar:GetMinMaxValues()
    return abs((plateMax or 0) - UnitHealthMax(unit)) <= HEALTH_TOLERANCE
end

local function HealthMatches(healthBar, unit)
    return MaxHealthMatches(healthBar, unit) and
        abs((healthBar:GetValue() or 0) - UnitHealth(unit)) <= HEALTH_TOLERANCE
end

-- Mirror Images share the name of the mage. With "Class Colors in Nameplates" the mage's plate has
-- the class color and the images stay red. Without it every enemy is red and this tells nothing.
local function LooksLikeMirrorImage(healthBar, unit)
    if GetCVar("ShowClassColorInNameplate") ~= "1" then return false end
    if not UnitIsPlayer(unit) or not UnitCanAttack("player", unit) then return false end
    local red, green, blue = healthBar:GetStatusBarColor()
    return red > 0.99 and green < 0.01 and blue < 0.01
end

-- Creatures often share name and health. When the plate can't be told apart, no icon is better than
-- an icon over the wrong creature.
local function IsOnlyCandidate(plate, unit, name)
    -- The client dims every plate but the target's
    local isTarget = UnitIsUnit(unit, "target")
    if isTarget and plate:GetAlpha() < 0.99 then return false end

    for other in pairs(plates) do
        if other ~= plate and other:IsShown() and not (isTarget and other:GetAlpha() < 0.99) then
            local healthBar, nameRegion = GetHealthBar(other), GetNameRegion(other)
            if healthBar and nameRegion and nameRegion:GetText() == name and HealthMatches(healthBar, unit) then
                return false
            end
        end
    end
    return true
end

local function FindUnit(plate, healthBar)
    local nameRegion = GetNameRegion(plate)
    local name = nameRegion and nameRegion:GetText()
    if not name or name == "" then return end

    -- Arena addons may write the opponent's number instead of the name
    local arenaUnit = ARENA_UNITS[tonumber(name)]
    if arenaUnit then
        if IsActiveBattlefieldArena() and UnitExists(arenaUnit) and UnitIsPlayer(arenaUnit) and
            not UnitIsDead(arenaUnit) and CanShowIcon(arenaUnit) and
            MaxHealthMatches(healthBar, arenaUnit) and not LooksLikeMirrorImage(healthBar, arenaUnit)
        then
            return arenaUnit
        end
        return
    end

    -- Players from other realms are shown as "Name (*)"
    local ownName = name:match("^(.-)%s*%(%*%)$") or name
    for i = 1, numKnown do
        local unit = knownUnits[i]
        if knownNames[i] == ownName and HealthMatches(healthBar, unit) and
            not LooksLikeMirrorImage(healthBar, unit) and
            (UnitIsPlayer(unit) or IsOnlyCandidate(plate, unit, name))
        then
            return unit
        end
    end
end

--------------------------------------------------------------------------------
-- Swipe and countdown
--------------------------------------------------------------------------------

local SWIPE_TEXTURE = "Interface\\AddOns\\BigDebuffs\\swipe.tga"
local SWIPE_GRID = 32                       -- 32x32 cells of 32x32 pixels
local SWIPE_LAST_CELL = SWIPE_GRID * SWIPE_GRID - 1
local SWIPE_INSET = 0.5 / 1024              -- Half a pixel, so a cell never bleeds into the next

local function FormatCountdown(seconds)
    if seconds < 60 then
        return tostring(floor(seconds))
    elseif seconds < 120 then
        return format("%d:%02d", floor(seconds / 60), floor(seconds % 60))
    end
    return floor(seconds / 60) .. "m"
end

local function SetSwipeCell(texture, cell)
    local column, row = cell % SWIPE_GRID, floor(cell / SWIPE_GRID)
    texture:SetTexCoord(
        column / SWIPE_GRID + SWIPE_INSET, (column + 1) / SWIPE_GRID - SWIPE_INSET,
        row / SWIPE_GRID + SWIPE_INSET, (row + 1) / SWIPE_GRID - SWIPE_INSET
    )
end

local function UpdateTimer(button)
    local remaining = button.expires - GetTime()

    -- Permanent aura, or one that is about to be removed: just the icon
    if remaining <= 0 then
        button.text:Hide()
        button.swipeTexture:Hide()
        return
    end

    if button.showCountdown then
        local second = floor(remaining)
        if button.shownSecond ~= second then
            button.shownSecond = second
            button.text:SetText(FormatCountdown(remaining))
        end
        button.text:Show()
    else
        button.text:Hide()
    end

    local cell = floor((1 - remaining / button.duration) * SWIPE_LAST_CELL)
    if button.swipeCell ~= cell then
        button.swipeCell = cell
        SetSwipeCell(button.swipeTexture, cell)
    end
    button.swipeTexture:Show()
end

local function SetTimer(button, expires, duration)
    if button.expires == expires and button.auraDuration == duration then return end
    button.expires, button.auraDuration = expires, duration
    -- The swipe can't start before its first cell
    button.duration = max(duration, expires - GetTime())
    UpdateTimer(button)
end

-- The client loads a texture the first time it is drawn. For one this big that is a small freeze, so
-- draw it once, invisible, behind the loading screen instead of in the middle of a fight.
local function PreloadSwipe()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("BACKGROUND")
    frame:SetSize(64, 64)
    frame:SetPoint("CENTER")

    local texture = frame:CreateTexture(nil, "ARTWORK")
    texture:SetAllPoints(frame)
    texture:SetAlpha(0)
    texture:SetTexture(SWIPE_TEXTURE)

    local drawn = 0
    frame:SetScript("OnUpdate", function(self)
        drawn = drawn + 1
        if drawn >= 2 then
            self:SetScript("OnUpdate", nil)
            self:Hide()
        end
    end)
end

--------------------------------------------------------------------------------
-- Icon
--------------------------------------------------------------------------------

BigDebuffs.Nameplates = {} -- [unit] = button of the plate that shows it

local function Button_OnUpdate(self, elapsed)
    self.elapsed = self.elapsed + elapsed
    if self.elapsed < TIMER_INTERVAL then return end
    self.elapsed = 0
    UpdateTimer(self)
end

local function Button_OnLeave(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

local function HideButton(button)
    Button_OnLeave(button)
    button:Hide()
    button.current = nil
end

local function ReleasePlate(plate)
    local button = plate.BigDebuffs
    if not button or not button.unit then return end
    if BigDebuffs.Nameplates[button.unit] == button then
        BigDebuffs.Nameplates[button.unit] = nil
    end
    button.unit = nil
    HideButton(button)
end

-- ZaintPlates looks for the button in plate.BigDebuffs, moves it to its own frames and replaces
-- button.anchor while BigDebuffs:AttachNameplate runs.
local function CreateButton(plate)
    local button = CreateFrame("Button", nil, GetContent(plate))
    button:Hide()
    button:EnableMouse(false)
    button:SetFrameStrata("HIGH")

    button.icon = button:CreateTexture(nil, "BACKGROUND")
    button.icon:SetAllPoints(button)

    button.swipeTexture = button:CreateTexture(nil, "ARTWORK")
    button.swipeTexture:SetAllPoints(button)
    button.swipeTexture:SetTexture(SWIPE_TEXTURE)
    button.swipeTexture:SetVertexColor(1, 1, 1, 0.9)
    button.swipeTexture:SetBlendMode("BLEND")

    button.text = button:CreateFontString(nil, "OVERLAY")
    button.text:SetAllPoints(button)
    button.text:SetFont(DEFAULT_FONT, 16, "OUTLINE")

    button.plate = plate
    button.elapsed = 0
    button:SetScript("OnUpdate", Button_OnUpdate)
    button:SetScript("OnEnter", BigDebuffs.ShowAuraTooltip)
    button:SetScript("OnLeave", Button_OnLeave)

    -- The client reuses the plate for another unit
    plate:HookScript("OnHide", ReleasePlate)
    plate.BigDebuffs = button
    return button
end

-- Applies the settings. It runs in every update, so it only touches what changed.
function BigDebuffs:AttachNameplate(unit, button)
    local config = self.db.profile.nameplates

    local font = LibSharedMedia:Fetch("font", config.cooldownFont)
    local fontSize, fontEffect = config.cooldownFontSize, config.cooldownFontEffect
    if button.font ~= font or button.fontSize ~= fontSize or button.fontEffect ~= fontEffect then
        button.font, button.fontSize, button.fontEffect = font, fontSize, fontEffect
        button.text:SetFont(font, fontSize, fontEffect)
    end
    button.showCountdown = config.cooldownCount

    if button.tooltips ~= config.tooltips then
        button.tooltips = config.tooltips
        button:EnableMouse(config.tooltips)
    end

    local layout = config.enemyAnchor
    if config.friendlyAnchor.friendlyAnchorEnabled and not UnitCanAttack("player", unit) then
        layout = config.friendlyAnchor
    end
    if button.placedOn ~= button.anchor or button.point ~= layout.anchor or
        button.x ~= layout.x or button.y ~= layout.y or button.size ~= layout.size
    then
        button.placedOn, button.point = button.anchor, layout.anchor
        button.x, button.y, button.size = layout.x, layout.y, layout.size
        button:ClearAllPoints()
        button:SetPoint(addon.OppositePoint[layout.anchor], button.anchor, layout.anchor, layout.x, layout.y)
        button:SetSize(layout.size, layout.size)
    end
end

function BigDebuffs:UNIT_AURA_NAMEPLATE(unit, button)
    local id, icon, duration, expires, buff = self:GetTopAura(unit, "nameplates")
    if not id then
        HideButton(button)
        return
    end

    self:AttachNameplate(unit, button)

    if button.current ~= icon then
        button.current = icon
        button.icon:SetTexture(icon)
    end
    SetTimer(button, expires, duration)

    -- For the tooltip
    button:SetID(id)
    button.buff = buff
    if GameTooltip:IsOwned(button) then self.ShowAuraTooltip(button) end

    button:Show()
end

--------------------------------------------------------------------------------
-- Updates
--------------------------------------------------------------------------------

local function UpdatePlate(plate)
    local healthBar = plate:IsShown() and GetHealthBar(plate)
    local unit = healthBar and FindUnit(plate, healthBar)
    if not unit then
        ReleasePlate(plate)
        return
    end

    local button = plate.BigDebuffs or CreateButton(plate)
    if button.unit ~= unit then
        ReleasePlate(plate)
        button.unit = unit
    end
    button.anchor = GetContent(plate)
    BigDebuffs.Nameplates[unit] = button
    BigDebuffs:UNIT_AURA_NAMEPLATE(unit, button)
end

local driver = CreateFrame("Frame")
driver:Hide()

local sinceUpdate, sinceScan, numChildren = 0, 0, 0

function BigDebuffs:UpdateNameplates()
    if not driver:IsShown() then return end
    sinceUpdate = 0
    CollectUnits()
    for plate in pairs(plates) do
        UpdatePlate(plate)
    end
end

driver:SetScript("OnUpdate", function(_, elapsed)
    sinceUpdate, sinceScan = sinceUpdate + elapsed, sinceScan + elapsed
    if sinceUpdate < UPDATE_INTERVAL then return end

    local count = WorldFrame:GetNumChildren()
    if count ~= numChildren or sinceScan >= SCAN_INTERVAL then
        numChildren, sinceScan = count, 0
        FindNewPlates()
    end
    BigDebuffs:UpdateNameplates()
end)

driver:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_AURA" then
        local button = BigDebuffs.Nameplates[unit]
        if button then UpdatePlate(button.plate) end
    else -- PLAYER_TARGET_CHANGED
        BigDebuffs:UpdateNameplates()
    end
end)

-- Starts, stops or updates the module after a change in the settings.
function BigDebuffs:RefreshNameplates()
    if self.db.profile.nameplates.enabled then
        if not self.swipePreloaded then
            self.swipePreloaded = true
            PreloadSwipe()
        end
        driver:RegisterEvent("UNIT_AURA")
        driver:RegisterEvent("PLAYER_TARGET_CHANGED")
        driver:Show()
        self:UpdateNameplates()
    else
        driver:UnregisterAllEvents()
        driver:Hide()
        for plate in pairs(plates) do
            ReleasePlate(plate)
        end
    end
end
