-- Bear tank equipment audit for MyMana / WoW Forever 1.60.
-- Targets are deliberately editable leveling heuristics, NOT official caps.
local panel
local statRows, enchantRows = {}, {}
local statDefinitions = {
    { key = "stamina",  name = "Выносливость",  calc = function(l) return math.floor(l * 2.4 + 5) end },
    { key = "agility",  name = "Ловкость",       calc = function(l) return math.floor(l * 1.7 + 5) end },
    { key = "armor",    name = "Броня",         calc = function(l) return math.floor(l * l * 1.7) end },
    { key = "health",   name = "Здоровье",      calc = function(l) return math.floor(l * l * 1.65) end },
    { key = "strength", name = "Сила",          calc = function(l) return math.floor(l * 1.4 + 5) end },
    { key = "dodge",    name = "Уклонение",     calc = function(l) return math.floor(l * .13 + 5) end, optional = true, pct = true },
}

-- Only slots which can actually take an enchant or an armor kit in Forever.
-- An item-link enchant ID indicates an enhancement is present; its quality
-- cannot be inferred reliably without the entire enchant ID database.
local slots = {
    { id = 5,  name = "Нагрудник",      advice = "Выносливость (Stamina / Greater Stamina)" },
    { id = 9,  name = "Наручи",         advice = "Выносливость (Lesser Stamina / Stamina)" },
    { id = 15, name = "Плащ",          advice = "Защита (Defense / Greater Defense)" },
    { id = 8,  name = "Обувь",          advice = "Выносливость или скорость" },
    { id = 10, name = "Перчатки",      advice = "Ловкость или усиление брони" },
    { id = 7,  name = "Штаны",          advice = "Накладка для брони (Armor Kit)" },
    { id = 16, name = "Оружие",        advice = "Для 2H: Lesser Strength / Lesser Agility" },
    { id = 2,  name = "Шея (Forever)", advice = "Agility / Strength / Deflection", optional = true },
}

local function val(v)
    return type(v) == "number" and not (issecretvalue and issecretvalue(v)) and v == v and v or nil
end

local function safeNumber(fn, ...)
    if not fn then return nil end
    local ok, a, b = pcall(fn, ...)
    if not ok then return nil end
    return val(a), val(b)
end

local function readStat(index)
    if not UnitStat then return nil end
    local ok, base, effective = pcall(UnitStat, "player", index)
    return ok and (val(effective) or val(base)) or nil
end

local function readArmor()
    if not UnitArmor then return nil end
    local ok, _, effective = pcall(UnitArmor, "player")
    return ok and val(effective) or nil
end

local function isBear()
    if not (GetShapeshiftForm and GetShapeshiftFormInfo) then return nil end
    local form = safeNumber(GetShapeshiftForm)
    if not form or form == 0 then return false end
    local ok, icon, name = pcall(GetShapeshiftFormInfo, form)
    if not ok then return nil end
    local t = tostring(name or ""):lower()
    local i = tostring(icon or ""):lower()
    return t:find("bear", 1, true) ~= nil
        or t:find("медвед", 1, true) ~= nil
        or i:find("bearform", 1, true) ~= nil
        or i:find("direbear", 1, true) ~= nil
end

local function targetFor(key, level)
    BearManaAlertDB = type(BearManaAlertDB) == "table" and BearManaAlertDB or {}
    local custom = BearManaAlertDB.bearTargets
    local entry = custom and custom[tostring(level)]
    local customNumber = entry and val(entry[key])
    if customNumber and customNumber > 0 then return customNumber end
    for _, stat in ipairs(statDefinitions) do
        if stat.key == key then return stat.calc(level) end
    end
end

local function saveTarget(key, level, target)
    if not target or target <= 0 or target > 100000 then return end
    BearManaAlertDB = type(BearManaAlertDB) == "table" and BearManaAlertDB or {}
    BearManaAlertDB.bearTargets = BearManaAlertDB.bearTargets or {}
    local levelKey = tostring(level)
    BearManaAlertDB.bearTargets[levelKey] = BearManaAlertDB.bearTargets[levelKey] or {}
    BearManaAlertDB.bearTargets[levelKey][key] = target
end

local function readEnchant(slot)
    if not GetInventoryItemLink then return "unknown" end
    local ok, link = pcall(GetInventoryItemLink, "player", slot)
    if not ok or (issecretvalue and issecretvalue(link)) then return "unknown" end
    if not link then return "empty" end
    if type(link) ~= "string" then return "unknown" end
    local enchant = link:match("item:%-?%d+:(%-?%d+)")
    if not enchant then return "unknown" end
    local number = tonumber(enchant)
    if not number then return "unknown" end
    return number ~= 0 and "present" or "missing"
end

local function makeLabel(parent, anchorX, anchorY, font, width)
    local f = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", anchorX, anchorY)
    f:SetWidth(width)
    f:SetJustifyH("LEFT")
    f:SetJustifyV("MIDDLE")
    return f
end

local function createPanel()
    panel = CreateFrame("Frame", "BearManaAlertTankAudit", UIParent, "BasicFrameTemplateWithInset")
    panel:SetSize(660, 655)
    panel:SetPoint("CENTER")
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
    panel.TitleText:SetText("MyMana - анализ медведя")
    table.insert(UISpecialFrames, "BearManaAlertTankAudit")

    panel.intro = makeLabel(panel, 26, -40, "GameFontHighlight", 600)
    panel.note = makeLabel(panel, 26, -66, "GameFontHighlightSmall", 600)
    panel.note:SetText("|cffffd27fОриентиры, не капы. Цифры можно менять. Бафы влияют на показания.|r")

    local statsHeading = makeLabel(panel, 26, -94, "GameFontNormal", 600)
    statsHeading:SetText("Характеристики: сейчас / цель / сколько не хватает")
    for idx, stat in ipairs(statDefinitions) do
        local y = -125 - (idx - 1) * 31
        local name = makeLabel(panel, 29, y, "GameFontHighlight", 145)
        name:SetText(stat.name)
        local current = makeLabel(panel, 183, y, "GameFontHighlight", 105)
        local goal = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
        goal:SetSize(69, 21)
        goal:SetPoint("TOPLEFT", panel, "TOPLEFT", 302, y + 6)
        goal:SetAutoFocus(false)
        goal:SetNumeric(true)
        goal:SetMaxLetters(6)
        local gap = makeLabel(panel, 403, y, "GameFontHighlight", 225)
        local function applyEdit()
            local level = UnitLevel and UnitLevel("player") or 35
            if type(level) ~= "number" then return end
            local amount = tonumber(goal:GetText())
            if amount and amount > 0 then saveTarget(stat.key, level, amount) end
            goal:ClearFocus()
            if panel and panel:IsShown() then panel:Refresh() end
        end
        goal:SetScript("OnEnterPressed", applyEdit)
        goal:SetScript("OnEscapePressed", function(self) self:ClearFocus(); panel:Refresh() end)
        goal:SetScript("OnEditFocusLost", function(self)
            if tonumber(self:GetText()) then applyEdit() end
        end)
        statRows[stat.key] = {current = current, goal = goal, gap = gap, optional = stat.optional, pct = stat.pct}
    end

    local enchantTitle = makeLabel(panel, 26, -326, "GameFontNormal", 610)
    enchantTitle:SetText("Зачарования и накладки на экипировке")
    for index, slot in ipairs(slots) do
        local y = -353 - (index - 1) * 29
        local name = makeLabel(panel, 28, y, "GameFontHighlightSmall", 127)
        name:SetText(slot.name)
        local state = makeLabel(panel, 160, y, "GameFontHighlightSmall", 116)
        local advice = makeLabel(panel, 281, y, "GameFontHighlightSmall", 350)
        advice:SetText(slot.advice)
        enchantRows[slot.id] = {state = state, advice = advice}
    end
    panel.summary = makeLabel(panel, 27, -589, "GameFontHighlightSmall", 610)
    local refresh = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    refresh:SetSize(113, 24)
    refresh:SetPoint("BOTTOMLEFT", 24, 18)
    refresh:SetText("Обновить")
    refresh:SetScript("OnClick", function() panel:Refresh() end)
    local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    reset:SetSize(175, 24)
    reset:SetPoint("BOTTOMLEFT", 144, 18)
    reset:SetText("Сбросить цели")
    reset:SetScript("OnClick", function()
        local level = UnitLevel and UnitLevel("player")
        if type(level) == "number" and BearManaAlertDB and BearManaAlertDB.bearTargets then
            BearManaAlertDB.bearTargets[tostring(level)] = nil
        end
        panel:Refresh()
    end)
    local close = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    close:SetSize(107, 24)
    close:SetPoint("BOTTOMRIGHT", -25, 18)
    close:SetText("Закрыть")
    close:SetScript("OnClick", function() panel:Hide() end)

    function panel:Refresh()
        local _, class = UnitClass("player")
        if class ~= "DRUID" then
            self.intro:SetText("Этот анализ предназначен для друида.")
            self.note:SetText("")
            for _, row in pairs(statRows) do row.current:SetText("-"); row.gap:SetText("-"); row.goal:SetText("") end
            for _, row in pairs(enchantRows) do row.state:SetText("-") end
            self.summary:SetText("")
            return
        end
        local level = safeNumber(UnitLevel, "player") or 35
        local armor = readArmor()
        local hp = safeNumber(UnitHealthMax, "player")
        local dodge = safeNumber(GetDodgeChance)
        local values = {
            stamina = readStat(3), agility = readStat(2), strength = readStat(1),
            armor = armor, health = hp, dodge = dodge,
        }
        local form = isBear()
        self.intro:SetText("Друид-танк | Уровень " .. level .. " | Приоритет: выносливость, броня, затем ловкость.")
        if form == false then
            self.note:SetText("|cffffb65aДля достоверной оценки брони перейди в облик медведя.|r")
        else
            self.note:SetText("|cffffd27fОриентиры, не капы. Цели можно менять. Усиления влияют на значения.|r")
        end
        local missingStats = 0
        for _, spec in ipairs(statDefinitions) do
            local row = statRows[spec.key]
            local actual, goal = values[spec.key], targetFor(spec.key, level)
            if not row.goal:HasFocus() then row.goal:SetText(tostring(goal)) end
            if actual then
                local rounded = spec.pct and math.floor(actual * 10 + 0.5) / 10 or math.floor(actual + .5)
                local suffix = spec.pct and "%" or ""
                row.current:SetText(tostring(rounded) .. suffix)
                if spec.key == "armor" and form == false then
                    row.gap:SetText("|cffffd27fПроверь в облике медведя|r")
                else
                    local gap = math.max(0, goal - rounded)
                    if gap > 0 then
                        if not spec.optional then missingStats = missingStats + 1 end
                        local color = spec.optional and "ffffd27f" or "ffff7777"
                        row.gap:SetText("|cff" .. color .. "Не хватает " .. gap .. suffix .. (spec.optional and " (необяз.)" or "") .. "|r")
                    else
                        row.gap:SetText("|cff76d89aДостигнуто|r")
                    end
                end
            else
                row.current:SetText("н/д")
                row.gap:SetText("|cffaab0bdНет данных клиента|r")
            end
        end
        local missingEnchants, unknown = 0, 0
        for _, spec in ipairs(slots) do
            local row = enchantRows[spec.id]
            local status = readEnchant(spec.id)
            if status == "present" then
                row.state:SetText("|cff76d89aЕсть|r")
            elseif status == "missing" then
                if not spec.optional then missingEnchants = missingEnchants + 1 end
                row.state:SetText(spec.optional and "|cffffd27fНет (необяз.)|r" or "|cffff7777Нет чар|r")
            elseif status == "empty" then
                row.state:SetText("|cffaab0bdПустой слот|r")
            else
                unknown = unknown + 1
                row.state:SetText("|cffaab0bdНе удалось проверить|r")
            end
        end
        self.summary:SetText("Ниже ориентира: " .. missingStats .. " основных статов; без чар: " .. missingEnchants
            .. " слотов." .. (unknown > 0 and (" Не проверено: " .. unknown .. ".") or ""))
    end

    -- Refresh if the character changes equipment / buffs while the window is open.
    local events = CreateFrame("Frame")
    for _, event in ipairs({
        "PLAYER_EQUIPMENT_CHANGED", "UNIT_STATS", "UNIT_AURA", "UNIT_MAXHEALTH",
        "PLAYER_LEVEL_UP", "UPDATE_SHAPESHIFT_FORM", "COMBAT_RATING_UPDATE",
        "PLAYER_ENTERING_WORLD",
    }) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function(_, event, unit)
        if not panel:IsShown() then return end
        if event:sub(1, 5) == "UNIT_" and unit ~= "player" then return end
        panel:Refresh()
    end)
    local elapsed = 0
    panel:SetScript("OnUpdate", function(self, dt)
        elapsed = elapsed + dt
        if elapsed > 3 then elapsed = 0; self:Refresh() end
    end)
    panel:Hide()
end

function BearManaAlertOpenTankAnalysis()
    if not panel then createPanel() end
    local h = UIParent and UIParent:GetHeight() or 750
    if type(h) == "number" and h > 0 then panel:SetScale(math.min(1, h / 700)) end
    panel:Refresh()
    panel:Show()
end
SLASH_BEARAUDIT1 = "/bearstats"
SLASH_BEARAUDIT2 = "/bearcheck"
SlashCmdList.BEARAUDIT = BearManaAlertOpenTankAnalysis
