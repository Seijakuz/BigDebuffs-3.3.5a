-- BigDebuffs by Jordon
-- 3.3.5a backport by Tsoukie
--
-- Raid frames and unit frames. Nameplates are in Nameplates.lua, the settings in Options.lua.

local addonName, addon = ...

local UnitChannelInfo = C_UnitChannelInfo
local GetSpellTexture = C_Spell.GetSpellTexture

BigDebuffs = LibStub("AceAddon-3.0"):NewAddon(addonName, "AceEvent-3.0", "AceHook-3.0")

-- Defaults
local defaults = {
    profile = {
        raidFrames = {
            maxDebuffs = 1,
            anchor = "INNER",
            enabled = true,
            cooldownCount = true,
            showAllClassBuffs = true,
            hideBliz = true,
            redirectBliz = false,
            increaseBuffs = false,
            cc = 50,
            dispellable = {
                cc = 60,
                roots = 50,
            },
            interrupts = 55,
            buffs = 25,
            roots = 40,
            warning = 40,
            debuffs_offensive = 35,
            default = 30,
            special = 30,
            pve = 50,
            warningList = {
                [30108] = true, -- Unstable Affliction
                [30404] = true, -- Unstable Affliction
                [30405] = true, -- Unstable Affliction
                [47841] = true, -- Unstable Affliction
                [47843] = true, -- Unstable Affliction
                [34914] = true, -- Vampiric Touch
                [34916] = true, -- Vampiric Touch
                [34917] = true, -- Vampiric Touch
                [48159] = true, -- Vampiric Touch
                [48160] = true, -- Vampiric Touch
            },
            inRaid = {
                hide = false,
                size = 5
            }
        },
        unitFrames = {
            enabled = true,
            cooldownCount = true,
            tooltips = true,
            player = {
                enabled = true,
                anchor = "auto",
                anchorPoint = "auto",
                relativePoint = "auto",
                x = 0,
                y = 0,
                matchFrameHeight = true,
                size = 50,
            },
            target = {
                enabled = true,
                anchor = "auto",
                anchorPoint = "auto",
                relativePoint = "auto",
                x = 0,
                y = 0,
                matchFrameHeight = true,
                size = 50,
            },
            pet = {
                enabled = true,
                anchor = "auto",
                anchorPoint = "auto",
                relativePoint = "auto",
                x = 0,
                y = 0,
                matchFrameHeight = true,
                size = 50,
            },
            party = {
                enabled = true,
                anchor = "auto",
                anchorPoint = "auto",
                relativePoint = "auto",
                x = 0,
                y = 0,
                matchFrameHeight = true,
                size = 50,
            },
            cc = true,
            interrupts = true,
            immunities = true,
            immunities_spells = true,
            buffs_defensive = true,
            buffs_offensive = true,
            buffs_other = true,
            debuffs_offensive = true,
            roots = true,
            buffs_speed_boost = true,
        },
        nameplates = {
            enabled = true,
            cooldownCount = true,
            cooldownFontSize = 16,
            cooldownFontEffect = "OUTLINE",
            cooldownFont = "Friz Quadrata TT",
            tooltips = false,
            enemy = true,
            friendly = false,
            npc = false,
            enemyAnchor = {
                anchor = "CENTER",
                size = 44,
                x = 0,
                y = 65,
            },
            friendlyAnchor = {
                friendlyAnchorEnabled = false,
                anchor = "CENTER",
                size = 44,
                x = 0,
                y = 65,
            },
            cc = true,
            interrupts = true,
            immunities = true,
            immunities_spells = true,
            buffs_defensive = true,
            buffs_offensive = true,
            buffs_other = true,
            debuffs_offensive = true,
            roots = true,
            buffs_speed_boost = true,
        },
        priority = {
            immunities = 80,
            immunities_spells = 70,
            cc = 60,
            interrupts = 55,
            buffs_defensive = 50,
            buffs_offensive = 40,
            debuffs_offensive = 35,
            buffs_other = 30,
            roots = 20,
            special = 19,
            buffs_speed_boost = 10,
        },
        spells = {},
    }
}

BigDebuffs.WarningDebuffs = addon.WarningDebuffs or {}
BigDebuffs.Spells = addon.Spells

defaults.profile.unitFrames.focus = {
    enabled = true,
    anchor = "auto",
    anchorPoint = "auto",
    relativePoint = "auto",
    x = 0,
    y = 0,
    matchFrameHeight = true,
    size = 50,
}

defaults.profile.unitFrames.arena = {
    enabled = true,
    anchor = "auto",
    anchorPoint = "auto",
    relativePoint = "auto",
    x = 0,
    y = 0,
    matchFrameHeight = true,
    size = 50,
}


local classDispel = {
    PRIEST = {
        Magic = true,
        Disease = true,
    },
    MAGE = {
        Curse = true,
    },
    PALADIN = {
        Magic = true,
        Poison = true,
        Disease = true,
    },
    DRUID = {
        Curse = true,
        Poison = true,
    },
    SHAMAN = {
        Disease = true,
        Poison = true,
        -- Shamans 'Cleanse Spirit' restoration talent
        Curse = function() return IsUsableSpell(GetSpellInfo(51886)) end
    },
    WARLOCK = {
        -- Felhunter's Devour Magic or Doomguard's Dispel Magic
        Magic = function() return IsUsableSpell(GetSpellInfo(19736)) or IsUsableSpell(GetSpellInfo(19476)) end,
    },
}
local _, class = UnitClass("player")
BigDebuffs.dispelTypes = classDispel[class]

-- [spellId] = true
BigDebuffs.PriorityDebuffs = {}
for _, id in ipairs(addon.PriorityDebuffs) do
    BigDebuffs.PriorityDebuffs[id] = true
end

-- An icon outside its anchor is attached by the opposite side
addon.OppositePoint = {
    CENTER = "CENTER",
    TOP = "BOTTOM",
    BOTTOM = "TOP",
    LEFT = "RIGHT",
    RIGHT = "LEFT",
    TOPLEFT = "TOPRIGHT",
    TOPRIGHT = "TOPLEFT",
    BOTTOMLEFT = "BOTTOMRIGHT",
    BOTTOMRIGHT = "BOTTOMLEFT",
}

-- Active interrupts: [guid] = { spellId, duration, expires }
BigDebuffs.units = {}

local units = addon.Units

local unitsWithRaid = {}

for i = 1, #units do
    table.insert(unitsWithRaid, units[i])
end

for i = 1, 40 do
    table.insert(unitsWithRaid, "raid" .. i)
end

local UnitDebuff, UnitBuff = C_UnitDebuff, C_UnitBuff

local GetAnchor = {
    ElvUIFrames = function(anchor)
        local anchors, unit = BigDebuffs.anchors

        for u, configAnchor in pairs(anchors.ElvUI.units) do
            if anchor == configAnchor then
                unit = u
                break
            end
        end

        if unit and (unit:match("party") or unit:match("player")) then
            local unitGUID = UnitGUID(unit)
            for i = 1, 5, 1 do
                local elvUIFrame = _G["ElvUF_PartyGroup1UnitButton" .. i]
                if elvUIFrame and elvUIFrame:IsVisible() and elvUIFrame.unit then
                    if unitGUID == UnitGUID(elvUIFrame.unit) then
                        return elvUIFrame
                    end
                end
            end
        end

        if unit and unit:match("arena") then
            local unitGUID = UnitGUID(unit)
            for i = 1, 5, 1 do
                local elvUIFrame = _G["ElvUF_Arena" .. i]
                if elvUIFrame and elvUIFrame:IsVisible() and elvUIFrame.unit then
                    if unitGUID == UnitGUID(elvUIFrame.unit) then
                        return elvUIFrame
                    end
                end
            end
            return
        end

        return _G[anchor]
    end,
    NDuiFrames = function(anchor)
        local anchors, unit = BigDebuffs.anchors

        for u, configAnchor in pairs(anchors.NDui.units) do
            if anchor == configAnchor then
                unit = u
                break
            end
        end

        if unit and (unit:match("party") or unit:match("player")) then
            local unitGUID = UnitGUID(unit)
            for i = 1, 5, 1 do
                local oUFFrame = _G["oUF_PartyGroup1UnitButton" .. i]
                if oUFFrame and oUFFrame:IsVisible() and oUFFrame.unit then
                    if unitGUID == UnitGUID(oUFFrame.unit) then
                        return oUFFrame
                    end
                end
            end
            return
        end

        if unit and unit:match("arena") then
            local unitGUID = UnitGUID(unit)
            for i = 1, 5, 1 do
                local oUFFrame = _G["oUF_Arena" .. i]
                if oUFFrame and oUFFrame:IsVisible() and oUFFrame.unit then
                    if unitGUID == UnitGUID(oUFFrame.unit) then
                        return oUFFrame
                    end
                end
            end
            return
        end

        return _G[anchor]
    end,
    ShadowedUnitFrames = function(anchor)
        local frame = _G[anchor]
        if not frame then return end
        if frame.portrait and frame.portrait:IsShown() then
            return frame.portrait, frame
        else
            return frame, frame, true
        end
    end,
    ZPerl = function(anchor)
        local frame = _G[anchor]
        if not frame then return end
        if frame:IsShown() then
            return frame, frame
        else
            frame = frame:GetParent()
            return frame, frame, true
        end
    end,
    sArena = function(anchor)
        local frame = _G[anchor]
        if not frame then return end
        if frame.ClassIcon then
            return frame.ClassIcon, frame
        else
            return frame, frame, true
        end
    end,
    PitBull = function(anchor)
        local frame = _G[anchor]
        if not frame then return end
        if frame.Portrait and frame.Portrait:IsShown() then
            return frame.Portrait, frame
        else
            return frame, frame, true
        end
    end,
    Cell = function(anchor)
        local anchors, unit = BigDebuffs.anchors

        for u, configAnchor in pairs(anchors.Cell.units) do
            if anchor == configAnchor then
                unit = u
                break
            end
        end

        if unit and (unit:match("party") or unit:match("player")) then
            if Cell then
                local guid = UnitGUID(unit)
                local frame = Cell.funcs:GetUnitButtonByGUID(guid)
                if frame then
                    return frame, frame, true
                end
            end
            return
        end
    end,
}

local anchors = {
    ["GladiusExParty"] = {
        noPortait = true,
        units = {
            party1 = "GladiusExButtonFrameparty1",
            party2 = "GladiusExButtonFrameparty2",
            party3 = "GladiusExButtonFrameparty3",
            party4 = "GladiusExButtonFrameparty4"
        }
    },
    ["GladiusExArena"] = {
        noPortait = true,
        alignLeft = true,
        units = {
            arena1 = "GladiusExButtonFramearena1",
            arena2 = "GladiusExButtonFramearena2",
            arena3 = "GladiusExButtonFramearena3",
            arena4 = "GladiusExButtonFramearena4",
            arena5 = "GladiusExButtonFramearena5",
        }
    },
    ["ElvUI"] = {
        func = GetAnchor.ElvUIFrames,
        noPortait = true,
        units = {
            player = "ElvUF_Player",
            pet = "ElvUF_Pet",
            target = "ElvUF_Target",
            focus = "ElvUF_Focus",
            party1 = "ElvUF_PartyGroup1UnitButton2",
            party2 = "ElvUF_PartyGroup1UnitButton3",
            party3 = "ElvUF_PartyGroup1UnitButton4",
            party4 = "ElvUF_PartyGroup1UnitButton5",
            arena1 = "ElvUF_Arena1",
            arena2 = "ElvUF_Arena2",
            arena3 = "ElvUF_Arena3",
            arena4 = "ElvUF_Arena4",
            arena5 = "ElvUF_Arena5",
        },
    },
    ["NDui"] = {
        func = GetAnchor.NDuiFrames,
        noPortait = true,
        units = {
            player = "oUF_Player",
            pet = "oUF_Pet",
            target = "oUF_Target",
            focus = "oUF_Focus",
            party1 = "oUF_PartyGroup1UnitButton2",
            party2 = "oUF_PartyGroup1UnitButton3",
            party3 = "oUF_PartyGroup1UnitButton4",
            party4 = "oUF_PartyGroup1UnitButton5",
            arena1 = "oUF_Arena1",
            arena2 = "oUF_Arena2",
            arena3 = "oUF_Arena3",
            arena4 = "oUF_Arena4",
            arena5 = "oUF_Arena5",
        },
    },
    ["bUnitFrames"] = {
        noPortait = true,
        alignLeft = true,
        units = {
            player = "bplayerUnitFrame",
            pet = "bpetUnitFrame",
            target = "btargetUnitFrame",
            focus = "bfocusUnitFrame",
            arena1 = "barena1UnitFrame",
            arena2 = "barena2UnitFrame",
            arena3 = "barena3UnitFrame",
            arena4 = "barena4UnitFrame",
        },
    },
    ["Shadowed Unit Frames"] = {
        func = GetAnchor.ShadowedUnitFrames,
        units = {
            player = "SUFUnitplayer",
            pet = "SUFUnitpet",
            target = "SUFUnittarget",
            focus = "SUFUnitfocus",
            party1 = "SUFHeaderpartyUnitButton1",
            party2 = "SUFHeaderpartyUnitButton2",
            party3 = "SUFHeaderpartyUnitButton3",
            party4 = "SUFHeaderpartyUnitButton4",
        },
    },
    ["ZPerl"] = {
        func = GetAnchor.ZPerl,
        units = {
            player = "XPerl_PlayerportraitFrame",
            pet = "XPerl_Player_PetportraitFrame",
            target = "XPerl_TargetportraitFrame",
            focus = "XPerl_FocusportraitFrame",
            party1 = "XPerl_party1portraitFrame",
            party2 = "XPerl_party2portraitFrame",
            party3 = "XPerl_party3portraitFrame",
            party4 = "XPerl_party4portraitFrame",
        },
    },
    ["sArena"] = {
        func = GetAnchor.sArena,
        units = {
            arena1 = "sArenaEnemyFrame1",
            arena2 = "sArenaEnemyFrame2",
            arena3 = "sArenaEnemyFrame3",
            arena4 = "sArenaEnemyFrame4",
            arena5 = "sArenaEnemyFrame5",
        },
    },
    ["Pitbull"] = {
        func = GetAnchor.PitBull,
        units = {
            player = "PitBull4_Frames_Player",
            pet = "PitBull4_Frames_Player's pet",
            target = "PitBull4_Frames_Target",
            focus = "PitBull4_Frames_Focus",
            party1 = "PitBull4_Groups_PartyUnitButton1",
            party2 = "PitBull4_Groups_PartyUnitButton2",
            party3 = "PitBull4_Groups_PartyUnitButton3",
            party4 = "PitBull4_Groups_PartyUnitButton4",
        },
    },
    ["Cell"] = {
        noPortait = true,
        alignLeft = true,
        func = GetAnchor.Cell,
        units = {
            player = "CellPartyFrameMember1",
            party1 = "CellPartyFrameMember2",
            party2 = "CellPartyFrameMember3",
            party3 = "CellPartyFrameMember4",
            party4 = "CellPartyFrameMember5",
        },
    },
    ["Blizzard"] = {
        units = {
            player = "PlayerPortrait",
            pet = "PetPortrait",
            target = "TargetFramePortrait",
            focus = "FocusFramePortrait",
            party1 = "PartyMemberFrame1Portrait",
            party2 = "PartyMemberFrame2Portrait",
            party3 = "PartyMemberFrame3Portrait",
            party4 = "PartyMemberFrame4Portrait",
            arena1 = "ArenaEnemyFrame1ClassPortrait",
            arena2 = "ArenaEnemyFrame2ClassPortrait",
            arena3 = "ArenaEnemyFrame3ClassPortrait",
            arena4 = "ArenaEnemyFrame4ClassPortrait",
            arena5 = "ArenaEnemyFrame5ClassPortrait",
        },
    },
}

BigDebuffs.anchors = anchors

function BigDebuffs:OnInitialize()
    self.db = LibStub("AceDB-3.0"):New("BigDebuffsDB", defaults, true)

    -- Upgrade old database
    if type(self.db.profile.raidFrames.dispellable) == "number" then
        self.db.profile.raidFrames.dispellable = {
            cc = self.db.profile.raidFrames.dispellable,
            roots = self.db.profile.raidFrames.roots
        }
    end
    for i = 1, #units do
        local key = units[i]:gsub("%d", "")
        if type(self.db.profile.unitFrames[key]) == "boolean" then
            self.db.profile.unitFrames[key] = {
                enabled = self.db.profile.unitFrames[key],
                anchor = "auto",
                anchorPoint = "auto",
                relativePoint = "auto",
                x = 0,
                y = 0,
                matchFrameHeight = true,
                size = 50
            }
        else
            if type(self.db.profile.unitFrames[key].anchorPoint) ~= "string" then
                self.db.profile.unitFrames[key].anchorPoint = "auto"
            end

            if type(self.db.profile.unitFrames[key].relativePoint) ~= "string" then
                self.db.profile.unitFrames[key].relativePoint = "auto"
            end

            if type(self.db.profile.unitFrames[key].x) ~= "number" then
                self.db.profile.unitFrames[key].x = 0
            end

            if type(self.db.profile.unitFrames[key].y) ~= "number" then
                self.db.profile.unitFrames[key].y = 0
            end

            if type(self.db.profile.unitFrames[key].matchFrameHeight) ~= "boolean" then
                self.db.profile.unitFrames[key].matchFrameHeight = true
            end
        end
    end

    if self.db.profile.raidFrames.showAllClassBuffs == nil then
        self.db.profile.raidFrames.showAllClassBuffs = true
    end

    self.db.RegisterCallback(self, "OnProfileChanged", "Refresh")
    self.db.RegisterCallback(self, "OnProfileCopied", "Refresh")
    self.db.RegisterCallback(self, "OnProfileReset", "Refresh")
    self.frames = {}
    self.UnitFrames = {}
    self:SetupOptions()
end

local function HideBigDebuffs(frame)
    if not frame.BigDebuffs then return end
    for i = 1, #frame.BigDebuffs do
        frame.BigDebuffs[i]:Hide()
    end
end

function BigDebuffs:Refresh()
    for frame, _ in pairs(self.frames) do
        if frame:IsVisible() then CompactUnitFrame_UpdateAuras(frame) end
        if frame and frame.BigDebuffs then self:AddBigDebuffs(frame) end
    end
    for unit, frame in pairs(self.UnitFrames) do
        frame:Hide()
        frame.current = nil
        frame.cooldown:SetHideCountdownNumbers(not self.db.profile.unitFrames.cooldownCount)
        frame.cooldown.noCooldownCount = not self.db.profile.unitFrames.cooldownCount
        self:UNIT_AURA(unit)
    end
    self:RefreshNameplates()
end

function BigDebuffs:AttachUnitFrame(unit)
    if InCombatLockdown() then return end

    local frame = self.UnitFrames[unit]
    local frameName = addonName .. unit .. "UnitFrame"

    if not frame then
        frame = CreateFrame("Button", frameName, UIParent, "BigDebuffsUnitFrameTemplate")
        self.UnitFrames[unit] = frame
        frame:SetScript("OnEvent", function() self:UNIT_AURA(unit) end)
        frame.cooldown:SetFrameLevel(1)
        frame.cooldown:SetHideCountdownNumbers(not self.db.profile.unitFrames.cooldownCount)
        frame.cooldown.noCooldownCount = not self.db.profile.unitFrames.cooldownCount
        frame.icon:SetDrawLayer("BORDER")
        frame:RegisterUnitEvent("UNIT_AURA", unit)
        frame:RegisterForDrag("LeftButton")
        frame:SetMovable(true)
        frame.unit = unit
    end

    frame:EnableMouse(self.test)

    _G[frameName .. "Name"]:SetText(self.test and not frame.anchor and unit or "")

    frame.anchor = nil
    frame.blizzard = nil

    local config = self.db.profile.unitFrames[unit:gsub("%d", "")]

    if config.anchor == "auto" then
        -- Find a frame to attach to
        for k, v in pairs(anchors) do
            local anchor, parent, noPortait
            if v.units[unit] then
                if v.func then
                    anchor, parent, noPortait = v.func(v.units[unit])
                else
                    if k == "Blizzard" and type(v.units[unit]) == "table" then
                        anchor = v.units[unit]
                    else
                        anchor = _G[v.units[unit]]
                    end
                end

                if anchor then
                    frame.anchor, frame.parent, frame.noPortait = anchor, parent, noPortait
                    if v.noPortait then frame.noPortait = true end
                    frame.alignLeft = v.alignLeft
                    frame.blizzard = (k == "Blizzard" or k == "sArena")
                    if not frame.blizzard then break end
                end
            end
        end
    end

    if frame.anchor then
        if frame.blizzard then
            -- Blizzard Frame
            local parent = frame.anchor.portrait and frame.anchor.portrait:GetParent() or frame.anchor:GetParent()
            frame:SetParent(parent)
            if unit == "player" then
                frame:SetFrameLevel(parent:GetFrameLevel() + 1)
            else
                frame:SetFrameLevel(parent:GetFrameLevel())
            end

            if frame.anchor.portrait then
                frame.anchor.portrait:SetDrawLayer("BACKGROUND")
            end
            if frame.anchor.SetDrawLayer then
                frame.anchor:SetDrawLayer("BACKGROUND")
            end
        else
            frame:SetParent(frame.parent or frame.anchor)
            frame:SetFrameLevel(99)
        end

        frame:ClearAllPoints()

        if config.anchorPoint ~= "auto" or frame.noPortait then
            if config.anchorPoint == "auto" then
                -- No portrait, so attach to the side
                if frame.alignLeft then
                    frame:SetPoint("TOPRIGHT", frame.anchor, "TOPLEFT")
                else
                    if frame.blizzard and frame.anchor.portrait then
                        frame:SetAllPoints(frame.anchor.portrait:GetParent())
                    else
                        frame:SetPoint("TOPLEFT", frame.anchor, "TOPRIGHT")
                    end
                end
            else
                local point = config.relativePoint
                if point == "auto" then
                    point = addon.OppositePoint[config.anchorPoint]
                end
                frame:SetPoint(point, frame.anchor, config.anchorPoint, config.x, config.y)
            end

            if not config.matchFrameHeight then
                frame:SetSize(config.size, config.size)
            else
                local height = frame.anchor:GetHeight()
                frame:SetSize(height, height)
            end
        else
            frame:SetAllPoints(frame.anchor)
        end
    else
        -- Manual
        frame:SetParent(UIParent)
        frame:ClearAllPoints()

        if not self.db.profile.unitFrames[unit] then self.db.profile.unitFrames[unit] = {} end

        if self.db.profile.unitFrames[unit].position then
            -- Explicit length: the second value, the relative frame, is nil when anchored to the screen
            frame:SetPoint(unpack(self.db.profile.unitFrames[unit].position, 1, 5))
        else
            -- No saved position, anchor to the blizzard position
            if WOW_PROJECT_ID_RCE ~= WOW_PROJECT_CLASSIC then LoadAddOn("Blizzard_ArenaUI") end
            local relativeFrame = _G[anchors.Blizzard.units[unit]] or UIParent
            frame:SetPoint("CENTER", relativeFrame, "CENTER")
        end

        frame:SetSize(config.size, config.size)
    end
end

function BigDebuffs:SaveUnitFramePosition(frame)
    self.db.profile.unitFrames[frame.unit].position = { frame:GetPoint() }
end

function BigDebuffs:Test()
    self.test = not self.test
    if self.test then
        self.testStartTime = GetTime()
    else
        self.testStartTime = nil
    end
    self:Refresh()
end

local TestDebuffs = {}

local function InsertTestDebuff(spellID, dispelType)
    local texture = GetSpellTexture(spellID)
    table.insert(TestDebuffs, { spellID, texture, 0, dispelType })
end

local function UnitDebuffTest(unit, index)
    local debuff = TestDebuffs[index]
    if not debuff then return end
    local testStart = BigDebuffs.testStartTime or GetTime()
    local expiration = testStart + 60
    local duration = 60
    return "Test", debuff[2], 0, debuff[4], duration, expiration, nil, nil, nil, debuff[1]
end

function BigDebuffs:OnEnable()
    self:RegisterEvent("PLAYER_REGEN_ENABLED")
    self:RegisterEvent("PLAYER_TARGET_CHANGED")
    self:RegisterEvent("UNIT_PET")
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    self:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    self:RegisterEvent("PLAYER_FOCUS_CHANGED")
    self:RegisterEvent("ARENA_OPPONENT_UPDATE")

    self:SetupFontOption()
    self:RefreshNameplates()

    if ( IsAddOnLoaded("CompactRaidFrame") ) then
        self:ADDON_LOADED("ADDON_LOADED", "CompactRaidFrame")
    else
        self:RegisterEvent("ADDON_LOADED")
    end

    InsertTestDebuff(8122, "Magic") -- Psychic Scream
    InsertTestDebuff(408, nil) -- Kidney Shot
    InsertTestDebuff(1766, nil) -- Kick

    InsertTestDebuff(51514, "Curse") -- Hex
    InsertTestDebuff(47843, "Magic") -- Unstable Affliction
    InsertTestDebuff(47486, nil) -- Mortal Strike
    InsertTestDebuff(339, "Magic") -- Entangling Roots
    InsertTestDebuff(589, "Magic") -- Shadow Word: Pain
    InsertTestDebuff(589, "Magic") -- Shadow Word: Pain
    InsertTestDebuff(589, "Magic") -- Shadow Word: Pain
    InsertTestDebuff(589, "Magic") -- Shadow Word: Pain
    InsertTestDebuff(772, nil) -- Rend
end

local function IsInterruptibleChannel(unit)
    local name, _, _, _, _, _, notInterruptible = UnitChannelInfo(unit)
    return name and not notInterruptible
end

function BigDebuffs:COMBAT_LOG_EVENT_UNFILTERED(_, ...)
    -- SPELL_INTERRUPT doesn't fire for some channeled spells
    local _, event = ...
    if event ~= "SPELL_INTERRUPT" and event ~= "SPELL_CAST_SUCCESS" then return end

    local _, _, _, _, _, _, _, destGUID, _, _, _, spellId = CombatLogGetCurrentEventInfo(...)
    local spell = self.Spells[spellId]
    if not spell then return end
    local parent = spell.parent and self.Spells[spell.parent]
    if (parent or spell).type ~= "interrupts" then return end

    for i = 1, #unitsWithRaid do
        local unit = unitsWithRaid[i]
        if destGUID == UnitGUID(unit) and (event == "SPELL_INTERRUPT" or IsInterruptibleChannel(unit)) then
            -- A rank can last longer than the first one
            local duration = spell.duration or parent.duration
            self.units[destGUID] = {
                spellId = spell.parent or spellId,
                duration = duration,
                expires = GetTime() + duration,
            }

            -- Make sure we clear it after the duration
            C_Timer.After(duration + 0.1, function() self:UNIT_AURA_ALL_UNITS() end)

            self:UNIT_AURA_ALL_UNITS()
            return
        end
    end
end

-- Returns the spell, duration and expiration of the interrupt a unit is suffering, if any
function BigDebuffs:GetInterrupt(unit)
    local guid = UnitGUID(unit)
    local interrupt = guid and self.units[guid]
    if not interrupt then return end
    if interrupt.expires <= GetTime() then
        self.units[guid] = nil
        return
    end
    return interrupt.spellId, interrupt.duration, interrupt.expires
end

function BigDebuffs:UNIT_AURA_ALL_UNITS()
    for i = 1, #unitsWithRaid do
        local unit = unitsWithRaid[i]

        if self.AttachedFrames[unit] then
           self:ShowBigDebuffs(self.AttachedFrames[unit])
        end

        if not unit:match("^raid") then
            self:UNIT_AURA(unit)
        end
    end
    self:UpdateNameplates()
end

BigDebuffs.AttachedFrames = {}

local INCREASED_MAX_BUFFS = 6

function BigDebuffs:AddBigDebuffs(frame)
    if not frame or not frame.displayedUnit or not UnitIsPlayer(frame.displayedUnit) then return end
    local frameName = frame:GetName()
    local buffPrefix = frameName .. "Buff"
    local FirstBuff = _G[buffPrefix .. 1]
    local Parent = FirstBuff:GetParent()

    local maxBuffs = self.db.profile.raidFrames.increaseBuffs and INCREASED_MAX_BUFFS or frame.maxBuffs

    for i = 1, maxBuffs do
        if i > frame.maxBuffs then
            local buffName = buffPrefix .. i
            local buffFrame = _G[buffName] or CreateFrame("Button", buffName, frame, "CompactBuffTemplate")

            buffFrame:ClearAllPoints()
            if math.fmod(i - 1, 3) == 0 then
                buffFrame:SetPoint("BOTTOMRIGHT", _G[buffPrefix .. i - 3], "TOPRIGHT")
            else
                buffFrame:SetPoint("BOTTOMRIGHT", _G[buffPrefix .. i - 1], "BOTTOMLEFT")
            end

            buffFrame:SetID(i)
            buffFrame:SetParent(Parent)
            buffFrame:SetSize(FirstBuff:GetSize())
        end
    end

    self.AttachedFrames[frame.displayedUnit] = frame

    frame.BigDebuffs = frame.BigDebuffs or {}
    local max = self.db.profile.raidFrames.maxDebuffs + 1 -- add a frame for warning debuffs
    for i = 1, max do
        local big = frame.BigDebuffs[i] or CreateFrame("Button", frameName .. "BigDebuffsRaid" .. i, frame, "BigDebuffsDebuffTemplate")
        big:ClearAllPoints()
        if i > 1 then
            if self.db.profile.raidFrames.anchor == "INNER" or self.db.profile.raidFrames.anchor == "RIGHT" or
                self.db.profile.raidFrames.anchor == "TOP" then
                big:SetPoint("BOTTOMLEFT", frame.BigDebuffs[i - 1], "BOTTOMRIGHT", 0, 0)
            elseif self.db.profile.raidFrames.anchor == "LEFT" then
                big:SetPoint("BOTTOMRIGHT", frame.BigDebuffs[i - 1], "BOTTOMLEFT", 0, 0)
            elseif self.db.profile.raidFrames.anchor == "BOTTOM" then
                big:SetPoint("TOPLEFT", frame.BigDebuffs[i - 1], "TOPRIGHT", 0, 0)
            end
        else
            if self.db.profile.raidFrames.anchor == "INNER" then
                big:SetPoint("BOTTOMLEFT", frame.debuffFrames[1], "BOTTOMLEFT", 0, 0)
            elseif self.db.profile.raidFrames.anchor == "LEFT" then
                big:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 0, 1)
            elseif self.db.profile.raidFrames.anchor == "RIGHT" then
                big:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 0, 1)
            elseif self.db.profile.raidFrames.anchor == "TOP" then
                big:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 1)
            elseif self.db.profile.raidFrames.anchor == "BOTTOM" then
                big:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, 1)
            end
        end

        big.cooldown:SetHideCountdownNumbers(not self.db.profile.raidFrames.cooldownCount)
        big.cooldown.noCooldownCount = not self.db.profile.raidFrames.cooldownCount

        big:SetParent(Parent)
        big.cooldown:SetDrawEdge(false)
        frame.BigDebuffs[i] = big
        big:Hide()
    end
    self.frames[frame] = true
    self:ShowBigDebuffs(frame)
    return true
end

local pending = {}

local function CompactUnitFrame_UpdateAll_Hook(frame)
    if not BigDebuffs.db.profile then return end
    if not BigDebuffs.db.profile.raidFrames then return end
    if not BigDebuffs.db.profile.raidFrames.enabled then return end
    if frame:IsForbidden() then return end
    local name = frame:GetName()
    if not name or not name:match("^Compact") then return end
    if InCombatLockdown() and not frame.BigDebuffs then
        if not pending[frame] then pending[frame] = true end
--  if not IsInGroup() or GetNumGroupMembers() > 5 then return end
    else
        BigDebuffs:AddBigDebuffs(frame)
    end
end

function BigDebuffs:PLAYER_REGEN_ENABLED()
    for frame, _ in pairs(pending) do
        BigDebuffs:AddBigDebuffs(frame)
        pending[frame] = nil
    end
end

function BigDebuffs:IsPriorityDebuff(id)
    return self.PriorityDebuffs[id]
end

function BigDebuffs:IsDispellable(unit, dispelType)
    if not dispelType or not self.dispelTypes then return end

    local canDispel = self.dispelTypes[dispelType]
    if type(canDispel) == "function" then return canDispel() end

    -- dwarves can use Stoneform to remove diseases and poisons
    if not canDispel and unit == "player" and (dispelType == "Poison" or dispelType == "Disease") then
        return IsUsableSpell((GetSpellInfo(20594)))
    end

    return canDispel
end

function BigDebuffs:GetDebuffSize(id, dispellable)
    if self.db.profile.raidFrames.warningList[id] then
        if self.db.profile.raidFrames.warning > 0 then
            return self.db.profile.raidFrames.warning
        end
    end

    if self.db.profile.raidFrames.pve > 0 then
        local _, instanceType = IsInInstance()
        if dispellable and instanceType and (instanceType == "raid" or instanceType == "party") then
            return self.db.profile.raidFrames.pve
        end
    end

    if not self.Spells[id] then return end
    id = self.Spells[id].parent or id -- Check for parent spellID

    local category = self.Spells[id].type

    if not category or not self.db.profile.raidFrames[category] then return end

    -- Check for user set
    if self.db.profile.spells[id] then
        if self.db.profile.spells[id].raidFrames and self.db.profile.spells[id].raidFrames == 0 then return end
        if self.db.profile.spells[id].size then return self.db.profile.spells[id].size end
    end

    if self.Spells[id].noraidFrames and
        (not self.db.profile.spells[id] or not self.db.profile.spells[id].raidFrames)
    then
        return
    end

    local dispellableSize = self.db.profile.raidFrames.dispellable[category]
    if dispellable and dispellableSize and dispellableSize > 0 then return dispellableSize end

    if self.db.profile.raidFrames[category] > 0 then
        return self.db.profile.raidFrames[category]
    end
end

-- For raid frames
function BigDebuffs:GetDebuffPriority(id)
    if not self.Spells[id] then return 0 end
    id = self.Spells[id].parent or id -- Check for parent spellID

    return self.db.profile.spells[id] and self.db.profile.spells[id].priority or
        self.db.profile.priority[self.Spells[id].type] or 0
end

-- For unit frames and nameplates. frameType is the name of their settings: "unitFrames" or "nameplates".
-- Returns nil if the spell must not be shown there.
function BigDebuffs:GetAuraPriority(id, frameType)
    if not self.Spells[id] then return end
    id = self.Spells[id].parent or id -- Check for parent spellID

    local spell, config = self.Spells[id], self.db.profile.spells[id]

    -- Make sure category is enabled
    if not self.db.profile[frameType][spell.type] then return end

    -- Check for user set
    if config then
        if config[frameType] == 0 then return end
        if config.priority then return config.priority end
    end

    -- Hidden by default, unless the user enabled it
    if spell["no" .. frameType] and not (config and config[frameType]) then return end

    return self.db.profile.priority[spell.type] or 0
end

--classic and BigDebuffs:ShowBigDebuffs()

local CompactUnitFrame_UtilSetDebuff = function(debuffFrame, unit, index, filter, isBossAura, isBossBuff, ...)
    local UnitDebuff = BigDebuffs.test and UnitDebuffTest or UnitDebuff
    -- make sure you are using the correct index here!
    --isBossAura says make this look large.
    --isBossBuff looks in HELPFULL auras otherwise it looks in HARMFULL ones
    local name, icon, count, debuffType, duration, expirationTime, _, _, _, spellId = ...;

    if index == -1 then
        -- it's an interrupt
        local spell = BigDebuffs.units[UnitGUID(unit)]
        spellId = spell.spellId
        icon = GetSpellTexture(spellId)
        count = 1
        duration = spell.duration
        expirationTime = spell.expires
    else
        if name == nil then
            -- for backwards compatibility - this functionality will be removed in a future update
            if unit then
                if (isBossBuff) then
                    name, icon, count, debuffType, duration, expirationTime, _, _, _, spellId = UnitBuff(unit,
                        index, filter);
                else
                    name, icon, count, debuffType, duration, expirationTime, _, _, _, spellId = UnitDebuff(unit
                        , index, filter);
                end
            else
                return;
            end
        end
    end

    debuffFrame.filter = filter;
    debuffFrame.icon:SetTexture(icon);
    if (count > 1) then
        local countText = count;
        if (count >= 100) then
            countText = BUFF_STACKS_OVERFLOW;
        end
        debuffFrame.count:Show();
        debuffFrame.count:SetText(countText);
    else
        debuffFrame.count:Hide();
    end
    debuffFrame:SetID(index);

    local enabled = expirationTime and expirationTime ~= 0;
    if enabled then
        local startTime = expirationTime - duration;
        CooldownFrame_Set(debuffFrame.cooldown, startTime, duration, true);
    else
        CooldownFrame_Clear(debuffFrame.cooldown);
    end

    local color = DebuffTypeColor[debuffType] or DebuffTypeColor["none"];
    debuffFrame.border:SetVertexColor(color.r, color.g, color.b);

    debuffFrame.isBossBuff = isBossBuff;
    if (isBossAura) then
        local size = min(debuffFrame.baseSize + BOSS_DEBUFF_SIZE_INCREASE, debuffFrame.maxHeight);
        debuffFrame:SetSize(size, size);
    else
        debuffFrame:SetSize(debuffFrame.baseSize, debuffFrame.baseSize);
    end

    debuffFrame:Show();
end

local Default_CompactUnitFrame_UtilIsPriorityDebuff

local function CompactUnitFrame_UtilIsPriorityDebuff_BD(unit, index, filter)
    local _, _, _, _, _, _, _, _, _, spellId = UnitDebuff(unit, index, filter)
    return BigDebuffs:IsPriorityDebuff(spellId) or Default_CompactUnitFrame_UtilIsPriorityDebuff(unit, index, filter)
end

local function CompactUnitFrame_UtilShouldDisplayBuff(unit, index, filter)
    local _, _, _, _, _, _, unitCaster, _, _, spellId, canApplyAura = UnitBuff(unit, index, filter);

    local hasCustom, alwaysShowMine, showForMySpec = SpellGetVisibilityInfo(spellId, UnitAffectingCombat("player") and "RAID_INCOMBAT" or "RAID_OUTOFCOMBAT");
    local showAllClassBuffs = BigDebuffs.db.profile.raidFrames.showAllClassBuffs and canApplyAura

    if ( hasCustom ) then
        return showForMySpec or (alwaysShowMine and (showAllClassBuffs or unitCaster == "player" or unitCaster == "pet" or unitCaster == "vehicle"));
    else
        return (showAllClassBuffs or unitCaster == "player" or unitCaster == "pet" or unitCaster == "vehicle") and
            canApplyAura and not SpellIsSelfBuff(spellId);
    end
end

local function CompactUnitFrame_UtilShouldDisplayDebuff(unit, index, filter)
    local _, _, _, _, _, _, unitCaster, _, _, spellId, canApplyAura = UnitDebuff(unit, index, filter);

    local hasCustom, alwaysShowMine, showForMySpec = SpellGetVisibilityInfo(spellId, UnitAffectingCombat("player") and "RAID_INCOMBAT" or "RAID_OUTOFCOMBAT");

    local showAllClassBuffs = BigDebuffs.db.profile.raidFrames.showAllClassBuffs and canApplyAura

    if ( hasCustom ) then
        return showForMySpec or (alwaysShowMine and (showAllClassBuffs or unitCaster == "player" or unitCaster == "pet" or unitCaster == "vehicle") );   --Would only be "mine" in the case of something like forbearance.
    else
        return true;
    end
end

local function CompactUnitFrame_UpdateDebuffs_Hook(frame)
    if not BigDebuffs.db.profile.raidFrames.enabled then return end

    if ( not frame.debuffFrames or not frame.optionTable.displayDebuffs ) then
        CompactUnitFrame_HideAllDebuffs(frame);
        return;
    end

    local index = 1;
    local frameNum = 1;
    local filter = nil;
    local maxDebuffs = frame.maxDebuffs;
    --Now we go through the debuffs with a priority (e.g. Weakened Soul and Forbearance)
    index = 1;
    while ( frameNum <= maxDebuffs ) do
        local debuffName = UnitDebuff(frame.displayedUnit, index, filter);
        if ( debuffName ) then
            if ( CompactUnitFrame_UtilIsPriorityDebuff_BD(frame.displayedUnit, index, filter) ) then
                local debuffFrame = frame.debuffFrames[frameNum];
                CompactUnitFrame_UtilSetDebuff(debuffFrame, frame.displayedUnit, index, filter, false, false);
                frameNum = frameNum + 1;
            end
        else
            break;
        end
        index = index + 1;
    end

    if ( frame.optionTable.displayOnlyDispellableDebuffs ) then
        filter = "RAID";
    end

    index = 1;
    --Now, we display all normal debuffs.
    if ( frame.optionTable.displayNonBossDebuffs ) then
        while ( frameNum <= maxDebuffs ) do
            local debuffName = UnitDebuff(frame.displayedUnit, index, filter);
            if ( debuffName ) then
                if ( CompactUnitFrame_UtilShouldDisplayDebuff(frame.displayedUnit, index, filter) and not CompactUnitFrame_UtilIsBossAura(frame.displayedUnit, index, filter, false) and
                    not CompactUnitFrame_UtilIsPriorityDebuff_BD(frame.displayedUnit, index, filter)) then
                    local debuffFrame = frame.debuffFrames[frameNum];
                    CompactUnitFrame_UtilSetDebuff(debuffFrame, frame.displayedUnit, index, filter, false, false);
                    frameNum = frameNum + 1;
                end
            else
                break;
            end
            index = index + 1;
        end
    end

    for i=frameNum, frame.maxDebuffs do
        local debuffFrame = frame.debuffFrames[i];
        debuffFrame:Hide();
    end

    BigDebuffs:ShowBigDebuffs(frame)
end

-- Show extra buffs
local function CompactUnitFrame_UpdateBuffs_Hook(frame)
    if not BigDebuffs.db.profile.raidFrames.enabled then return end

    if (not frame.buffFrames or not frame.optionTable.displayBuffs) then
        CompactUnitFrame_HideAllBuffs(frame);
        return;
    end

    if not UnitIsPlayer(frame.displayedUnit) then
        return
    end

    if (not BigDebuffs.db.profile.raidFrames.increaseBuffs) and
        (not BigDebuffs.db.profile.raidFrames.showAllClassBuffs)
    then
        return
    end

    local maxBuffs = BigDebuffs.db.profile.raidFrames.increaseBuffs and INCREASED_MAX_BUFFS or frame.maxBuffs

    local index = 1;
    local frameNum = 1;
    local filter = nil;
    while (frameNum <= maxBuffs) do
        local buffName = UnitBuff(frame.displayedUnit, index, filter);
        if ( buffName ) then
            if ( CompactUnitFrame_UtilShouldDisplayBuff(frame.displayedUnit, index, filter) and not CompactUnitFrame_UtilIsBossAura(frame.displayedUnit, index, filter, true) ) then
                local buffFrame = frame.buffFrames[frameNum];
                if buffFrame then
                    CompactUnitFrame_UtilSetBuff(buffFrame, frame.displayedUnit, index, filter);
                end
                frameNum = frameNum + 1;
            end
        else
            break;
        end
        index = index + 1;
    end
    for i = frameNum, maxBuffs do
        local buffFrame = frame.buffFrames[i];
        if buffFrame then
            buffFrame:Hide();
        end
    end
end

function BigDebuffs:ShowBigDebuffs(frame)
    if (not self.db.profile.raidFrames.enabled) or
        (not frame.debuffFrames) or
        (not frame.BigDebuffs) or
        (not self:ShowInRaids()) or
        (not UnitIsPlayer(frame.displayedUnit))
    then
        return
    end

    local UnitDebuff = self.test and UnitDebuffTest or UnitDebuff

    HideBigDebuffs(frame)

    local debuffs = {}
    local big
    local now = GetTime()
    local warning, warningId, warningOrder

    for i = 1, 40 do
        local _, _, _, dispelType, _, time, _, _, _, id = UnitDebuff(frame.displayedUnit, i)
        if not id then break end

        local size = self:GetDebuffSize(id, self:IsDispellable(frame.displayedUnit, dispelType))
        if size then
            big = true
            local duration = time and time - now or 0
            tinsert(debuffs, { i, size, duration, self:GetDebuffPriority(id), id })
        elseif self.db.profile.raidFrames.redirectBliz or
            (self.db.profile.raidFrames.anchor == "INNER" and not self.db.profile.raidFrames.hideBliz) then
            if not frame.optionTable.displayOnlyDispellableDebuffs or
                self:IsDispellable(frame.displayedUnit, dispelType)
            then
                -- duration 0 to preserve Blizzard order
                tinsert(debuffs, { i, self.db.profile.raidFrames.default, 0, 0, id })
            end
        end

        -- Set warning debuff. The first ones in the list are more important
        if self.db.profile.raidFrames.warningList[id] then
            for j = 1, #self.WarningDebuffs do
                if id == self.WarningDebuffs[j] and (not warningOrder or j < warningOrder) then
                    warningOrder = j
                    warning = i
                    warningId = id
                end
            end
        end
    end

    -- check for interrupts
    local interruptId = self:GetInterrupt(frame.displayedUnit)
    if interruptId then
        local size = self:GetDebuffSize(interruptId, false)
        if size then
            big = true
            tinsert(debuffs, { -1, size, 0, self:GetDebuffPriority(interruptId), interruptId })
        end
    end

    if #debuffs > 0 then
        -- insert the warning debuff if it exists and we have a big debuff
        if big and warning then
            local size = self.db.profile.raidFrames.warning
            -- remove duplicate
            for k, v in pairs(debuffs) do
                if v[1] == warning then
                    if self.Spells[warningId] then size = v[2] end -- preserve the size
                    table.remove(debuffs, k)
                    break
                end
            end
            tinsert(debuffs, { warning, size, 0, 0, true })
        else
            warning = nil
        end

        -- sort by priority > size > duration > index
        table.sort(debuffs, function(a, b)
            if a[4] == b[4] then
                if a[2] == b[2] then
                    if a[3] < b[3] then return true end
                    if a[3] == b[3] then return a[1] < b[1] end
                end
                return a[2] > b[2]
            end
            return a[4] > b[4]
        end)

        local index = 1

        if self.db.profile.raidFrames.hideBliz or
            self.db.profile.raidFrames.anchor == "INNER" or
            self.db.profile.raidFrames.redirectBliz then
            CompactUnitFrame_HideAllDebuffs(frame)
        end

        for i = 1, #debuffs do
            if index <= self.db.profile.raidFrames.maxDebuffs or debuffs[i][1] == warning then
                if not frame.BigDebuffs[index] then break end
                frame.BigDebuffs[index].baseSize = frame:GetHeight() * debuffs[i][2] * 0.01
                frame.BigDebuffs[index].spellId = debuffs[i][5];
                CompactUnitFrame_UtilSetDebuff(frame.BigDebuffs[index],
                    frame.displayedUnit, debuffs[i][1], nil, false, false)
                index = index + 1
            end
        end
    end
end

function BigDebuffs:IsPriorityBigDebuff(id)
    if not self.Spells[id] then return end
    id = self.Spells[id].parent or id -- Check for parent spellID
    return self.Spells[id].priority
end

-- With the same priority, the aura that lasts longer
local function IsBetter(priority, topPriority, id, expires, left, topLeft)
    if priority ~= topPriority then return priority > topPriority end
    return expires == 0 or left > topLeft or BigDebuffs:IsPriorityBigDebuff(id)
end

-- Most important aura or interrupt on a unit, according to the settings in frameType ("unitFrames" or
-- "nameplates"). Returns nothing if there is none. Otherwise:
--   id: index of the aura, or the spell ID of an interrupt
--   icon, duration, expires: duration and expires are 0 for a permanent aura
--   buff: nil for a debuff, true for a buff, -1 for an interrupt
function BigDebuffs:GetTopAura(unit, frameType)
    local UnitDebuff = self.test and UnitDebuffTest or UnitDebuff
    local now = GetTime()
    local topPriority, topLeft = 0, 0
    local id, icon, duration, expires, buff

    for i = 1, 40 do
        local _, debuffIcon, _, _, debuffDuration, debuffExpires, _, _, _, debuffId = UnitDebuff(unit, i)
        local priority = debuffId and self:GetAuraPriority(debuffId, frameType)
        if priority and IsBetter(priority, topPriority, debuffId, debuffExpires, debuffExpires - now, topLeft) then
            topPriority, topLeft = priority, debuffExpires - now
            id, icon, duration, expires, buff = i, debuffIcon, debuffDuration, debuffExpires, nil
        end

        local _, buffIcon, _, _, buffDuration, buffExpires, _, _, _, buffId = UnitBuff(unit, i)
        priority = buffId and self:GetAuraPriority(buffId, frameType)
        if priority and IsBetter(priority, topPriority, buffId, buffExpires, buffExpires - now, topLeft) then
            topPriority, topLeft = priority, buffExpires - now
            id, icon, duration, expires, buff = i, buffIcon, buffDuration, buffExpires, true
        end

        if not debuffId and not buffId then break end
    end

    local interruptId, interruptDuration, interruptExpires = self:GetInterrupt(unit)
    local priority = interruptId and self:GetAuraPriority(interruptId, frameType)
    if priority and priority >= topPriority then
        return interruptId, (GetSpellTexture(interruptId)), interruptDuration, interruptExpires, -1
    end

    return id, icon, duration, expires, buff
end

-- For any icon that keeps the unit, the ID and the kind of aura given by GetTopAura
function BigDebuffs.ShowAuraTooltip(frame)
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT", 0, 0)
    if frame.buff == -1 then
        GameTooltip:SetHyperlink("spell:" .. frame:GetID())
    elseif frame.buff then
        GameTooltip:SetUnitBuff(frame.unit, frame:GetID())
    else
        GameTooltip:SetUnitDebuff(frame.unit, frame:GetID())
    end
end

function BigDebuffs:UNIT_AURA(unit)
    local config = self.db.profile.unitFrames
    if not config.enabled or not config[unit:gsub("%d", "")].enabled then return end

    -- Party frames are hidden in a raid
    if GetNumGroupMembers() > 5 and unit:match("party") then
        local frame = self.UnitFrames[unit]
        if frame then
            frame:Hide()
            frame.current = nil
        end
        return
    end

    self:AttachUnitFrame(unit)

    local frame = self.UnitFrames[unit]
    if not frame then return end

    local id, icon, duration, expires, buff = self:GetTopAura(unit, "unitFrames")
    if not id then
        frame:Hide()
        frame.current = nil
        return
    end

    if frame.current ~= icon then
        if frame.blizzard then
            -- Blizzard Frame
            frame.cooldown:SetSwipeTexture("Interface\\CharacterFrame\\TempPortraitAlphaMaskSmall")
            SetPortraitToTexture(frame.icon, icon)
        else
            frame.cooldown:SetSwipeTexture(nil)
            frame.icon:SetTexture(icon)
            frame.icon:SetTexCoord(0, 1, 0, 1)
        end
    end

    CooldownFrame_Set(frame.cooldown, expires - duration, duration, true)
    frame:Show()
    frame.cooldown:SetSwipeColor(0, 0, 0, 0.9)

    -- set for tooltips
    frame:SetID(id)
    frame.buff = buff
    frame.current = icon
end

function BigDebuffs:PLAYER_FOCUS_CHANGED()
    self:UNIT_AURA("focus")
end

function BigDebuffs:PLAYER_TARGET_CHANGED()
    self:UNIT_AURA("target")
end

function BigDebuffs:UNIT_PET()
    self:UNIT_AURA("pet")
end

-- An opponent that goes out of sight takes its auras with it
function BigDebuffs:ARENA_OPPONENT_UPDATE(_, unit)
    if unit and unit:match("^arena%d$") then self:UNIT_AURA(unit) end
end

function BigDebuffs:ShowInRaids()
    local grpSize = GetNumGroupMembers();
    local inRaid = self.db.profile.raidFrames.inRaid;
    if (inRaid.hide and grpSize > inRaid.size) then
        return false;
    end

    return true;
end

function BigDebuffs:ADDON_LOADED(_, name)
    if ( name == "CompactRaidFrame" ) then
        Default_CompactUnitFrame_UtilIsPriorityDebuff = CompactUnitFrame_UtilIsPriorityDebuff

        hooksecurefunc("CompactUnitFrame_UpdateAll", CompactUnitFrame_UpdateAll_Hook)
        hooksecurefunc("CompactUnitFrame_UpdateBuffs", CompactUnitFrame_UpdateBuffs_Hook)
        hooksecurefunc("CompactUnitFrame_UpdateDebuffs", CompactUnitFrame_UpdateDebuffs_Hook)
        hooksecurefunc("CompactUnitFrame_HideAllDebuffs", HideBigDebuffs)

        self:UnregisterEvent("ADDON_LOADED")
    end
end

function BigDebuffs:PLAYER_ENTERING_WORLD()
    for i = 1, #units do
        self:UNIT_AURA(units[i])
    end
end

SLASH_BigDebuffs1 = "/bd"
SLASH_BigDebuffs2 = "/bigdebuffs"
SlashCmdList.BigDebuffs = function()
    -- The first call only opens the window
    InterfaceOptionsFrame_OpenToCategory(addonName)
    InterfaceOptionsFrame_OpenToCategory(addonName)
end
