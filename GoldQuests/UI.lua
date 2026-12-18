-- Gold Quests: Window
-- Same look as CraftProfit: gold-rush theme all year, Winter Veil touches in
-- season (Dec 15 - Jan 2), a top-3 podium with medals, glowing rows, coin
-- bursts, twinkling sparkles and snowfall.
local ADDON, ns = ...

local ROWS, ROW_H = 11, 32
local FRAME_W, FRAME_H = 640, 590
local CTRL_Y, HEADER_Y, ROW_TOP = -82, -114, -136
local M = ns.MEDIA

local f, listArea, rows, emptyText, statusText, scrollText
local skin = {}
local data = {}
local offset = 0
local statusOverride
local checks = {}

local MEDAL_GLOW = { { 1, 0.78, 0.2 }, { 0.8, 0.85, 0.95 }, { 0.85, 0.5, 0.25 } }

---------------------------------------------------------------------------
-- Animation helpers (all guarded, so an API difference only loses the effect)
---------------------------------------------------------------------------
local function alphaAnim(ag, from, to, dur, order, delay)
    local a = ag:CreateAnimation("Alpha")
    if a.SetFromAlpha then a:SetFromAlpha(from); a:SetToAlpha(to) else a:SetChange(to - from) end
    a:SetDuration(dur)
    if order then a:SetOrder(order) end
    if delay then a:SetStartDelay(delay) end
    return a
end

local function scaleAnim(ag, from, to, dur, order)
    local a = ag:CreateAnimation("Scale")
    if a.SetScaleFrom then a:SetScaleFrom(from, from); a:SetScaleTo(to, to) else a:SetScale(to / from, to / from) end
    a:SetDuration(dur)
    if order then a:SetOrder(order) end
    return a
end

local function twinkle(tex, delay, period)
    local ok = pcall(function()
        local ag = tex:CreateAnimationGroup()
        ag:SetLooping("REPEAT")
        alphaAnim(ag, 0, 1, 0.35, 1, delay)
        scaleAnim(ag, 0.4, 1.2, 0.35, 1)
        alphaAnim(ag, 1, 0, 0.6, 2)
        alphaAnim(ag, 0, 0, period or 2.5, 3)
        tex:SetAlpha(0)
        ag:Play()
    end)
    if not ok then tex:SetAlpha(0.8) end
end

ns.FX = {}

-- Gold coins pop out of the title icon and fall away.
function ns.FX.CoinBurst(n)
    if not f or not f:IsShown() or not skin.coins then return end
    for i = 1, math.min(n or 10, #skin.coins) do
        local c = skin.coins[i]
        if c.anim then
            C_Timer.After((i - 1) * 0.05, function()
                c.anim:Stop()
                c.move:SetOffset(math.random(-60, 260), math.random(-220, -40))
                c:SetAlpha(1)
                c:Show()
                c.anim:Play()
            end)
        end
    end
end

---------------------------------------------------------------------------
-- Snowfall (Winter Veil)
---------------------------------------------------------------------------
local FLAKES = 34
local function resetFlake(fl, top)
    local w, h = FRAME_W - 16, FRAME_H - 16
    fl.x = math.random(0, w)
    fl.y = top and -math.random(0, 40) or -math.random(0, h)
    fl.speed = math.random(14, 38)
    fl.sway = math.random() * 2 * math.pi
    local sz = math.random(6, 14)
    fl:SetSize(sz, sz)
    fl:SetAlpha(0.25 + math.random() * 0.55)
end

local function snowStep(_, dt)
    local h = FRAME_H - 16
    for _, fl in ipairs(skin.flakes) do
        fl.y = fl.y - fl.speed * dt
        fl.sway = fl.sway + dt * 1.3
        if -fl.y > h then resetFlake(fl, true) end
        fl:ClearAllPoints()
        fl:SetPoint("TOPLEFT", skin.snow, "TOPLEFT", fl.x + math.sin(fl.sway) * 8, fl.y)
    end
end

---------------------------------------------------------------------------
-- Theme
---------------------------------------------------------------------------
function ns.ApplyTheme()
    if not f then return end
    local winter = ns.Fun.IsWinterVeil()
    skin.bg:SetTexture(M .. (winter and "BackgroundWinter" or "Background"))
    skin.banner:SetTexture(M .. (winter and "BannerWinter" or "Banner"))
    if winter then skin.title:SetTextColor(1, 0.97, 0.92) else skin.title:SetTextColor(1, 0.84, 0.3) end
    skin.ribbon:SetShown(winter)
    skin.hollyL:SetShown(winter)
    skin.hollyR:SetShown(winter)
    local snowOn = winter and ns.db.opts.snow
    skin.snow:SetShown(snowOn)
    skin.snow:SetScript("OnUpdate", snowOn and snowStep or nil)
    if f.SetBackdropBorderColor then
        if winter then f:SetBackdropBorderColor(0.85, 0.92, 1) else f:SetBackdropBorderColor(1, 0.78, 0.3) end
    end
    if ns.copy and ns.copy.SetBackdropBorderColor then
        if winter then ns.copy:SetBackdropBorderColor(0.85, 0.92, 1) else ns.copy:SetBackdropBorderColor(1, 0.78, 0.3) end
        ns.copy.bg:SetTexture(M .. (winter and "BackgroundWinter" or "Background"))
    end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function setGlow(row, color)
    if color then
        row.glow:SetVertexColor(color[1], color[2], color[3])
        row.glow:Show()
        if row.glowAnim and not row.glowAnim:IsPlaying() then row.glowAnim:Play() end
    else
        if row.glowAnim then row.glowAnim:Stop() end
        row.glow:Hide()
    end
end

local function setStatus()
    if statusOverride then
        statusText:SetText("|cffffd200" .. statusOverride .. "|r")
    else
        local txt = string.format("%d ranked / %d recorded", #data, ns.CountRecorded())
        if not TomTom then txt = txt .. "\n|cffff8040TomTom not loaded - map pin only|r" end
        statusText:SetText(txt)
    end
    skin.trophy:SetText(ns.Fun.TrophyText())
end

local function drawRows()
    offset = math.max(0, math.min(offset, #data - ROWS))
    if #data > ROWS then
        scrollText:SetText(string.format("%d-%d of %d  (mouse wheel to scroll)", offset + 1,
            math.min(offset + ROWS, #data), #data))
    else
        scrollText:SetText(#data > 0 and (#data .. " quests") or "")
    end
    for i = 1, ROWS do
        local row = rows[i]
        local rank = i + offset
        local rec = data[rank]
        row.rec, row.rankNum = rec, rank
        if rec then
            if rank <= 3 then
                row.medal:SetTexture(M .. "Medal" .. rank)
                row.medal:Show()
                row.rank:Hide()
                setGlow(row, MEDAL_GLOW[rank])
            else
                row.medal:Hide()
                row.rank:SetText("#" .. rank)
                row.rank:Show()
                setGlow(row, nil)
            end
            local lvl = rec.level and (" |cff999999[" .. rec.level .. "]|r") or ""
            local mark = ns.InLog(rec.id) and "  |cffffff66(in log)|r" or ""
            row.name:SetText((rec.title or ("Quest " .. rec.id)) .. lvl .. mark)
            local t, kind = ns.Target(rec)
            if t then
                local npc = (kind == "Pick up" and rec.start and rec.start.npc)
                         or (kind == "Turn in" and rec.finish and rec.finish.npc)
                row.where:SetText(string.format("|cff80ff80%s:|r %s%s  %.1f, %.1f", kind,
                    npc and (npc .. " - ") or "", ns.ZoneName(t.map), t.x * 100, t.y * 100))
            else
                row.where:SetText("|cffff8040Location not recorded yet|r")
            end
            local est = rec.source == "map" and " |cff999999est.|r" or ""
            row.gold:SetText(ns.Money(rec.money) .. est)
            row:Show()
        else
            setGlow(row, nil)
            row:Hide()
        end
    end
    emptyText:SetShown(#data == 0)
end

function ns.Refresh()
    if not f or not f:IsShown() then return end
    data = ns.Ranked()
    for key, cb in pairs(checks) do cb:SetChecked(ns.db.opts[key]) end
    setStatus()
    drawRows()
end

function ns.SetStatus(msg)
    statusOverride = msg
    if f and f:IsShown() then setStatus() end
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------
local function rowOnEnter(self)
    local r = self.rec
    if not r then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(string.format("#%d  %s", self.rankNum, r.title or r.id), 1, 0.82, 0)
    GameTooltip:AddDoubleLine("Gold reward", ns.Money(r.money), 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine("Gold figure from", ns.SOURCE_LABEL[r.source] or "?", 1, 1, 1, 0.7, 0.7, 0.7)
    if r.level then GameTooltip:AddDoubleLine("Quest level", tostring(r.level), 1, 1, 1, 1, 1, 1) end
    if r.start then
        GameTooltip:AddLine(string.format("Starts: %s%s  %.1f, %.1f", r.start.npc and (r.start.npc .. ", ") or "",
            ns.ZoneName(r.start.map), r.start.x * 100, r.start.y * 100), 0.6, 1, 0.6)
    end
    if r.finish then
        GameTooltip:AddLine(string.format("Turn in: %s%s  %.1f, %.1f", r.finish.npc and (r.finish.npc .. ", ") or "",
            ns.ZoneName(r.finish.map), r.finish.x * 100, r.finish.y * 100), 0.6, 0.8, 1)
    end
    if ns.InLog(r.id) then GameTooltip:AddLine("In your quest log", 1, 1, 0.4) end
    if ns.InLog(r.id) then
        GameTooltip:AddLine("Click: open it in your quest log and set a waypoint.", 0.5, 0.5, 0.5)
    else
        GameTooltip:AddLine("Click: set a waypoint to pick it up.", 0.5, 0.5, 0.5)
    end
    GameTooltip:AddLine("Right-click: waypoint only.", 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------
local function button(parent, w, h, text, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, h)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    b:SetFrameLevel(parent:GetFrameLevel() + 4)
    return b
end

local function setFancyFont(fs, size)
    fs:SetFontObject("GameFontNormalLarge")
    pcall(fs.SetFont, fs, "Fonts\\MORPHEUS.TTF", size, "OUTLINE")
end

local function themedFrame(name, w, h)
    local fr = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    fr:SetSize(w, h)
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    fr:EnableMouse(true)
    fr:RegisterForDrag("LeftButton")
    fr:SetScript("OnDragStart", fr.StartMoving)
    fr:SetScript("OnDragStop", fr.StopMovingOrSizing)
    fr:Hide()
    tinsert(UISpecialFrames, name)   -- Escape closes it
    if fr.SetBackdrop then
        fr:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    end
    fr.bg = fr:CreateTexture(nil, "BACKGROUND")
    fr.bg:SetPoint("TOPLEFT", 4, -4)
    fr.bg:SetPoint("BOTTOMRIGHT", -4, 4)
    local close = CreateFrame("Button", nil, fr, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", fr, "TOPRIGHT", -4, -4)
    close:SetFrameLevel(fr:GetFrameLevel() + 10)
    close:SetScript("OnClick", function() fr:Hide() end)
    return fr
end

---------------------------------------------------------------------------
-- Settings: one set of controls, built into the window's Settings page and
-- into the game's Options > AddOns > Gold Quests panel.
---------------------------------------------------------------------------
local settingsSyncs = {}

local function SyncAllSettings()
    for _, fn in ipairs(settingsSyncs) do fn() end
end

local function SettingsChanged()
    SyncAllSettings()
    ns.ApplyTheme()
    if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
    ns.Refresh()
end

local function BuildSettings(p)
    local syncs = {}
    local function tip(w, text)
        w:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(text, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        w:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    local function section(text, y)
        local fs = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fs:SetPoint("TOPLEFT", 20, y)
        fs:SetText(text)
        local ln = p:CreateTexture(nil, "ARTWORK")
        ln:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
        ln:SetSize(560, 1)
        ln:SetColorTexture(1, 0.78, 0.3, 0.6)
    end
    local function check(label, y, get, set, help)
        local cb = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        cb:SetPoint("TOPLEFT", 26, y)
        local fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fs:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        fs:SetText(label)
        cb:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            ns.Fun.Play("click")
            SettingsChanged()
        end)
        if help then tip(cb, help) end
        syncs[#syncs + 1] = function() cb:SetChecked(get()) end
    end
    local function stepper(label, y, key, lo, hi, help)
        local fs = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fs:SetPoint("TOPLEFT", 30, y - 5)
        fs:SetText(label)
        local val = p:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        val:SetPoint("TOPLEFT", 420, y - 3)
        val:SetWidth(40)
        val:SetJustifyH("CENTER")
        local function step(d)
            local n = (ns.db.opts[key] or lo) + d * (IsShiftKeyDown() and 5 or 1)
            ns.db.opts[key] = math.max(lo, math.min(hi, n))
            ns.Fun.Play("click")
            SettingsChanged()
        end
        local minus = button(p, 28, 22, "-", function() step(-1) end)
        minus:SetPoint("RIGHT", val, "LEFT", -4, 0)
        local plus = button(p, 28, 22, "+", function() step(1) end)
        plus:SetPoint("LEFT", val, "RIGHT", 4, 0)
        if help then tip(minus, help); tip(plus, help) end
        syncs[#syncs + 1] = function() val:SetText(tostring(ns.db.opts[key] or lo)) end
    end

    local title = p:CreateFontString(nil, "OVERLAY")
    setFancyFont(title, 22)
    title:SetTextColor(1, 0.84, 0.3)
    title:SetPoint("TOPLEFT", 20, -12)
    title:SetText("Gold Quests Settings")

    section("Look and sound", -52)
    local fl = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fl:SetPoint("TOPLEFT", 30, -78)
    fl:SetText("Winter Veil look")
    local modes = { { "auto", "Auto" }, { "on", "Always on" }, { "off", "Off" } }
    local modeBtns = {}
    for i, m in ipairs(modes) do
        local b = button(p, 96, 22, m[2], function()
            ns.db.opts.festive = m[1]
            ns.Fun.Play("click")
            SettingsChanged()
        end)
        b:SetPoint("TOPLEFT", 160 + (i - 1) * 100, -74)
        b.mode = m[1]
        modeBtns[i] = b
    end
    tip(modeBtns[1], "Auto turns on snow, holly and the candy-cane ribbon from Dec 15 to Jan 2.")
    syncs[#syncs + 1] = function()
        for _, b in ipairs(modeBtns) do
            if b.mode == ns.db.opts.festive then b:LockHighlight() else b:UnlockHighlight() end
        end
    end
    check("Falling snow (during Winter Veil)", -104,
        function() return ns.db.opts.snow end, function(v) ns.db.opts.snow = v end)
    check("Sounds (coins, map pings, record paydays)", -130,
        function() return ns.db.opts.sound end, function(v) ns.db.opts.sound = v end)
    check("Show minimap button", -156,
        function() return not ns.db.minimap.hide end, function(v) ns.db.minimap.hide = not v end,
        "Left-click opens the list. Right-click sends it to TomTom. Drag to move it.")

    section("Quest list", -196)
    check("Hide quests this character already completed", -220,
        function() return ns.db.opts.hideCompleted end, function(v) ns.db.opts.hideCompleted = v end)
    check("Hide quests too far above my level", -246,
        function() return ns.db.opts.hideHigh end, function(v) ns.db.opts.hideHigh = v end)
    stepper("Levels above me that still count", -274, "levelPad", 0, 10,
        "A quest more than this many levels above you is hidden when the box above is checked.")

    section("Waypoints", -314)
    stepper("Quests to send to TomTom at once", -340, "maxWaypoints", 1, 50,
        "Send All to TomTom adds this many, #1 first. Shift-click to change by 5.")

    -- Two-step confirm built into the button: Blizzard's StaticPopup system is
    -- shared with the game's own dialogs, so Gold Quests stays out of it.
    local reset
    local armed = false
    local function disarm()
        armed = false
        reset:SetText("Clear Recorded Quests...")
    end
    reset = button(p, 230, 24, "Clear Recorded Quests...", function()
        ns.Fun.Play("click")
        if not armed then
            armed = true
            reset:SetText("|cffff4040Click again to confirm|r")
            C_Timer.After(5, function() if armed then disarm() end end)
        else
            disarm()
            wipe(ns.db.quests)
            ns.Print("All recorded quests cleared. Your gold stats are kept.")
            ns.Refresh()
        end
    end)
    reset:SetPoint("TOPLEFT", 26, -374)
    tip(reset, "Deletes the list of recorded quests so it can be rebuilt. Click twice within 5 seconds.")

    local function sync() for _, s in ipairs(syncs) do s() end end
    settingsSyncs[#settingsSyncs + 1] = sync
    p:HookScript("OnShow", sync)
    return sync
end

-- Options > AddOns > Gold Quests
function ns.RegisterOptions()
    if ns.optionsRegistered or not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    ns.optionsRegistered = true
    pcall(function()
        local panel = CreateFrame("Frame")
        panel.name = "Gold Quests"
        local icon = panel:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(M .. "Icon")
        icon:SetSize(40, 40)
        icon:SetPoint("TOPRIGHT", -20, -6)
        BuildSettings(panel)
        local open = button(panel, 150, 24, "Open Gold Quests", function()
            if not (f and f:IsShown()) then ns.Toggle() end
        end)
        open:SetPoint("TOPLEFT", 270, -374)
        local category = Settings.RegisterCanvasLayoutCategory(panel, "Gold Quests")
        Settings.RegisterAddOnCategory(category)
    end)
end

local function makeCheck(label, key, x)
    local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", f, "TOPLEFT", x, CTRL_Y)
    cb:SetFrameLevel(f:GetFrameLevel() + 4)
    local fs = cb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    fs:SetText(label)
    cb:SetScript("OnClick", function(self)
        ns.db.opts[key] = self:GetChecked() and true or false
        offset = 0
        ns.Fun.Play("click")
        SyncAllSettings()
        ns.Refresh()
    end)
    checks[key] = cb
end

local function build()
    f = themedFrame("GoldQuestsFrame", FRAME_W, FRAME_H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    skin.bg = f.bg

    -- Snow sits above the background but below everything else.
    skin.snow = CreateFrame("Frame", nil, f)
    skin.snow:SetPoint("TOPLEFT", 8, -8)
    skin.snow:SetPoint("BOTTOMRIGHT", -8, 8)
    skin.snow:SetFrameLevel(f:GetFrameLevel() + 1)
    if skin.snow.SetClipsChildren then skin.snow:SetClipsChildren(true) end
    skin.flakes = {}
    for i = 1, FLAKES do
        local fl = skin.snow:CreateTexture(nil, "ARTWORK")
        fl:SetTexture(M .. "Snowflake")
        resetFlake(fl, false)
        fl:SetPoint("TOPLEFT", skin.snow, "TOPLEFT", fl.x, fl.y)
        skin.flakes[i] = fl
    end

    -- Title banner with the Gold Quests coin, sparkles and a rotating quip.
    local top = CreateFrame("Frame", nil, f)
    top:SetAllPoints(f)
    top:SetFrameLevel(f:GetFrameLevel() + 3)
    skin.top = top
    skin.banner = top:CreateTexture(nil, "ARTWORK")
    skin.banner:SetSize(540, 60)
    skin.banner:SetPoint("TOP", 6, -8)
    skin.icon = top:CreateTexture(nil, "OVERLAY")
    skin.icon:SetTexture(M .. "Icon")
    skin.icon:SetSize(70, 70)
    skin.icon:SetPoint("CENTER", skin.banner, "LEFT", 8, -1)
    skin.title = top:CreateFontString(nil, "OVERLAY")
    setFancyFont(skin.title, 28)
    skin.title:SetPoint("CENTER", skin.banner, "CENTER", 10, 8)
    skin.title:SetText("Gold Quests")
    skin.quip = top:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    skin.quip:SetPoint("CENTER", skin.banner, "CENTER", 10, -14)
    skin.quip:SetWidth(430)
    skin.quip:SetTextColor(1, 0.9, 0.65)
    skin.quip:SetText(ns.Fun.Quip())
    pcall(function()
        skin.quipFade = skin.quip:CreateAnimationGroup()
        alphaAnim(skin.quipFade, 0, 1, 0.8)
    end)
    local spots = { { -24, 26, 0 }, { 30, 22, 0.9 }, { 26, -28, 1.7 }, { 240, 18, 0.5 }, { -150, 20, 1.3 } }
    for _, sp in ipairs(spots) do
        local s = top:CreateTexture(nil, "OVERLAY")
        s:SetTexture(M .. "Sparkle")
        s:SetSize(18, 18)
        s:SetPoint("CENTER", sp[1] < 100 and sp[1] > -100 and skin.icon or skin.title, "CENTER", sp[1], sp[2])
        s:SetBlendMode("ADD")
        twinkle(s, sp[3], 2 + sp[3])
    end
    skin.ribbon = top:CreateTexture(nil, "ARTWORK")
    skin.ribbon:SetTexture(M .. "Ribbon")
    skin.ribbon:SetPoint("TOPLEFT", 10, -70)
    skin.ribbon:SetPoint("TOPRIGHT", -10, -70)
    skin.ribbon:SetHeight(6)
    skin.hollyL = top:CreateTexture(nil, "OVERLAY")
    skin.hollyL:SetTexture(M .. "Holly")
    skin.hollyL:SetSize(56, 56)
    skin.hollyL:SetPoint("TOPLEFT", -14, 16)
    skin.hollyR = top:CreateTexture(nil, "OVERLAY")
    skin.hollyR:SetTexture(M .. "Holly")
    skin.hollyR:SetSize(56, 56)
    skin.hollyR:SetPoint("TOPRIGHT", 14, 16)
    skin.hollyR:SetTexCoord(1, 0, 0, 1)

    skin.coins = {}
    for i = 1, 18 do
        local c = top:CreateTexture(nil, "OVERLAY")
        c:SetTexture(M .. "Coin")
        c:SetSize(16, 16)
        c:SetPoint("CENTER", skin.icon, "CENTER")
        c:Hide()
        pcall(function()
            local ag = c:CreateAnimationGroup()
            c.move = ag:CreateAnimation("Translation")
            c.move:SetDuration(1.1)
            if c.move.SetSmoothing then c.move:SetSmoothing("OUT") end
            scaleAnim(ag, 0.6, 1.3, 1.1)
            alphaAnim(ag, 1, 0, 0.5, nil, 0.6)
            ag:SetScript("OnFinished", function() c:Hide() end)
            c.anim = ag
        end)
        skin.coins[i] = c
    end

    -- Filters and zone scan
    makeCheck("This zone only", "zoneOnly", 16)
    makeCheck("Hide too-high level", "hideHigh", 140)
    makeCheck("Hide completed", "hideCompleted", 290)
    local scan = button(f, 100, 24, "Scan Zone", function() ns.Fun.Play("click"); ns.ScanZone() end)
    scan:SetPoint("TOPRIGHT", -16, CTRL_Y)
    skin.settingsBtn = button(f, 100, 24, "Settings", function() ns.Fun.Play("click"); ns.ToggleSettings() end)
    skin.settingsBtn:SetPoint("RIGHT", scan, "LEFT", -6, 0)

    -- Settings page: covers the list until "Back to List" is pressed.
    skin.settings = CreateFrame("Frame", nil, f)
    skin.settings:SetPoint("TOPLEFT", 12, HEADER_Y + 2)
    skin.settings:SetPoint("BOTTOMRIGHT", -12, 68)
    skin.settings:SetFrameLevel(f:GetFrameLevel() + 8)
    skin.settings:EnableMouse(true)
    local sbg = skin.settings:CreateTexture(nil, "BACKGROUND")
    sbg:SetPoint("TOPLEFT", skin.settings, "TOPLEFT")
    sbg:SetPoint("BOTTOMRIGHT", skin.settings, "BOTTOMRIGHT")
    sbg:SetColorTexture(0.03, 0.05, 0.08, 0.98)
    local sline = skin.settings:CreateTexture(nil, "ARTWORK")
    sline:SetPoint("TOPLEFT")
    sline:SetPoint("TOPRIGHT")
    sline:SetHeight(1)
    sline:SetColorTexture(1, 0.78, 0.3, 0.7)
    BuildSettings(skin.settings)
    skin.settings:Hide()

    -- Column headers on a thin gold-edged strip
    local hbar = f:CreateTexture(nil, "ARTWORK")
    hbar:SetPoint("TOPLEFT", 12, HEADER_Y + 2)
    hbar:SetPoint("TOPRIGHT", -12, HEADER_Y + 2)
    hbar:SetHeight(20)
    hbar:SetColorTexture(0, 0, 0, 0.45)
    local hline = f:CreateTexture(nil, "ARTWORK")
    hline:SetPoint("TOPLEFT", hbar, "BOTTOMLEFT")
    hline:SetPoint("TOPRIGHT", hbar, "BOTTOMRIGHT")
    hline:SetHeight(1)
    hline:SetColorTexture(1, 0.78, 0.3, 0.7)
    local function header(text, x, justify, w)
        local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h:SetPoint("TOPLEFT", f, "TOPLEFT", x, HEADER_Y - 2)
        h:SetWidth(w)
        h:SetJustifyH(justify)
        h:SetText(text)
    end
    header("Rank", 16, "LEFT", 40)
    header("Quest  /  where to find it", 62, "LEFT", 380)
    header("Gold paid v", FRAME_W - 176, "RIGHT", 150)

    -- The list scrolls with the mouse wheel (3 rows per notch, Shift for a page).
    listArea = CreateFrame("Frame", nil, f)
    listArea:SetPoint("TOPLEFT", 16, ROW_TOP)
    listArea:SetSize(FRAME_W - 32, ROWS * ROW_H)
    listArea:SetFrameLevel(f:GetFrameLevel() + 2)
    listArea:EnableMouseWheel(true)
    listArea:SetScript("OnMouseWheel", function(_, delta)
        offset = offset - delta * (IsShiftKeyDown() and ROWS or 3)
        drawRows()
    end)
    scrollText = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    scrollText:SetPoint("TOPRIGHT", listArea, "BOTTOMRIGHT", -4, -3)

    rows = {}
    for i = 1, ROWS do
        local row = CreateFrame("Button", nil, f)
        row:SetSize(FRAME_W - 32, ROW_H)
        row:SetPoint("TOPLEFT", 16, ROW_TOP - (i - 1) * ROW_H)
        row:SetFrameLevel(f:GetFrameLevel() + 3)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(row)
        bg:SetColorTexture(0, 0, 0, i % 2 == 0 and 0.35 or 0.2)
        row.glow = row:CreateTexture(nil, "BORDER")
        row.glow:SetTexture(M .. "Glow")
        row.glow:SetPoint("TOPLEFT", -6, 4)
        row.glow:SetPoint("BOTTOMRIGHT", 6, -4)
        row.glow:SetBlendMode("ADD")
        row.glow:Hide()
        pcall(function()
            row.glowAnim = row.glow:CreateAnimationGroup()
            row.glowAnim:SetLooping("BOUNCE")
            alphaAnim(row.glowAnim, 0.12, 0.4, 0.9)
        end)
        row.medal = row:CreateTexture(nil, "OVERLAY")
        row.medal:SetSize(26, 26)
        row.medal:SetPoint("LEFT", 6, 0)
        row.rank = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.rank:SetPoint("LEFT", 0, 0)
        row.rank:SetWidth(40)
        row.rank:SetJustifyH("CENTER")
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 46, -3)
        row.name:SetWidth(400)
        row.name:SetJustifyH("LEFT")
        if row.name.SetWordWrap then row.name:SetWordWrap(false) end
        row.where = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.where:SetPoint("BOTTOMLEFT", 46, 3)
        row.where:SetWidth(400)
        row.where:SetJustifyH("LEFT")
        row.where:SetTextColor(0.8, 0.8, 0.8)
        if row.where.SetWordWrap then row.where:SetWordWrap(false) end
        row.gold = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.gold:SetPoint("RIGHT", -10, 0)
        row.gold:SetJustifyH("RIGHT")
        row:EnableMouseWheel(true)
        row:SetScript("OnMouseWheel", function(_, delta) listArea:GetScript("OnMouseWheel")(listArea, delta) end)
        row:SetScript("OnEnter", rowOnEnter)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row:SetScript("OnClick", function(self, btn)
            if not self.rec then return end
            if btn == "RightButton" then
                ns.GoTo(self.rankNum, self.rec)
            else
                ns.ClickQuest(self.rankNum, self.rec)
            end
        end)
        rows[i] = row
    end

    emptyText = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    emptyText:SetPoint("TOP", f, "TOP", 0, ROW_TOP - 40)
    emptyText:SetWidth(FRAME_W - 80)
    emptyText:SetText("No ranked quests yet.\n\nTalk to quest givers, keep quests in your log, or press Scan Zone.\n"
        .. "Every quest with a gold reward is recorded and ranked here, #1 first.\n\n"
        .. "Your list is shared by all your characters.")

    -- Trophy bar: lifetime quest gold, turn-ins and best payday
    local tbar = CreateFrame("Frame", nil, f)
    tbar:SetPoint("BOTTOMLEFT", 12, 44)
    tbar:SetPoint("BOTTOMRIGHT", -12, 44)
    tbar:SetHeight(20)
    tbar:SetFrameLevel(f:GetFrameLevel() + 3)
    local tbg = tbar:CreateTexture(nil, "BACKGROUND")
    tbg:SetAllPoints(tbar)
    tbg:SetColorTexture(0, 0, 0, 0.45)
    local tline = tbar:CreateTexture(nil, "ARTWORK")
    tline:SetPoint("TOPLEFT")
    tline:SetPoint("TOPRIGHT")
    tline:SetHeight(1)
    tline:SetColorTexture(1, 0.78, 0.3, 0.7)
    local tcoin = tbar:CreateTexture(nil, "OVERLAY")
    tcoin:SetTexture(M .. "Coin")
    tcoin:SetSize(14, 14)
    tcoin:SetPoint("LEFT", 6, 0)
    skin.trophy = tbar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    skin.trophy:SetPoint("LEFT", tcoin, "RIGHT", 6, 0)
    skin.trophy:SetPoint("RIGHT", -6, 0)
    skin.trophy:SetJustifyH("LEFT")
    if skin.trophy.SetWordWrap then skin.trophy:SetWordWrap(false) end

    statusText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusText:SetPoint("BOTTOMLEFT", 16, 12)
    statusText:SetPoint("RIGHT", f, "RIGHT", -410, 0)
    statusText:SetJustifyH("LEFT")

    local clear = button(f, 116, 24, "Clear Waypoints", function() ns.Fun.Play("click"); ns.ClearWaypoints() end)
    clear:SetPoint("BOTTOMRIGHT", -14, 12)
    local copy = button(f, 116, 24, "Copy /way List", function() ns.Fun.Play("click"); ns.ShowCopy() end)
    copy:SetPoint("RIGHT", clear, "LEFT", -6, 0)
    local send = button(f, 150, 24, "Send All to TomTom", function() ns.SendAll() end)
    send:SetPoint("RIGHT", copy, "LEFT", -6, 0)

    -- A new quip every 25 seconds.
    local quipTime = 0
    f:SetScript("OnUpdate", function(_, dt)
        quipTime = quipTime + dt
        if quipTime >= 25 then
            quipTime = 0
            skin.quip:SetText(ns.Fun.Quip())
            if skin.quipFade then skin.quipFade:Play() end
        end
    end)

    f:SetScript("OnShow", function()
        ns.Fun.Play("open")
        ns.ScanLog()
        ns.ApplyTheme()
        ns.Refresh()
    end)
end

function ns.Toggle()
    if not f then build() end
    f:SetShown(not f:IsShown())
end

function ns.ToggleSettings(show)
    if not f then build() end
    if show == nil then show = not skin.settings:IsShown() end
    if show and not f:IsShown() then f:Show() end
    skin.settings:SetShown(show)
    skin.settingsBtn:SetText(show and "Back to List" or "Settings")
end

---------------------------------------------------------------------------
-- Copy window: the ranked /way list, ready for Ctrl+C
---------------------------------------------------------------------------
function ns.ShowCopy()
    local lines = {}
    for rank, rec in ipairs(ns.Ranked()) do
        local l = ns.WayLine(rank, rec)
        if l then lines[#lines + 1] = l end
    end
    if #lines == 0 then ns.Print("No quests with a known location yet.") return end
    if not ns.copy then
        local c = themedFrame("GoldQuestsCopyFrame", 600, 340)
        c:SetPoint("CENTER", 0, 40)
        c:SetFrameStrata("DIALOG")
        local t = c:CreateFontString(nil, "OVERLAY")
        setFancyFont(t, 18)
        t:SetTextColor(1, 0.84, 0.3)
        t:SetPoint("TOP", 0, -12)
        t:SetText("TomTom /way list")
        local hint = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hint:SetPoint("TOP", t, "BOTTOM", 0, -2)
        hint:SetText("Ranked #1 first. Press Ctrl+C to copy, Escape to close.")
        local box = c:CreateTexture(nil, "ARTWORK")
        box:SetPoint("TOPLEFT", 12, -50)
        box:SetPoint("BOTTOMRIGHT", -12, 12)
        box:SetColorTexture(0, 0, 0, 0.5)
        local sf = CreateFrame("ScrollFrame", nil, c, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 18, -56)
        sf:SetPoint("BOTTOMRIGHT", -34, 16)
        local eb = CreateFrame("EditBox", nil, sf)
        eb:SetMultiLine(true)
        eb:SetFontObject(ChatFontNormal)
        eb:SetWidth(540)
        eb:SetAutoFocus(false)
        eb:SetScript("OnEscapePressed", function() c:Hide() end)
        sf:SetScrollChild(eb)
        c.edit = eb
        ns.copy = c
        ns.ApplyTheme()
    end
    local c = ns.copy
    c.bg:SetTexture(M .. (ns.Fun.IsWinterVeil() and "BackgroundWinter" or "Background"))
    c.edit:SetText(table.concat(lines, "\n"))
    c:Show()
    c.edit:SetFocus()
    c.edit:HighlightText()
end

---------------------------------------------------------------------------
-- Minimap button: click opens the window, drag to move. /gq minimap hides it.
---------------------------------------------------------------------------
local mmButton

local function placeMinimapButton()
    local a = math.rad(ns.db.minimap.angle or 225)
    local r = (Minimap:GetWidth() / 2) + 5
    mmButton:ClearAllPoints()
    mmButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

function ns.UpdateMinimapButton()
    if mmButton then mmButton:SetShown(not ns.db.minimap.hide) end
end

function ns.CreateMinimapButton()
    if not Minimap or mmButton then return end
    mmButton = CreateFrame("Button", "GoldQuestsMinimapButton", Minimap)
    mmButton:SetSize(31, 31)
    mmButton:SetFrameStrata("MEDIUM")
    mmButton:SetFrameLevel(8)
    mmButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    mmButton:RegisterForDrag("LeftButton")
    mmButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    -- Same Gold Quests icon as the window and AddOns list (pile of gold, green locator).
    local icon = mmButton:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(M .. "Icon")
    icon:SetAllPoints(mmButton)
    mmButton:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then ns.SendAll() else ns.Toggle() end
    end)
    mmButton:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            ns.db.minimap.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
            placeMinimapButton()
        end)
    end)
    mmButton:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    mmButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Gold Quests")
        GameTooltip:AddLine("Left-click: quests ranked by gold", 1, 1, 1)
        GameTooltip:AddLine("Right-click: send the list to TomTom", 1, 1, 1)
        GameTooltip:AddLine("Drag to move. /gq minimap to hide.", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    mmButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    placeMinimapButton()
    ns.UpdateMinimapButton()
end

-- Created at login, exactly as CraftProfit does.
ns.On("PLAYER_LOGIN", function() ns.CreateMinimapButton() end)
