local MEDIA = "Interface\\AddOns\\SimpleLoot\\Media\\"
local categories = {
    { key = "quest", label = "Quest item", art = "Quest", r = 1, g = .81, b = .30, preview = "Defias Red Bandana", icon = 133693 },
    { key = "common", label = "Common", art = "Common", r = .94, g = .96, b = 1, preview = "Linen Cloth", icon = 132889, sample = 12 },
    { key = "uncommon", label = "Uncommon", art = "Uncommon", r = .43, g = 1, b = .33, preview = "Jade", icon = 134134, sample = 2 },
    { key = "rare", label = "Rare", art = "Rare", r = .41, g = .73, b = 1, preview = "Star Ruby", icon = 134129 },
    { key = "epic", label = "Epic", art = "Epic", r = .86, g = .53, b = 1, preview = "Stormforged Blade", icon = 135356 },
}
local byQuality = { [1] = categories[2], [2] = categories[3], [3] = categories[4], [4] = categories[5] }
local questCategory = categories[1]
local defaults = { quest = true, common = false, uncommon = true, rare = true, epic = true }
local db
local WIDTH, HEIGHT, GAP = 404, 101, 5
local TRACK = WIDTH - 120
local INK, MUTED, CREAM = {.08, .05, .025}, {.34, .22, .12}, {1, .94, .78}
local locale = GetLocale and GetLocale()
local useSerif = locale ~= "koKR" and locale ~= "zhCN" and locale ~= "zhTW" and locale ~= "jaJP"
local FADE_IN, FADE_OUT = .28, .48
local function duration(value)
    return math.max(1, math.min(10, tonumber(value) or 2))
end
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

local function font(parent, size, outlined)
    local text = parent:CreateFontString(nil, "OVERLAY")
    local fallback = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    if not useSerif or text:SetFont(MEDIA .. "PT_Serif-Web-Bold.ttf", size, "") == false then
        text:SetFont(fallback, size, "")
    end
    text:SetJustifyH("LEFT")
    text:SetJustifyV("MIDDLE")
    text:SetTextColor(unpack(INK))
    if outlined then
        text:SetShadowOffset(1, -1)
        text:SetShadowColor(0, 0, 0, 1)
    end
    return text
end

local function artwork(parent, file, layer)
    local texture = parent:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetTexture(MEDIA .. file)
    texture:SetAllPoints()
    return texture
end

local function placeAnchor()
    anchor:ClearAllPoints()
    anchor:SetPoint("CENTER", UIParent, "CENTER", db.x or 0, db.y or 175)
end

local function createCard()
    local card = CreateFrame("Frame", nil, UIParent)
    card:SetSize(WIDTH, HEIGHT)
    card:SetFrameStrata("FULLSCREEN_DIALOG")
    card:EnableMouse(false)
    card.border = artwork(card, "Common")
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(53, 53)
    card.icon:SetPoint("LEFT", 25, 0)
    card.icon:SetTexCoord(.07, .93, .07, .93)
    card.glow = card:CreateTexture(nil, "OVERLAY")
    card.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    card.glow:SetPoint("CENTER", card.icon)
    card.glow:SetSize(88, 88)
    card.glow:SetBlendMode("ADD")

    card.category = font(card, 11, true)
    card.category:SetPoint("TOPLEFT", 95, -25)
    card.category:SetSize(TRACK, 14)
    card.name = font(card, 16, true)
    card.name:SetPoint("TOPLEFT", 95, -40)
    card.name:SetJustifyV("TOP")
    card.name:SetMaxLines(2)
    card.name:SetWordWrap(true)
    card.name:SetTextColor(1, .97, .88)
    card.quantity = font(card, 14, true)
    card.quantity:SetPoint("RIGHT", -24, 0)
    card.quantity:SetJustifyH("RIGHT")
    card.progress = card:CreateTexture(nil, "OVERLAY")
    card.progress:SetPoint("TOPLEFT", 95, -73)
    card.progress:SetSize(TRACK, 1)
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
    card.border:SetTexture(MEDIA .. category.art)
    card.icon:SetTexture(entry.icon or 134400)
    card.glow:SetVertexColor(r, g, b)
    card.glow:SetAlpha(0)
    card.category:SetText(category.label:upper() .. (entry.preview and "   /   PREVIEW" or ""))
    card.category:SetTextColor(r, g, b)
    card.quantity:SetShown(entry.qty > 1)
    card.quantity:SetText(entry.qty > 1 and ("x" .. entry.qty) or "")
    card.quantity:SetTextColor(r, g, b)
    local space = entry.qty > 1 and math.max(46, card.quantity:GetStringWidth() + 10) or 0
    local width = TRACK - space
    card.name:SetSize(width, 31)
    card.name:SetFont(card.name:GetFont(), 16, "")
    card.name:SetText(entry.name)
    if card.name.GetUnboundedStringWidth and card.name:GetUnboundedStringWidth() > width then card.name:SetFont(card.name:GetFont(), 13, "") end
    card.progress:SetColorTexture(r, g, b, .70)
    card.progress:SetWidth(TRACK)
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

local priority = { common = 1, quest = 2, uncommon = 3, rare = 4, epic = 5 }
local pendingSounds, delay = {}, 0

local function playCue(category)
    PlaySoundFile(MEDIA .. category.art .. ".ogg", "SFX")
end

local function queueAlert(entry)
    if not entry.preview and not db[entry.category.key] then return end
    if not entry.preview then
        for _, card in ipairs(active) do
            if not card.entry.preview and card.entry.id == entry.id and card.entry.category == entry.category then
                card.entry.icon = card.entry.icon or entry.icon
                card.entry.qty = card.entry.qty + entry.qty
                card.elapsed = FADE_IN
                paint(card, card.entry)
                return
            end
        end
        for _, queued in ipairs(waiting) do
            if not queued.preview and queued.id == entry.id and queued.category == entry.category then
                queued.icon = queued.icon or entry.icon
                queued.qty = queued.qty + entry.qty
                return
            end
        end
    end
    if not entry.preview and db.sounds[entry.category.key] then
        if #pendingSounds == 0 then delay = .18 end
        pendingSounds[#pendingSounds + 1] = entry.category
    end
    waiting[#waiting + 1] = entry
    fillCards()
end

local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function(_, elapsed)
    if #pendingSounds > 0 then
        delay = delay - elapsed
        if delay <= 0 then
            local best
            for _, category in ipairs(pendingSounds) do
                if db.sounds[category.key] and (not best or priority[category.key] > priority[best.key]) then
                    best = category
                end
            end
            wipe(pendingSounds)
            if best then playCue(best) end
        end
    end
    if #active == 0 then return end
    local changed = false
    for index = #active, 1, -1 do
        local card = active[index]
        card.elapsed = card.elapsed + elapsed
        local t = card.elapsed
        if t >= db.duration then
            card:Hide()
            card.entry = nil
            cards[#cards + 1] = card
            table.remove(active, index)
            changed = true
        else
            local alpha = 1
            if t < FADE_IN then alpha = t / FADE_IN
            elseif t > (db.duration - FADE_OUT) then alpha = (db.duration - t) / FADE_OUT end
            card:SetAlpha(alpha)
            if t < FADE_IN or card.sliding then
                local slide = math.max(0, 1 - t / FADE_IN)
                card:ClearAllPoints()
                card:SetPoint("TOP", anchor, "TOP", 22 * slide * slide, -(card.row - 1) * (HEIGHT + GAP))
                card.sliding = slide > 0
            end
            card.progress:SetWidth(math.max(1, TRACK * (1 - math.max(0, t - FADE_IN) / (db.duration - FADE_IN))))
            card.glow:SetAlpha(math.max(0, 1 - t / .75) * .75)
        end
    end
    if changed then fillCards() end
end)

local function preview(category)
    queueAlert({ id = -1, category = category, name = category.preview, icon = category.icon, qty = category.sample or 1, preview = true })
end

-- Prefer the client's item data, with the item-link rarity as a cache fallback.
local qualityColors = { ["ffffffff"] = 1, ["ff1eff00"] = 2, ["ff0070dd"] = 3, ["ffa335ee"] = 4,
    ["ff9d9d9d"] = 0, ["ffff8000"] = 5 }
local function validIcon(value)
    if not readable(value) then return end
    if type(value) == "number" and value > 0 then return value end
    if type(value) == "string" and value ~= "" and not value:match("^INVTYPE_") then return value end
end

local function itemIcon(id)
    return validIcon(safe(C_Item and C_Item.GetItemIconByID or GetItemIcon, id))
end

-- Refresh the existing card without replaying its sound or resetting its timer.
local function updateIcon(id)
    local icon = itemIcon(id)
    if not icon then return end
    for _, entry in ipairs(waiting) do
        if entry.id == id and not entry.icon then entry.icon = icon end
    end
    for _, card in ipairs(active) do
        if card.entry.id == id and not card.entry.icon then
            card.entry.icon = icon
            card.icon:SetTexture(icon)
        end
    end
end

local function describe(record)
    local name, quality, icon, classID
    if itemInfo then
        local ok, n, _, q, _, _, _, _, _, _, texture, _, class = pcall(itemInfo, record.link or record.id)
        if ok then
            if readable(n) then name = n end
            if readable(q) then quality = q end
            icon = validIcon(texture)
            if readable(class) then classID = class end
        end
    end
    if instantInfo and (not icon or not classID) then
        local ok, _, _, _, _, texture, class = pcall(instantInfo, record.id)
        if ok then
            icon = icon or validIcon(texture)
            if readable(class) then classID = classID or class end
        end
    end
    name = name or record.name or (record.link and record.link:match("|h%[(.-)%]|h"))
    quality = quality or record.quality
    if quality == nil and record.link then
        quality = tonumber(record.link:match("|cnIQ(%d):")) or qualityColors[(record.link:match("|c(%x%x%x%x%x%x%x%x)") or ""):lower()]
    end
    local category = (record.quest or classID == 12) and questCategory or byQuality[quality]
    if category and name then
        icon = icon or validIcon(record.icon) or itemIcon(record.id)
        queueAlert({ id = record.id, category = category, name = name, icon = icon, qty = record.qty })
        if not icon and db[category.key] and C_Item and C_Item.RequestLoadItemDataByID then
            pcall(C_Item.RequestLoadItemDataByID, record.id)
        end
        return true
    end
    return quality ~= nil and (quality < 0 or quality > 4) and classID ~= nil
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

local function button(parent, text, width, height, x, y, callback, primary)
    local control = CreateFrame("Button", nil, parent)
    control:SetSize(width, height)
    control:SetPoint("TOPLEFT", x, y)
    local left = control:CreateTexture(nil, "BACKGROUND")
    left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(8); left:SetTexCoord(0,.045,0,1)
    local right = control:CreateTexture(nil, "BACKGROUND")
    right:SetPoint("TOPRIGHT"); right:SetPoint("BOTTOMRIGHT"); right:SetWidth(8); right:SetTexCoord(.955,1,0,1)
    local center = control:CreateTexture(nil, "BACKGROUND")
    center:SetPoint("TOPLEFT", left, "TOPRIGHT"); center:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
    center:SetTexCoord(.045,.955,0,1)
    local skin = {left, center, right}
    for _, part in ipairs(skin) do part:SetTexture(MEDIA .. (primary and "GreenButton" or "LeatherButton")) end
    local caption = font(control, 12, true)
    caption:SetPoint("CENTER"); caption:SetSize(width - 5, height - 2); caption:SetJustifyH("CENTER")
    caption:SetTextColor(unpack(CREAM)); caption:SetText(text)
    control:SetScript("OnEnter", function()
        for _, part in ipairs(skin) do part:SetVertexColor(1, .92, .76) end
    end)
    control:SetScript("OnLeave", function()
        for _, part in ipairs(skin) do part:SetVertexColor(1, 1, 1) end
    end)
    control:SetScript("OnClick", callback)
    control.caption = caption
    return control
end

local function clearPreviews()
    for i = #waiting, 1, -1 do if waiting[i].preview then table.remove(waiting, i) end end
    for i = #active, 1, -1 do
        local card = active[i]
        if card.entry.preview then
            card:Hide(); card.entry = nil
            cards[#cards + 1] = card
            table.remove(active, i)
        end
    end
    fillCards()
end

local function previewAll()
    clearPreviews()
    for _, category in ipairs(categories) do preview(category) end
end

local function createSettings()
    settings = CreateFrame("Frame", "SimpleLootSettings", UIParent)
    settings:SetSize(396, 445)
    settings:SetPoint("CENTER", UIParent, "CENTER", -417, 0)
    settings:SetFrameStrata("DIALOG")
    settings:SetClampedToScreen(true)
    settings:SetMovable(true)
    settings:EnableMouse(true)
    settings:RegisterForDrag("LeftButton")
    settings:SetScript("OnDragStart", settings.StartMoving)
    settings:SetScript("OnDragStop", settings.StopMovingOrSizing)
    artwork(settings, "Journal")
    local title = font(settings, 22)
    title:SetPoint("TOPLEFT", 28, -19); title:SetText("SimpleLoot")
    local subtitle = font(settings, 12)
    subtitle:SetPoint("TOPLEFT", 28, -49)
    subtitle:SetText("Choose your alerts. Preview plays even when muted.")
    subtitle:SetTextColor(unpack(MUTED))
    local close = button(settings, "", 24, 24, 354, -15, function() settings:Hide() end)
    for _, angle in ipairs({ math.pi / 4, -math.pi / 4 }) do
        local stroke = close:CreateTexture(nil, "OVERLAY")
        stroke:SetColorTexture(unpack(CREAM))
        stroke:SetSize(2, 14)
        stroke:SetPoint("CENTER")
        stroke:SetRotation(angle)
    end
    table.insert(UISpecialFrames, "SimpleLootSettings")

    for index, category in ipairs(categories) do
        local y = -75 - (index - 1) * 44
        local row = CreateFrame("Frame", nil, settings)
        row:SetPoint("TOPLEFT", 28, y); row:SetSize(340, 40)
        local paper = artwork(row, "Parchment")
        paper:SetVertexColor(.94, .87, .74)
        local rule = row:CreateTexture(nil, "BORDER")
        rule:SetPoint("TOPLEFT"); rule:SetPoint("TOPRIGHT"); rule:SetHeight(1)
        rule:SetColorTexture(.53, .32, .10, .85)
        local check = CreateFrame("CheckButton", nil, row)
        check:SetSize(168, 40); check:SetPoint("LEFT")
        check:SetChecked(db[category.key])
        local box = check:CreateTexture(nil, "BACKGROUND")
        box:SetSize(19, 19); box:SetPoint("LEFT", 8, 0); box:SetColorTexture(.28, .16, .06, 1)
        local inside = check:CreateTexture(nil, "ARTWORK")
        inside:SetSize(15, 15); inside:SetPoint("CENTER", box); inside:SetColorTexture(.97, .84, .59, 1)
        local mark = check:CreateTexture(nil, "OVERLAY")
        mark:SetSize(19, 19); mark:SetPoint("CENTER", box)
        mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check"); mark:SetVertexColor(.15, .43, .10)
        mark:SetShown(db[category.key])
        check:SetScript("OnClick", function(self)
            db[category.key] = self:GetChecked() and true or false
            mark:SetShown(db[category.key])
        end)
        local icon = check:CreateTexture(nil, "ARTWORK")
        icon:SetSize(25, 25); icon:SetPoint("LEFT", 39, 0)
        icon:SetTexture(category.icon); icon:SetTexCoord(.07, .93, .07, .93)
        local label = font(check, 14)
        label:SetPoint("LEFT", 74, 0); label:SetText(category.label)
        local function soundLabel()
            return db.sounds[category.key] and "Sound on" or "Muted"
        end
        button(row, soundLabel(), 80, 25, 172, -7, function(self)
            db.sounds[category.key] = not db.sounds[category.key]
            self.caption:SetText(soundLabel())
        end)
        button(row, "Preview", 76, 25, 256, -7, function()
            playCue(category)
            clearPreviews(); preview(category)
        end)
    end
    local timer = font(settings, 14)
    timer:SetPoint("TOPLEFT", 36, -309)
    timer:SetText("Alert duration")
    local seconds = font(settings, 14)
    seconds:SetPoint("TOPLEFT", 260, -305)
    seconds:SetSize(64, 26)
    seconds:SetJustifyH("CENTER")
    local function adjust(delta)
        db.duration = duration(db.duration + delta)
        seconds:SetText(db.duration .. "s")
    end
    adjust(0)
    button(settings, "-", 32, 26, 228, -305, function() adjust(-1) end)
    button(settings, "+", 32, 26, 324, -305, function() adjust(1) end)
    button(settings, "Move alerts", 166, 27, 28, -347, function()
        clearPreviews(); anchor:Show(); settings:Hide()
    end)
    button(settings, "Reset position", 166, 27, 202, -347, function()
        db.x, db.y = nil, nil
        placeAnchor()
    end)
    button(settings, "Preview all", 166, 27, 28, -384, previewAll)
    button(settings, "Done", 166, 27, 202, -384, function() settings:Hide() end, true)
    settings:Hide()
end

local function createAnchor()
    anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetSize(WIDTH, HEIGHT)
    anchor:SetClampedToScreen(true)
    anchor:SetFrameStrata("FULLSCREEN_DIALOG")
    anchor:SetMovable(true)
    anchor:EnableMouse(true)
    anchor:RegisterForDrag("LeftButton")
    artwork(anchor, "Quest")
    local icon = anchor:CreateTexture(nil, "ARTWORK")
    icon:SetSize(53, 53); icon:SetPoint("LEFT", 25, 0); icon:SetTexture(133693)
    local title = font(anchor, 15, true)
    title:SetPoint("TOPLEFT", 98, -26); title:SetText("Drag to move loot alerts")
    title:SetTextColor(unpack(CREAM))
    button(anchor, "Lock position", 124, 23, 98, -49, function() anchor:Hide() settings:Show() end, true)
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
        db.duration = duration(db.duration)
        db.sounds = db.sounds or {}
        for _, category in ipairs(categories) do
            if db.sounds[category.key] == nil then
                db.sounds[category.key] = category.key ~= "common"
            end
        end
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
        if not readable(id) or not readable(success) or not success or not id then return end
        updateIcon(id)
        if pending[id] then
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
    anchor:Hide()
    if message == "test" then
        previewAll()
    elseif settings:IsShown() then settings:Hide()
    else settings:Show() end
end
