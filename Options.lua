-- BigDebuffs: settings

local BigDebuffs = LibStub("AceAddon-3.0"):GetAddon("BigDebuffs")
local L = LibStub("AceLocale-3.0"):GetLocale("BigDebuffs")
local LibSharedMedia = LibStub("LibSharedMedia-3.0")
local AceGUI = LibStub("AceGUI-3.0")

local GetSpellTexture = C_Spell.GetSpellTexture

local function GetSpellDescription(spellID)
    local description = Spell:CreateFromSpellID(spellID):GetSpellDescription() or ""
    return description .. "\n\n|cffffd700" .. L["Spell ID"] .. "|r " .. spellID
end

-- One option for all the ranks of a spell
local WarningDebuffs = {}
local warningRanks = {}
for i = 1, #BigDebuffs.WarningDebuffs do
    local id = BigDebuffs.WarningDebuffs[i]
    local name = GetSpellInfo(id)
    if name and warningRanks[name] then
        tinsert(warningRanks[name], id)
    elseif name then
        local ranks = { id }
        warningRanks[name] = ranks
        WarningDebuffs[name] = {
            type = "toggle",
            get = function() return BigDebuffs.db.profile.raidFrames.warningList[ranks[#ranks]] end,
            set = function(_, value)
                for _, rank in ipairs(ranks) do
                    BigDebuffs.db.profile.raidFrames.warningList[rank] = value
                end
                BigDebuffs:Refresh()
            end,
            name = name,
            desc = function()
                return GetSpellDescription(ranks[#ranks]) ..
                    "\n------------------\n" ..
                    L["Show this debuff if present while BigDebuffs are displayed"]
            end,
        }
    end
end

local order = {
    immunities = 1,
    immunities_spells = 2,
    cc = 3,
    buffs_defensive = 4,
    buffs_offensive = 5,
    debuffs_offensive = 6,
    buffs_other = 7,
    roots = 8,
    buffs_speed_boost = 9,
}
local SpellNames = {}
local SpellIcons = {}
local Spells = {}
for spellID, spell in pairs(BigDebuffs.Spells) do
    if not spell.parent then
        Spells[spell.type] = Spells[spell.type] or {
            name = L[spell.type],
            type = "group",
            order = order[spell.type],
            args = {},
        }
        local key = "spell"..spellID
        local raidFrames = spell.type == "cc" or
            spell.type == "roots" or
            spell.type == "special" or
            spell.type == "interrupts" or
            spell.type == "debuffs_offensive"
        Spells[spell.type].args[key] = {
            type = "group",
            get = function(info)
                local name = info[#info]
                return BigDebuffs.db.profile.spells[spellID] and BigDebuffs.db.profile.spells[spellID][name]
            end,
            set = function(info, value)
                local name = info[#info]
                BigDebuffs.db.profile.spells[spellID] = BigDebuffs.db.profile.spells[spellID] or {}
                BigDebuffs.db.profile.spells[spellID][name] = value
                BigDebuffs:Refresh()
            end,
            name = function()
                local name = SpellNames[spellID] or GetSpellInfo(spellID) or L["Spell ID"] .. " " .. spellID
                SpellNames[spellID] = name
                return name
            end,
            icon = function()
                local icon = SpellIcons[spellID] or GetSpellTexture(spellID)
                SpellIcons[spellID] = icon
                return icon
            end,
            desc = function() return GetSpellDescription(spellID) end,
            args = {
                visibility = {
                    order = 1,
                    type = "group",
                    name = L["Visibility"],
                    inline = true,
                    get = function(info)
                        local name = info[#info]
                        local value = (BigDebuffs.db.profile.spells[spellID] and
                            BigDebuffs.db.profile.spells[spellID][name]) or
                            (not BigDebuffs.Spells[spellID]["no"..name] and 1)
                        return value and value == 1
                    end,
                    set = function(info, value)
                        local name = info[#info]
                        BigDebuffs.db.profile.spells[spellID] = BigDebuffs.db.profile.spells[spellID] or {}
                        value = value and 1 or 0
                        BigDebuffs.db.profile.spells[spellID][name] = value

                        -- unset if default visibility
                        local no = BigDebuffs.Spells[spellID]["no"..name]
                        if (value == 1 and not no) or
                            (value == 0 and no) then
                            BigDebuffs.db.profile.spells[spellID][name] = nil
                        end
                        BigDebuffs:Refresh()
                    end,
                    args = {
                        raidFrames = raidFrames and {
                            type = "toggle",
                            name = L["Raid Frames"],
                            desc = L["Show this spell on the raid frames"],
                            width = "full",
                            order = 1,
                        } or nil,
                        unitFrames = {
                            type = "toggle",
                            name = L["Unit Frames"],
                            desc = L["Show this spell on the unit frames"],
                            width = "full",
                            order = 2
                        },
                        nameplates = {
                            type = "toggle",
                            name = L["Nameplates"],
                            desc = L["Show this spell on nameplates"],
                            width = "full",
                            order = 3
                        },
                    },
                },
                priority = {
                    type = "group",
                    inline = true,
                    name = L["Priority"],
                    args = {
                        customPriority = {
                            name = L["Custom Priority"],
                            type = "toggle",
                            order = 2,
                            set = function(_, value)
                                BigDebuffs.db.profile.spells[spellID] = BigDebuffs.db.profile.spells[spellID] or {}
                                BigDebuffs.db.profile.spells[spellID].customPriority = value
                                if not value then
                                    BigDebuffs.db.profile.spells[spellID].priority = nil
                                end
                                BigDebuffs:Refresh()
                            end,
                        },
                        priority = {
                            name = L["Priority"],
                            desc = L["Higher priority spells will take precedence regardless of duration"],
                            type = "range",
                            min = 1,
                            max = 100,
                            step = 1,
                            order = 3,
                            disabled = function()
                                return not BigDebuffs.db.profile.spells[spellID] or
                                not BigDebuffs.db.profile.spells[spellID].customPriority
                            end,
                            get = function()
                                -- Pull the category priority
                                return BigDebuffs.db.profile.spells[spellID] and
                                    BigDebuffs.db.profile.spells[spellID].priority and
                                    BigDebuffs.db.profile.spells[spellID].priority or
                                    BigDebuffs.db.profile.priority[spell.type]
                            end,
                        },
                    },
                },

                size = raidFrames and {
                    name = L["Size"],
                    type = "group",
                    inline = true,
                    args = {
                        customSize = {
                            name = L["Custom Size"],
                            type = "toggle",
                            order = 4,
                            set = function(_, value)
                                BigDebuffs.db.profile.spells[spellID] = BigDebuffs.db.profile.spells[spellID] or {}
                                BigDebuffs.db.profile.spells[spellID].customSize = value
                                if not value then
                                    BigDebuffs.db.profile.spells[spellID].size = nil
                                end
                                BigDebuffs:Refresh()
                            end,
                        },
                        size = {
                            type = "range",
                            isPercent = true,
                            name = L["Size"],
                            desc = L["Set the custom size of this spell"],
                            get = function()
                                -- Pull the category size
                                return BigDebuffs.db.profile.spells[spellID] and
                                    BigDebuffs.db.profile.spells[spellID].size and
                                    BigDebuffs.db.profile.spells[spellID].size/100 or
                                    BigDebuffs.db.profile.raidFrames[string.lower(spell.type)]/100
                            end,
                            set = function(info, value)
                                local name = info[#info]
                                BigDebuffs.db.profile.spells[spellID] = BigDebuffs.db.profile.spells[spellID] or {}
                                BigDebuffs.db.profile.spells[spellID][name] = value*100
                                BigDebuffs:Refresh()
                            end,
                            disabled = function() return not BigDebuffs.db.profile.spells[spellID] or
                                not BigDebuffs.db.profile.spells[spellID].customSize end,
                            min = 0,
                            max = 1,
                            step = 0.01,
                            order = 5,
                        },
                    },
                } or nil,
            },
        }
    end
end

-- Categories of spells, in the order of the settings. The second value completes the texts
-- "Show ... on the unit frames" and "Show ... on nameplates".
local CATEGORIES = {
    { "cc", "Crowd Control" },
    { "immunities", "Immunities" },
    { "interrupts", "Interrupts" },
    { "immunities_spells", "Spell Immunities" },
    { "buffs_defensive", "Defensive Buffs" },
    { "buffs_offensive", "Offensive Buffs" },
    { "debuffs_offensive", "Offensive Debuffs" },
    { "buffs_other", "Other Buffs" },
    { "roots", "Roots" },
    { "buffs_speed_boost", "Speed Boosts" },
}

-- Which categories are shown on "the unit frames" or on "nameplates"
local function CreateCategoryOptions(order, where)
    local args = {}
    for i, category in ipairs(CATEGORIES) do
        args[category[1]] = {
            type = "toggle",
            width = "normal",
            name = L[category[1]],
            desc = L["Show " .. category[2] .. " on " .. where],
            order = i,
        }
    end
    return {
        order = order,
        name = L["Spells"],
        type = "group",
        inline = true,
        args = args,
    }
end

local PRIORITIES = {
    "immunities",
    "immunities_spells",
    "cc",
    "interrupts",
    "buffs_defensive",
    "buffs_offensive",
    "debuffs_offensive",
    "buffs_other",
    "roots",
    "buffs_speed_boost",
}

local function CreatePriorityOptions()
    local args = {}
    for i, category in ipairs(PRIORITIES) do
        args[category] = {
            type = "range",
            width = "double",
            name = L[category],
            desc = L["Higher priority spells will take precedence regardless of duration"],
            min = 1,
            max = 100,
            step = 1,
            order = 9 + i,
        }
    end
    return args
end

local NAMEPLATE_ANCHOR_POINTS = {
    ["CENTER"] = L["CENTER"],
    ["TOP"] = L["TOP"],
    ["BOTTOM"] = L["BOTTOM"],
    ["LEFT"] = L["LEFT"],
    ["RIGHT"] = L["RIGHT"],
}

local ANCHOR_POINTS = {
    ["auto"] = L["Automatic"],
    ["TOP"] = L["TOP"],
    ["RIGHT"] = L["RIGHT"],
    ["BOTTOM"] = L["BOTTOM"],
    ["LEFT"] = L["LEFT"],
    ["TOPRIGHT"] = L["TOPRIGHT"],
    ["TOPLEFT"] = L["TOPLEFT"],
    ["BOTTOMLEFT"] = L["BOTTOMLEFT"],
    ["BOTTOMRIGHT"] = L["BOTTOMRIGHT"],
    ["CENTER"] = L["CENTER"],
}

-- Settings of one unit frame. key is its name in the profile: player, target, focus...
local function CreateUnitFrameOptions(key, order, name, desc)
    local function Config() return BigDebuffs.db.profile.unitFrames[key] end

    local function IsDisabled() return not BigDebuffs.db.profile.unitFrames.enabled end
    local function IsManual() return not Config().enabled or Config().anchor == "manual" end
    local function IsAutomatic() return IsManual() or Config().anchorPoint == "auto" end
    local function HasFixedSize()
        return not Config().enabled or (Config().anchor == "auto" and Config().matchFrameHeight)
    end

    return {
        type = "group",
        name = name,
        desc = desc,
        order = order,
        disabled = function(info) return IsDisabled() or (info[3] and not Config().enabled) end,
        get = function(info) return Config()[info[#info]] end,
        set = function(info, value)
            Config()[info[#info]] = value
            BigDebuffs:Refresh()
        end,
        args = {
            enabled = {
                type = "toggle",
                disabled = IsDisabled,
                name = L["Enabled"],
                order = 1,
                width = "full",
                desc = desc,
            },
            anchor = {
                name = L["Anchor"],
                desc = L["Anchor to attach the BigDebuffs frames"],
                type = "select",
                values = {
                    ["auto"] = L["Automatic"],
                    ["manual"] = L["Manual"],
                },
                width = "normal",
                order = 2,
            },
            anchorPoint = {
                name = L["Anchor Point"],
                desc = L["Anchor point to attach the BigDebuffs frames"],
                type = "select",
                disabled = IsManual,
                values = ANCHOR_POINTS,
                order = 3,
            },
            relativePoint = {
                name = L["Relative Point"],
                desc = L["Relative point to attach the BigDebuffs frames"],
                type = "select",
                disabled = IsAutomatic,
                values = ANCHOR_POINTS,
                order = 4,
            },
            x = {
                type = "range",
                name = L["X offset"],
                desc = L["Set the X offset"],
                width = 1.5,
                min = -100,
                max = 100,
                step = 1,
                disabled = IsAutomatic,
                order = 5,
            },
            y = {
                type = "range",
                name = L["Y offset"],
                desc = L["Set the Y offset"],
                width = 1.5,
                min = -100,
                max = 100,
                step = 1,
                disabled = IsAutomatic,
                order = 6,
            },
            matchFrameHeight = {
                name = L["Match Frame Height"],
                desc = L["Match the height of the frame"],
                type = "toggle",
                disabled = IsManual,
                order = 7,
            },
            size = {
                type = "range",
                disabled = HasFixedSize,
                name = L["Size"],
                width = "double",
                desc = L["Set the size of the frame"],
                min = 8,
                max = 512,
                step = 1,
                order = 8,
            },
        },
    }
end

-- Position of the icon on enemy or friendly nameplates
local function CreateNameplateAnchorOptions(key, order, name, extra)
    local function Config() return BigDebuffs.db.profile.nameplates[key] end
    local disabled = extra and function() return not Config().friendlyAnchorEnabled end or nil

    local args = {
        anchor = {
            name = L["Anchor Point"],
            desc = L["Anchor point to attach the BigDebuffs frames"],
            type = "select",
            disabled = disabled,
            values = NAMEPLATE_ANCHOR_POINTS,
            order = 1,
        },
        x = {
            type = "range",
            name = L["X offset"],
            desc = L["Set the X offset"],
            width = "normal",
            disabled = disabled,
            min = -200,
            max = 200,
            step = 1,
            order = 2,
        },
        y = {
            type = "range",
            name = L["Y offset"],
            desc = L["Set the Y offset"],
            width = "normal",
            disabled = disabled,
            min = -200,
            max = 200,
            step = 1,
            order = 3,
        },
        size = {
            type = "range",
            name = L["Size"],
            desc = L["Set the size of the frame"],
            width = "double",
            disabled = disabled,
            min = 8,
            max = 100,
            step = 1,
            order = 4,
        },
    }
    for option, value in pairs(extra or {}) do args[option] = value end

    return {
        name = name,
        type = "group",
        inline = true,
        order = order,
        get = function(info) return Config()[info[#info]] end,
        set = function(info, value)
            Config()[info[#info]] = value
            BigDebuffs:Refresh()
        end,
        args = args,
    }
end

function BigDebuffs:SetupOptions()
    self.options = {
        name = "BigDebuffs",
        descStyle = "inline",
        type = "group",
        plugins = {},
        childGroups = "tab",
        args = {
            vers = {
                order = 1,
                type = "description",
                name = "|cffffd700 "..L["Version"].."|r "..GetAddOnMetadata("BigDebuffs", "Version").."|cffffd700, Based on BigDebuffs|r v11.27\n",
                cmdHidden = true
            },
            desc = {
                order = 2,
                type = "description",
                name = "|cffffd700 "..L["Author"].."|r Jordon".."|cffffd700 Backported by|r Tsoukie|cffffd700 Nameplates by|r Schaka\n",
                cmdHidden = true
            },
            test = {
                type = "execute",
                name = L["Toggle Test Mode"],
                order = 3,
                func = "Test",
                handler = BigDebuffs,
            },
            raidFrames = {
                name = L["Raid Frames"],
                type = "group",
                disabled = function(info) return info[2] and not self.db.profile[info[1]].enabled end,
                order = 10,
                get = function(info) local name = info[#info] return self.db.profile.raidFrames[name] end,
                set = function(info, value)
                    local name = info[#info]
                    self.db.profile.raidFrames[name] = value
                    self:Refresh()
                end,
                args = {
                    enabled = {
                        type = "toggle",
                        width = "normal",
                        disabled = false,
                        name = L["Enabled"],
                        desc = L["Enable BigDebuffs on raid frames"],
                        order = 1,
                    },
                    hideBliz = {
                        type = "toggle",
                        width = "normal",
                        name = L["Hide Other Debuffs"],
                        set = function(_, value)
                            if value then
                                self.db.profile.raidFrames.redirectBliz = false
                            end
                            self.db.profile.raidFrames.hideBliz = value
                            self:Refresh()
                        end,
                        desc = L["Hides other debuffs when BigDebuffs are displayed"],
                        order = 2,
                    },
                    redirectBliz = {
                        type = "toggle",
                        width = "normal",
                        name = L["Redirect Other Debuffs"],
                        set = function(_, value)
                            if value then
                                self.db.profile.raidFrames.hideBliz = false
                            end
                            self.db.profile.raidFrames.redirectBliz = value
                            self:Refresh()
                        end,
                        desc = L["Redirects other debuffs to the BigDebuffs anchor"],
                        order = 3,
                    },
                    showAllClassBuffs = {
                        type = "toggle",
                        width = "normal",
                        name = L["Show All Class Buffs"],
                        desc = L["Show all the buffs our class can apply"],
                        order = 4,
                    },
                    increaseBuffs = {
                        type = "toggle",
                        width = "normal",
                        name = L["Increase Maximum Buffs"],
                        desc = L["Sets the maximum buffs to 6"],
                        order = 5,
                    },
                    cooldownCount = {
                        type = "toggle",
                        width = "normal",
                        name = L["Cooldown Count"],
                        desc = L["Allow Blizzard and other addons to display countdown text on the icons"],
                        order = 6,
                    },
                    maxDebuffs = {
                        type = "range",
                        name = L["Max Debuffs"],
                        desc = L["Set the maximum number of debuffs displayed"],
                        min = 1,
                        max = 20,
                        step = 1,
                        order = 10,
                    },
                    anchor = {
                        name = L["Anchor"],
                        desc = L["Anchor to attach the BigDebuffs frames"],
                        type = "select",
                        values = {
                            ["INNER"] = L["INNER"],
                            ["LEFT"] = L["LEFT"],
                            ["RIGHT"] = L["RIGHT"],
                            ["TOP"] = L["TOP"],
                            ["BOTTOM"] = L["BOTTOM"],
                        },
                        order = 11,
                    },
                    scale = {
                        name = L["Size"],
                        type = "group",
                        inline = true,
                        order = 20,
                        get = function(info)
                            local name = info[#info]
                            return self.db.profile.raidFrames[name]/100
                        end,
                        set = function(info, value)
                            local name = info[#info]
                            self.db.profile.raidFrames[name] = value*100
                            self:Refresh()
                        end,
                        args = {
                            dispellable = {
                                type = "range",
                                isPercent = true,
                                name = L["Dispellable CC"],
                                desc = L["Set the size of dispellable crowd control debuffs"],
                                min = 0,
                                max = 1,
                                step = 0.01,
                                order = 1,
                                get = function() return self.db.profile.raidFrames.dispellable.cc/100 end,
                                set = function(_, value)
                                    self.db.profile.raidFrames.dispellable.cc = value*100
                                    self:Refresh()
                                end,
                            },
                            cc = {
                                type = "range",
                                isPercent = true,
                                name = L["Other CC"],
                                desc = L["Set the size of crowd control debuffs"],
                                min = 0,
                                max = 1,
                                step = 0.01,
                                order = 2,
                            },
                            dispellableRoots = {
                                type = "range",
                                isPercent = true,
                                name = L["Dispellable Roots"],
                                desc = L["Set the size of dispellable roots"],
                                min = 0,
                                max = 1,
                                step = 0.01,
                                order = 4,
                                get = function() return self.db.profile.raidFrames.dispellable.roots/100 end,
                                set = function(_, value)
                                    self.db.profile.raidFrames.dispellable.roots = value*100
                                    self:Refresh()
                                end,
                            },
                            roots = {
                                type = "range",
                                isPercent = true,
                                name = L["Other Roots"],
                                desc = L["Set the size of roots"],
                                min = 0,
                                max = 1,
                                step = 0.01,
                                order = 5,
                            },
                            debuffs_offensive = {
                                type = "range",
                                isPercent = true,
                                name = L["Offensive Debuffs"],
                                desc = L["Set the size of offensive debuffs"],
                                min = 0,
                                max = 1,
                                step = 0.01,
                                order = 7,
                            },
                            default = {
                                type = "range",
                                isPercent = true,
                                name = L["Other Debuffs"],
                                desc = L["Set the size of other debuffs"],
                                min = 0,
                                max = 1,
                                step = 0.01,
                                order = 8,
                            },
                            pve = {
                                type = "range",
                                isPercent = true,
                                name = L["Dispellable PvE"],
                                desc = L["Set the size of dispellable PvE debuffs"],
                                min = 0,
                                max = 1,
                                step = 0.01,
                                order = 3,
                            },
                            interrupts = {
                                type = "range",
                                isPercent = true,
                                name = L["interrupts"],
                                desc = L["Set the size of interrupts"],
                                min = 0,
                                max = 1,
                                step = 0.01,
                                order = 9,
                            },
                            warning = {
                                type = "range",
                                isPercent = true,
                                name = L["Warning Debuffs"],
                                desc = L["Set the size of warning debuffs"],
                                min = 0,
                                max = 1,
                                step = 0.01,
                                order = 6,
                            },
                        },
                    },
                    warning = {
                        name = L["Warning Debuffs"],
                        order = 30,
                        type = "group",
                        inline = true,
                        args = WarningDebuffs,
                    },
                    inRaid = {
                        name = L["Extras"],
                        order = 40,
                        type = "group",
                        inline = true,
                        get = function(info)
                            local name = info[#info]
                            return self.db.profile.raidFrames.inRaid[name]
                        end,
                        set = function(info, value)
                            local name = info[#info]
                            self.db.profile.raidFrames.inRaid[name] = value
                            self:Refresh()
                        end,
                        args = {
                            hide = {
                                name = L["Hide in Raids"],
                                desc = L["Hide BigDebuffs in Raids"],
                                type = "toggle",
                                order = 1
                            },
                            size = {
                                type = "range",
                                disabled = function() return not self.db.profile.raidFrames.inRaid.hide end,
                                name = L["Group Size"],
                                desc = L["Hides BigDebuffs for groups larger than group size"],
                                width = "double",
                                min = 5,
                                max = 40,
                                step = 5,
                                order = 2
                            }
                        }
                    }

                }
            },
            unitFrames = {
                name = L["Unit Frames"],
                type = "group",
                order = 20,
                disabled = function(info) return info[2] and not self.db.profile[info[1]].enabled end,
                childGroups = "tab",
                get = function(info) local name = info[#info] return self.db.profile.unitFrames[name] end,
                set = function(info, value)
                    local name = info[#info]
                    self.db.profile.unitFrames[name] = value
                    self:Refresh()
                end,
                args = {
                    enabled = {
                        type = "toggle",
                        disabled = false,
                        width = "normal",
                        name = L["Enabled"],
                        desc = L["Enable BigDebuffs on unit frames"],
                        order = 1,
                    },
                    cooldownCount = {
                        type = "toggle",
                        width = "normal",
                        name = L["Cooldown Count"],
                        desc = L["Allow Blizzard and other addons to display countdown text on the icons"],
                        order = 2,
                    },
                    tooltips = {
                        type = "toggle",
                        width = "normal",
                        name = L["Show Tooltips"],
                        desc = L["Show spell information when mousing over the icon"],
                        order = 3,
                    },
                    player = CreateUnitFrameOptions("player", 1, L["Player Frame"], L["Enable BigDebuffs on the player frame"]),
                    target = CreateUnitFrameOptions("target", 2, L["Target Frame"], L["Enable BigDebuffs on the target frame"]),
                    focus = CreateUnitFrameOptions("focus", 3, L["Focus Frame"], L["Enable BigDebuffs on the focus frame"]),
                    pet = CreateUnitFrameOptions("pet", 4, L["Pet Frame"], L["Enable BigDebuffs on the pet frame"]),
                    party = CreateUnitFrameOptions("party", 5, L["Party Frames"], L["Enable BigDebuffs on the party frames"]),
                    arena = CreateUnitFrameOptions("arena", 6, L["Arena Frames"], L["Enable BigDebuffs on the arena frames"]),
                    spells = CreateCategoryOptions(20, "the unit frames"),
                },
            },
            nameplates = {
                name = L["Nameplates"],
                type = "group",
                order = 25,
                disabled = function(info) return info[2] and not self.db.profile[info[1]].enabled end,
                get = function(info) return self.db.profile.nameplates[info[#info]] end,
                set = function(info, value)
                    self.db.profile.nameplates[info[#info]] = value
                    self:Refresh()
                end,
                args = {
                    enabled = {
                        type = "toggle",
                        width = "normal",
                        disabled = false,
                        name = L["Enabled"],
                        desc = L["Enable BigDebuffs on nameplates"],
                        order = 1,
                    },
                    enemy = {
                        type = "toggle",
                        width = "normal",
                        name = L["Show on Enemy"],
                        desc = L["Show debuffs on enemy nameplates"],
                        order = 2,
                    },
                    friendly = {
                        type = "toggle",
                        width = "normal",
                        name = L["Show on Friendly"],
                        desc = L["Show debuffs on friendly nameplates"],
                        order = 3,
                    },
                    npc = {
                        type = "toggle",
                        width = "normal",
                        name = L["Show on NPCs"],
                        desc = L["Show debuffs on NPC nameplates"],
                        order = 4,
                    },
                    cooldownCount = {
                        type = "toggle",
                        width = "normal",
                        name = L["Cooldown Count"],
                        desc = L["Show cooldown text on nameplate icons"],
                        order = 5,
                    },
                    tooltips = {
                        type = "toggle",
                        width = "normal",
                        name = L["Show Tooltips"],
                        desc = L["Show spell information when mousing over the icon. The icon will block mouse clicks"],
                        order = 6,
                    },
                    cooldownFont = {
                        name = L["Cooldown Font"],
                        type = "select",
                        values = function() return self:GetFontValues() end,
                        order = 7,
                    },
                    cooldownFontSize = {
                        type = "range",
                        name = L["Cooldown Font Size"],
                        min = 6,
                        max = 32,
                        step = 1,
                        order = 8,
                    },
                    cooldownFontEffect = {
                        name = L["Cooldown Font Effect"],
                        type = "select",
                        values = {
                            ["NONE"] = L["None"],
                            ["OUTLINE"] = L["Outline"],
                            ["THICKOUTLINE"] = L["Thick Outline"],
                            ["MONOCHROME"] = L["Monochrome"],
                        },
                        order = 9,
                    },
                    enemyAnchor = CreateNameplateAnchorOptions("enemyAnchor", 10, L["Enemy Anchor"]),
                    friendlyAnchor = CreateNameplateAnchorOptions("friendlyAnchor", 11, L["Friendly Anchor"], {
                        friendlyAnchorEnabled = {
                            type = "toggle",
                            name = L["Enabled"],
                            desc = L["Enable custom anchor for friendly nameplates"],
                            order = 0,
                        },
                    }),
                    spells = CreateCategoryOptions(20, "nameplates"),
                },
            },
            priority = {
                name = L["Priority"],
                type = "group",
                get = function(info) return self.db.profile.priority[info[#info]] end,
                set = function(info, value)
                    self.db.profile.priority[info[#info]] = value
                    self:Refresh()
                end,
                order = 30,
                args = CreatePriorityOptions(),
            },
            spells = {
                name = L["Spells"],
                type = "group",
                childGroups = "tab",
                order = 40,
                args = Spells,
            },
        }
    }

    self.options.plugins.profiles = { profiles = LibStub("AceDBOptions-3.0"):GetOptionsTable(self.db) }

    LibStub("AceConfig-3.0"):RegisterOptionsTable("BigDebuffs", self.options)
    LibStub("AceConfigDialog-3.0"):AddToBlizOptions("BigDebuffs", "BigDebuffs")
end

-- The font list with previews belongs to AceGUI-3.0-SharedMediaWidgets. Many addons include it, but
-- this one doesn't: use it if it is there, or a plain list of names. Called when every addon is loaded.
function BigDebuffs:SetupFontOption()
    if AceGUI:GetWidgetVersion("LSM30_Font") then
        self.options.args.nameplates.args.cooldownFont.dialogControl = "LSM30_Font"
    end
end

function BigDebuffs:GetFontValues()
    local fonts = LibSharedMedia:HashTable("font")
    if self.options.args.nameplates.args.cooldownFont.dialogControl then return fonts end

    local names = {}
    for name in pairs(fonts) do names[name] = name end
    return names
end
