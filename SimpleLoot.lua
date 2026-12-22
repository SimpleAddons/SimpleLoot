local categories = {
    { key = "quest", label = "Quest item", r = 1, g = .76, b = .22, preview = "Defias Red Bandana", icon = 133693 },
    { key = "common", label = "Common", r = .91, g = .94, b = .98, preview = "Linen Cloth", icon = 132889 },
    { key = "uncommon", label = "Uncommon", r = .22, g = .92, b = .39, preview = "Green Sword", icon = 135274 },
    { key = "rare", label = "Rare", r = .24, g = .58, b = 1, preview = "Rare Crystal", icon = 134132 },
    { key = "epic", label = "Epic", r = .74, g = .34, b = 1, preview = "Epic Blade", icon = 135356 },
}
local byQuality = { [1] = categories[2], [2] = categories[3], [3] = categories[4], [4] = categories[5] }
local defaults = { quest = true, common = false, uncommon = true, rare = true, epic = true }
local db
local WIDTH, HEIGHT, GAP = 354, 78, 9
local HOLD, FADE_IN, FADE_OUT = 4.5, .28, .48
local waiting, active, cards = {}, {}, {}
local anchor, settings
local itemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
local instantInfo = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
local itemCount = C_Item and C_Item.GetItemCount or GetItemCount

local function readable(value)
    return not (issecretvalue and issecretvalue(value))
end

local function safe(fn, ...)
    if not fn then return end
    local ok, value = pcall(fn, ...)
    if ok and readable(value) then return value end
end

local function itemID(link)
    if readable(link) and type(link) == "string" then
        return tonumber(link:match("|Hitem:(%d+)"))
    end
end

local function font(parent, size, outline)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, outline and "OUTLINE" or "")
    text:SetJustifyH("LEFT")
    return text
end

local function solid(parent, layer, r, g, b, a)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetColorTexture(r, g, b, a)
    return texture
end

local function gradient(texture, direction, r, g, b, a1, a2)
    texture:SetColorTexture(1, 1, 1, 1)
    if texture.SetGradient and CreateColor then
        texture:SetGradient(direction, CreateColor(r, g, b, a1), CreateColor(r, g, b, a2))
    else
        texture:SetColorTexture(r, g, b, (a1 + a2) / 2)
    end
end

local function placeAnchor()
    anchor:ClearAllPoints()
    anchor:SetPoint("CENTER", UIParent, "CENTER", db.x or 0, db.y or 175)
end

local function createCard()
    local card = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    card:SetSize(WIDTH, HEIGHT)
    card:SetFrameStrata("DIALOG")
    card:EnableMouse(false)
    card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    card:SetBackdropColor(.025, .034, .052, .96)

    card.wash = solid(card, "BACKGROUND", 1, 1, 1, .1)
    card.wash:SetPoint("TOPLEFT", 1, -1)
    card.wash:SetPoint("BOTTOMRIGHT", -1, 1)
    card.top = solid(card, "ARTWORK", 1, 1, 1, 1)
    card.top:SetPoint("TOPLEFT", 0, 0)
    card.top:SetPoint("TOPRIGHT", 0, 0)
    card.top:SetHeight(2)
    card.edge = solid(card, "ARTWORK", 1, 1, 1, 1)
    card.edge:SetPoint("TOPLEFT", 0, 0)
    card.edge:SetPoint("BOTTOMLEFT", 0, 0)
    card.edge:SetWidth(3)

    card.iconBorder = solid(card, "ARTWORK", 1, 1, 1, 1)
    card.iconBorder:SetSize(54, 54)
    card.iconBorder:SetPoint("LEFT", 13, 0)
    card.icon = card:CreateTexture(nil, "OVERLAY")
    card.icon:SetSize(50, 50)
    card.icon:SetPoint("CENTER", card.iconBorder)
    card.icon:SetTexCoord(.07, .93, .07, .93)

    card.category = font(card, 10, true)
    card.category:SetPoint("TOPLEFT", 79, -13)
    card.name = font(card, 16, true)
    card.name:SetPoint("TOPLEFT", 79, -28)
    card.name:SetPoint("RIGHT", -63, 0)
    card.name:SetWordWrap(false)
    card.name:SetMaxLines(1)
    card.detail = font(card, 10, false)
    card.detail:SetPoint("BOTTOMLEFT", 79, 12)
    card.detail:SetTextColor(.66, .7, .78)

    card.qtyBackground = solid(card, "ARTWORK", .10, .12, .17, .95)
    card.qtyBackground:SetSize(47, 26)
    card.qtyBackground:SetPoint("RIGHT", -10, 0)
    card.quantity = font(card, 13, true)
    card.quantity:SetPoint("CENTER", card.qtyBackground)
    card.quantity:SetJustifyH("CENTER")
    card.progress = solid(card, "OVERLAY", 1, 1, 1, 1)
    card.progress:SetPoint("BOTTOMLEFT", 3, 1)
    card.progress:SetHeight(2)
    card.progress:SetWidth(WIDTH - 4)

    -- The brief moving highlight is clipped to the narrow top accent.
    card.shine = solid(card, "OVERLAY", 1, 1, 1, .86)
    card.shine:SetSize(48, 2)
    card.shine:SetPoint("TOPLEFT", 0, 0)
    card.shine:SetBlendMode("ADD")
    card:Hide()
    return card
end

local function reposition()
    for i, card in ipairs(active) do
        card.row = i
        card:ClearAllPoints()
        card:SetPoint("TOP", anchor, "TOP", 0, -(i - 1) * (HEIGHT + GAP))
    end
end

local function paint(card, entry)
    local category = entry.category
    local r, g, b = category.r, category.g, category.b
    card:SetBackdropBorderColor(r * .5, g * .5, b * .5, .9)
    gradient(card.wash, "HORIZONTAL", r, g, b, .17, .01)
    gradient(card.top, "HORIZONTAL", r, g, b, .95, .12)
    card.edge:SetColorTexture(r, g, b, .95)
    card.iconBorder:SetColorTexture(r, g, b, .92)
    card.icon:SetTexture(entry.icon or 134400)
    card.category:SetText(category.label:upper())
    card.category:SetTextColor(r, g, b)
    card.name:SetText(entry.name)
    card.name:SetTextColor(.97, .97, .99)
    card.detail:SetText(entry.preview and "Preview" or "Loot received")
    card.quantity:SetText("x" .. entry.qty)
    card.quantity:SetTextColor(r, g, b)
    card.progress:SetColorTexture(r, g, b, .75)
    card.progress:SetWidth(WIDTH - 4)
end

local function fillCards()
    while #active < 3 and #waiting > 0 do
        local card = table.remove(cards) or createCard()
        card.entry = table.remove(waiting, 1)
        card.elapsed = 0
        paint(card, card.entry)
        card:SetAlpha(0)
        card:Show()
        active[#active + 1] = card
    end
    reposition()
end

local function queueAlert(entry)
    if not entry.preview and not db[entry.category.key] then return end
    if not entry.preview then
        for _, card in ipairs(active) do
            if not card.entry.preview and card.entry.id == entry.id and card.entry.category == entry.category then
                card.entry.qty = card.entry.qty + entry.qty
                card.elapsed = FADE_IN
                paint(card, card.entry)
                return
            end
        end
        for _, queued in ipairs(waiting) do
            if not queued.preview and queued.id == entry.id and queued.category == entry.category then
                queued.qty = queued.qty + entry.qty
                return
            end
        end
    end
    waiting[#waiting + 1] = entry
    fillCards()
end

local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function(_, elapsed)
    if #active == 0 then return end
    local changed = false
    for index = #active, 1, -1 do
        local card = active[index]
        card.elapsed = card.elapsed + elapsed
        local t = card.elapsed
        if t >= FADE_IN + HOLD + FADE_OUT then
            card:Hide()
            card.entry = nil
            cards[#cards + 1] = card
            table.remove(active, index)
            changed = true
        else
            local alpha = 1
            if t < FADE_IN then alpha = t / FADE_IN
            elseif t > FADE_IN + HOLD then alpha = 1 - (t - FADE_IN - HOLD) / FADE_OUT end
            card:SetAlpha(alpha)
            if t < FADE_IN or card.sliding then
                local slide = math.max(0, 1 - t / FADE_IN)
                card:ClearAllPoints()
                card:SetPoint("TOP", anchor, "TOP", 22 * slide * slide, -(card.row - 1) * (HEIGHT + GAP))
                card.sliding = slide > 0
            end
            card.progress:SetWidth(math.max(1, (WIDTH - 4) * (1 - math.max(0, t - FADE_IN) / (HOLD + FADE_OUT))))
            local sweep = math.min(1, t / .8)
            card.shine:ClearAllPoints()
            card.shine:SetPoint("TOPLEFT", card, "TOPLEFT", (WIDTH - 48) * sweep, 0)
            card.shine:SetAlpha((1 - sweep) * .8)
        end
    end
    if changed then fillCards() end
end)

local function preview(category)
    queueAlert({ id = -1, category = category, name = category.preview, icon = category.icon, qty = 1, preview = true })
end

-- Prefer the client's item data, with the item-link rarity as a cache fallback.
local qualityColors = { ["ffffffff"] = 1, ["ff1eff00"] = 2, ["ff0070dd"] = 3, ["ffa335ee"] = 4,
    ["ff9d9d9d"] = 0, ["ffff8000"] = 5 }
local function describe(record)
    local name, quality, icon, classID
    if itemInfo then
        local ok, n, _, q, _, _, _, _, _, texture, _, _, class = pcall(itemInfo, record.link or record.id)
        if ok then
            if readable(n) then name = n end
            if readable(q) then quality = q end
            if readable(texture) then icon = texture end
            if readable(class) then classID = class end
        end
    end
    if instantInfo and (not icon or not classID) then
        local ok, _, _, _, _, texture, class = pcall(instantInfo, record.id)
        if ok then
            if readable(texture) then icon = icon or texture end
            if readable(class) then classID = classID or class end
        end
    end
    name = name or record.name or (record.link and record.link:match("|h%[(.-)%]|h"))
    quality = quality or record.quality
    if quality == nil and record.link then
        quality = tonumber(record.link:match("|cnIQ(%d):")) or qualityColors[(record.link:match("|c(%x%x%x%x%x%x%x%x)") or ""):lower()]
    end
    local category = (record.quest or classID == 12) and categories[1] or byQuality[quality]
    if category and name then
        queueAlert({ id = record.id, category = category, name = name, icon = icon or record.icon, qty = record.qty })
        return true
    end
    return quality ~= nil and (quality < 1 or quality > 4) and classID ~= nil
end

local pending = {}
local function receive(record)
    if describe(record) then return end
    pending[record.id] = pending[record.id] or {}
    local list = pending[record.id]
    list[#list + 1] = record
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, record.id) end
    C_Timer.After(2, function()
        if pending[record.id] ~= list then return end
        pending[record.id] = nil
        for _, entry in ipairs(list) do describe(entry) end
    end)
end

-- Build self-loot patterns from localized Blizzard strings, including positional placeholders.
local lootPatterns = {}
local function buildPatterns()
    for _, key in ipairs({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF" }) do
        local format = _G[key]
        if type(format) == "string" then
            local parts, arguments, cursor, number = { "^" }, {}, 1, 0
            while true do
                local first, last, position, kind = format:find("%%(%d+)%$([sd])", cursor)
                local plainFirst, plainLast, plainKind = format:find("%%([sd])", cursor)
                if plainFirst and (not first or plainFirst < first) then
                    first, last, position, kind = plainFirst, plainLast, nil, plainKind
                end
                local literal = format:sub(cursor, first and first - 1 or #format)
                parts[#parts + 1] = literal:gsub("([^%w])", "%%%1")
                if not first then break end
                number = number + 1
                arguments[number] = tonumber(position) or number
                parts[#parts + 1] = kind == "d" and "(%d+)" or "(.+)"
                cursor = last + 1
            end
            parts[#parts + 1] = "$"
            lootPatterns[#lootPatterns + 1] = { pattern = table.concat(parts), arguments = arguments }
        end
    end
end

local function parseLoot(message)
    if not readable(message) or type(message) ~= "string" then return end
    for _, pattern in ipairs(lootPatterns) do
        local captures = { message:match(pattern.pattern) }
        if #captures > 0 then
            local fields = {}
            for index, argument in ipairs(pattern.arguments) do fields[argument] = captures[index] end
            local id = itemID(fields[1])
            if id then return id, fields[1], tonumber(fields[2]) or 1 end
        end
    end
end

-- Keep quest metadata and use changes to actual bag counts as a fallback if the
-- game hides a self-loot line. Both paths reconcile against the same received count.
local lootSession, lastSession
local function bagCount(id)
    local count = safe(itemCount, id, false)
    if type(count) == "number" then return count end
end

local function captureLoot()
    if not lootSession then lootSession = { items = {} } end
    local counts = {}
    for slot = 1, (safe(GetNumLootItems) or 0) do
        local link = safe(GetLootSlotLink, slot)
        local id = itemID(link)
        if id then
            local entry = lootSession.items[id]
            if not entry then
                entry = { id = id, link = link, before = bagCount(id), chat = 0, fallback = 0, listed = 0 }
                lootSession.items[id] = entry
            end
            local ok, icon, name, qty, _, quality, _, quest, questID = pcall(GetLootSlotInfo, slot)
            if ok then
                local quantity = readable(qty) and type(qty) == "number" and qty or 1
                counts[id] = (counts[id] or 0) + quantity
                if readable(icon) then entry.icon = icon or entry.icon end
                if readable(name) then entry.name = name or entry.name end
                if readable(quality) then entry.quality = quality or entry.quality end
                if readable(quest) and quest == true then entry.quest = true end
                if readable(questID) and type(questID) == "number" and questID > 0 then entry.quest = true end
            end
        end
    end
    for id, count in pairs(counts) do
        local entry = lootSession.items[id]
        entry.listed = math.max(entry.listed, count)
    end
end

local function reconcile(session)
    for id, entry in pairs(session.items) do
        local count = bagCount(id)
        if count and entry.before then
            local extra = math.min(count - entry.before, entry.listed) - entry.chat - entry.fallback
            if extra > 0 then
                entry.fallback = entry.fallback + extra
                receive({ id = id, link = entry.link, name = entry.name, quality = entry.quality, icon = entry.icon, quest = entry.quest, qty = extra })
            end
        end
    end
end

local function scheduleReconcile(session)
    if not session or session.scheduled then return end
    session.scheduled = true
    C_Timer.After(.6, function()
        session.scheduled = false
        reconcile(session)
    end)
end

local function onLootChat(message)
    local id, link, qty = parseLoot(message)
    if not id then return end
    local metadata = lootSession and lootSession.items[id]
    if not metadata and lastSession and GetTime() - lastSession.closed < 2 then metadata = lastSession.items[id] end
    if metadata then
        local alreadyShown = math.min(qty, math.max(0, metadata.fallback - (metadata.matched or 0)))
        metadata.matched = (metadata.matched or 0) + alreadyShown
        metadata.chat = metadata.chat + qty - alreadyShown
        qty = qty - alreadyShown
    end
    if qty > 0 then
        receive({ id = id, link = link, name = metadata and metadata.name, quality = metadata and metadata.quality,
            icon = metadata and metadata.icon, quest = metadata and metadata.quest, qty = qty })
    end
end

local function button(parent, text, width, height, x, y, callback)
    local control = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    control:SetSize(width, height)
    control:SetPoint("TOPLEFT", x, y)
    control:SetText(text)
    control:SetScript("OnClick", callback)
    return control
end

local function createSettings()
    settings = CreateFrame("Frame", "SimpleLootSettings", UIParent, "BackdropTemplate")
    settings:SetSize(360, 363)
    settings:SetPoint("CENTER")
    settings:SetFrameStrata("DIALOG")
    settings:SetClampedToScreen(true)
    settings:SetMovable(true)
    settings:EnableMouse(true)
    settings:RegisterForDrag("LeftButton")
    settings:SetScript("OnDragStart", settings.StartMoving)
    settings:SetScript("OnDragStop", settings.StopMovingOrSizing)
    settings:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 15 })
    settings:SetBackdropColor(.035, .045, .065, .98)
    local title = font(settings, 22, true)
    title:SetPoint("TOPLEFT", 17, -15)
    title:SetText("SimpleLoot")
    title:SetTextColor(1, .77, .24)
    local subtitle = font(settings, 11, false)
    subtitle:SetPoint("TOPLEFT", 18, -48)
    subtitle:SetText("Choose which loot receives a notification.")
    subtitle:SetTextColor(.72, .77, .84)
    local close = CreateFrame("Button", nil, settings, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -1, -1)
    close:SetScript("OnClick", function() settings:Hide() end)
    table.insert(UISpecialFrames, "SimpleLootSettings")

    for index, category in ipairs(categories) do
        local y = -76 - (index - 1) * 38
        local row = solid(settings, "BACKGROUND", .09, .11, .15, .8)
        row:SetPoint("TOPLEFT", 15, y)
        row:SetSize(330, 34)
        local accent = solid(settings, "ARTWORK", category.r, category.g, category.b, .85)
        accent:SetPoint("TOPLEFT", row)
        accent:SetSize(3, 34)
        local check = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
        check:SetSize(27, 27)
        check:SetPoint("TOPLEFT", 23, y - 3)
        check:SetChecked(db[category.key])
        check:SetScript("OnClick", function(self) db[category.key] = self:GetChecked() == true end)
        local label = font(settings, 13, true)
        label:SetPoint("TOPLEFT", 57, y - 10)
        label:SetText(category.label)
        label:SetTextColor(category.r, category.g, category.b)
        button(settings, "Preview", 78, 24, 257, y - 5, function() preview(category) end)
    end

    button(settings, "Move alerts", 142, 28, 17, -282, function() anchor:Show() settings:Hide() end)
    button(settings, "Reset position", 142, 28, 182, -282, function()
        db.x, db.y = nil, nil
        placeAnchor()
    end)
    button(settings, "Done", 324, 28, 17, -322, function() settings:Hide() end)
    settings:Hide()
end

local function createAnchor()
    anchor = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    anchor:SetSize(WIDTH, HEIGHT)
    anchor:SetClampedToScreen(true)
    anchor:SetFrameStrata("FULLSCREEN_DIALOG")
    anchor:SetMovable(true)
    anchor:EnableMouse(true)
    anchor:RegisterForDrag("LeftButton")
    anchor:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    anchor:SetBackdropColor(.12, .16, .22, .97)
    anchor:SetBackdropBorderColor(1, .77, .24, 1)
    local title = font(anchor, 16, true)
    title:SetPoint("TOP", 0, -12)
    title:SetText("Drag to move loot alerts")
    title:SetTextColor(1, .77, .24)
    button(anchor, "Lock position", 124, 26, 115, -40, function() anchor:Hide() settings:Show() end)
    anchor:SetScript("OnDragStart", anchor.StartMoving)
    anchor:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        local centerX, centerY = UIParent:GetCenter()
        db.x, db.y = x - centerX, y - centerY
        placeAnchor()
    end)
    placeAnchor()
    anchor:Hide()
end

driver:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= "SimpleLoot" then return end
        SimpleLootDB = SimpleLootDB or {}
        db = SimpleLootDB
        for key, value in pairs(defaults) do if db[key] == nil then db[key] = value end end
        createAnchor()
        createSettings()
        buildPatterns()
        self:UnregisterEvent("ADDON_LOADED")
        print("|cffffc64aSimpleLoot|r loaded. Type /simpleloot to configure alerts.")
    elseif not db then return
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        captureLoot()
    elseif event == "LOOT_SLOT_CLEARED" or event == "BAG_UPDATE_DELAYED" then
        scheduleReconcile(lootSession)
    elseif event == "LOOT_CLOSED" then
        if lootSession then
            lootSession.closed = GetTime()
            lastSession = lootSession
            scheduleReconcile(lootSession)
            lootSession = nil
        end
    elseif event == "CHAT_MSG_LOOT" then
        onLootChat(...)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        local id, success = ...
        if readable(id) and readable(success) and success and pending[id] then
            local list = pending[id]
            pending[id] = nil
            for _, record in ipairs(list) do describe(record) end
        end
    end
end)

driver:RegisterEvent("ADDON_LOADED")
for _, event in ipairs({ "LOOT_READY", "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED", "BAG_UPDATE_DELAYED", "CHAT_MSG_LOOT", "GET_ITEM_INFO_RECEIVED" }) do
    pcall(driver.RegisterEvent, driver, event)
end

SLASH_SIMPLELOOT1 = "/simpleloot"
SLASH_SIMPLELOOT2 = "/slootalerts"
SlashCmdList.SIMPLELOOT = function(message)
    if not settings then return end
    if message == "test" then
        for _, category in ipairs(categories) do preview(category) end
    elseif settings:IsShown() then settings:Hide()
    else settings:Show() end
end
