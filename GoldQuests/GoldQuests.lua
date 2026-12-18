-- Gold Quests: Core
-- Ranks quests by the gold they pay on completion (#1 = most gold),
-- records where each quest starts and is turned in, and sends them to
-- TomTom (or the built-in map pin) in ranking order.
--
-- WoW Forever has no public quest database, so the addon learns as you
-- play: every quest you open at a quest giver, carry in your log, turn in,
-- or find with a zone scan is recorded with its gold reward and location.
-- The list is account-wide, so alts benefit from what your main has seen.
local ADDON, ns = ...

ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local DB                                   -- GoldQuestsDB, set on load

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------

-- How trustworthy each gold figure is. A higher value is never overwritten
-- by a lower one.
local SOURCE_RANK = { map = 1, log = 2, dialog = 3, complete = 4, paid = 5 }
ns.SOURCE_LABEL = {
    map = "estimated (zone scan)",
    log = "quest log",
    dialog = "quest giver",
    complete = "turn-in window",
    paid = "actually paid",
}

function ns.Print(msg)
    print("|cffffd100Gold Quests:|r " .. tostring(msg))
end
local Print = ns.Print

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
    return nil
end
ns.SafeCall = SafeCall

function ns.PlainMoney(copper)
    copper = tonumber(copper) or 0
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    if g > 0 then return string.format("%dg %ds %dc", g, s, c) end
    if s > 0 then return string.format("%ds %dc", s, c) end
    return string.format("%dc", c)
end
local PlainMoney = ns.PlainMoney

function ns.Money(copper)
    if GetCoinTextureString then
        local s = SafeCall(GetCoinTextureString, copper or 0)
        if s then return s end
    end
    return PlainMoney(copper)
end

function ns.ZoneName(mapID)
    if not mapID then return "Unknown zone" end
    local info = SafeCall(C_Map.GetMapInfo, mapID)
    return (info and info.name) or ("Map " .. mapID)
end
local ZoneName = ns.ZoneName

local function PlayerPos()
    local mapID = SafeCall(C_Map.GetBestMapForUnit, "player")
    if not mapID then return nil end
    local pos = SafeCall(C_Map.GetPlayerMapPosition, mapID, "player")
    if not pos then return mapID end
    local x, y = pos:GetXY()
    return mapID, x, y
end
ns.PlayerPos = PlayerPos

local function CharKey()
    return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
end

local function IsCompleted(questID)
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        return SafeCall(C_QuestLog.IsQuestFlaggedCompleted, questID) and true or false
    end
    return false
end

function ns.InLog(questID)
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        return SafeCall(C_QuestLog.GetLogIndexForQuestID, questID) ~= nil
    end
    return false
end
local InLog = ns.InLog

local function LogRewardMoney(questID)
    -- Reads by questID only; never changes the quest log's selected quest,
    -- which belongs to Blizzard's quest log.
    return tonumber((SafeCall(GetQuestLogRewardMoney, questID)))
end

-------------------------------------------------------------------------------
-- Saved data
-------------------------------------------------------------------------------

local DEFAULT_OPTS = {
    zoneOnly = false,       -- only show quests that start or end in this zone
    hideHigh = true,        -- hide quests well above your level
    levelPad = 3,           -- "well above" = more than this many levels
    hideCompleted = true,   -- hide quests this character already finished
    maxWaypoints = 15,      -- how many to send to TomTom at once
    festive = "auto",       -- Winter Veil look: auto (Dec 15 - Jan 2), on, off
    snow = true,            -- snowfall in the window during Winter Veil
    sound = true,           -- coin and celebration sounds
}

local function InitDB()
    GoldQuestsDB = GoldQuestsDB or {}
    DB = GoldQuestsDB
    ns.db = DB
    DB.quests = DB.quests or {}
    DB.opts = DB.opts or {}
    for k, v in pairs(DEFAULT_OPTS) do
        if DB.opts[k] == nil then DB.opts[k] = v end
    end
    DB.stats = DB.stats or { earned = 0, turnedIn = 0 }
    DB.minimap = DB.minimap or { angle = 225, hide = false }
    DB.version = 2
end

local function GetRec(questID)
    local rec = DB.quests[questID]
    if not rec then
        rec = { id = questID, money = 0, faction = UnitFactionGroup("player") }
        DB.quests[questID] = rec
    end
    rec.seen = time()
    return rec
end

local function SetMoney(rec, copper, source)
    copper = tonumber(copper)
    if not copper then return end
    if source ~= "paid" and copper <= 0 then return end
    local old = SOURCE_RANK[rec.source or ""] or 0
    if SOURCE_RANK[source] >= old then
        rec.money = copper
        rec.source = source
    end
end

local function QuestLevel(questID)
    if C_QuestLog and C_QuestLog.GetQuestDifficultyLevel then
        return SafeCall(C_QuestLog.GetQuestDifficultyLevel, questID)
    end
end

local function Refresh()
    if ns.Refresh then ns.Refresh() end
end

-------------------------------------------------------------------------------
-- Fun: Winter Veil, sounds, quips, records
-------------------------------------------------------------------------------

local Fun = {}
ns.Fun = Fun

function Fun.IsWinterVeil()
    local mode = DB and DB.opts.festive or "auto"
    if mode == "on" then return true end
    if mode == "off" then return false end
    local t = date("*t")
    return (t.month == 12 and t.day >= 15) or (t.month == 1 and t.day <= 2)
end

local SOUNDS = {
    coin   = { "LOOT_WINDOW_COIN_SOUND", 120 },
    record = { "UI_EPICLOOT_TOAST", 31578, "LEVELUPSOUND", 888 },
    click  = { "IG_MAINMENU_OPTION_CHECKBOX_ON", 856 },
    open   = { "IG_QUEST_LOG_OPEN", 844, "IG_BACKPACK_OPEN", 862 },
    map    = { "MAP_PING", 3175 },
}

function Fun.Play(kind)
    if not (DB and DB.opts.sound) or not PlaySound then return end
    for _, s in ipairs(SOUNDS[kind] or {}) do
        local id = type(s) == "string" and SOUNDKIT and SOUNDKIT[s] or (type(s) == "number" and s or nil)
        if id and pcall(PlaySound, id, "Master") then return end
    end
end

local QUIPS = {
    "The best quests pay in gold. The rest pay in boar livers.",
    "Rank one first. Your coin purse will thank you.",
    "Every quest giver is a bank that doesn't know it yet.",
    "Gold today, mount training tomorrow.",
    "Don't skip the turn-in. That's where the gold is.",
    "A long run for a big payday is still a good run.",
    "Tip: hover a row to see who gives the quest and where.",
    "Tip: click a quest to open it in your quest log.",
    "Tip: right-click a quest for just its waypoint.",
    "Tip: Scan Zone records the quest markers in your zone.",
}
local WINTER_QUIPS = {
    "Greatfather Winter has a list. Yours is ranked by gold.",
    "Deck the halls with quest rewards!",
    "Tis the season to turn in for silver and gold.",
    "Best gift this Winter Veil: a quest that pays well.",
    "Snow is falling and so are the coins. Happy Winter Veil!",
    "Bundle up. The #1 quest might be across the snow.",
}

function Fun.Quip()
    local pool = QUIPS
    if Fun.IsWinterVeil() and math.random() < 0.6 then pool = WINTER_QUIPS end
    return pool[math.random(#pool)]
end

local function Celebrate(msg)
    Print("|cffffd200" .. msg .. "|r")
    if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
        RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo["RAID_WARNING"])
    end
    Fun.Play("record")
    if ns.FX and ns.FX.CoinBurst then ns.FX.CoinBurst(18) end
end

function Fun.TrophyText()
    local st = DB.stats
    local parts = {}
    parts[#parts + 1] = "Quest gold earned " .. ns.Money(st.earned or 0)
    parts[#parts + 1] = "Turn-ins: " .. (st.turnedIn or 0)
    if st.best then
        parts[#parts + 1] = "Best payday: " .. (st.best.title or "?") .. " " .. ns.Money(st.best.money)
    end
    return table.concat(parts, "   |cff8a6a3a·|r   ")
end

-------------------------------------------------------------------------------
-- Learning: quest giver, quest log, turn-in, zone scan
-------------------------------------------------------------------------------

local function OnQuestDetail()
    local questID = SafeCall(GetQuestID)
    if not questID or questID == 0 then return end
    local rec = GetRec(questID)
    rec.title = SafeCall(GetTitleText) or rec.title
    rec.level = QuestLevel(questID) or rec.level
    SetMoney(rec, SafeCall(GetRewardMoney), "dialog")
    local mapID, x, y = PlayerPos()
    if mapID and x then
        rec.start = {
            map = mapID, x = x, y = y,
            npc = UnitName("questnpc") or UnitName("npc") or rec.start and rec.start.npc,
        }
    end
    Refresh()
end

local function OnQuestComplete()
    local questID = SafeCall(GetQuestID)
    if not questID or questID == 0 then return end
    local rec = GetRec(questID)
    rec.title = SafeCall(GetTitleText) or rec.title
    SetMoney(rec, SafeCall(GetRewardMoney), "complete")
    local mapID, x, y = PlayerPos()
    if mapID and x then
        rec.finish = { map = mapID, x = x, y = y, npc = UnitName("questnpc") or UnitName("npc") }
    end
    Refresh()
end

local function OnQuestTurnedIn(questID, _, money)
    if not questID then return end
    local rec = GetRec(questID)
    SetMoney(rec, money or 0, "paid")
    rec.doneBy = rec.doneBy or {}
    rec.doneBy[CharKey()] = true
    money = tonumber(money) or 0
    if money > 0 then
        local st = DB.stats
        st.earned = (st.earned or 0) + money
        st.turnedIn = (st.turnedIn or 0) + 1
        if money > ((st.best and st.best.money) or 0) then
            st.best = { title = rec.title or ("Quest " .. questID), money = money, t = time() }
            Celebrate("New record payday! " .. st.best.title .. " paid " .. PlainMoney(money))
        else
            Fun.Play("coin")
        end
    end
    Refresh()
end

function ns.ScanLog()
    if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries) then return end
    local n = SafeCall(C_QuestLog.GetNumQuestLogEntries) or 0
    for i = 1, n do
        local info = SafeCall(C_QuestLog.GetInfo, i)
        if info and not info.isHeader and not info.isHidden
           and info.questID and info.questID > 0 then
            local rec = GetRec(info.questID)
            rec.title = info.title or rec.title
            rec.level = info.level or rec.level
            SetMoney(rec, LogRewardMoney(info.questID), "log")
            -- Where the quest wants you to go next (turn-in when complete).
            if C_QuestLog.GetNextWaypoint then
                local mapID, x, y = SafeCall(C_QuestLog.GetNextWaypoint, info.questID)
                if mapID and x and y then
                    rec.nextStep = { map = mapID, x = x, y = y }
                end
            end
        end
    end
end

-- Zone scan: asks the map for the available-quest markers ("!") in your
-- current zone, records their location, and tries to read the gold reward.
-- Gold from a scan is marked "estimated" until you open the quest.
function ns.ScanZone()
    local mapID = PlayerPos()
    if not mapID then Print("Can't read your current zone.") return end
    if not (C_QuestLine and C_QuestLine.GetAvailableQuestLines) then
        Print("This client doesn't expose available quests on the map. Talk to quest givers instead; every quest you open is recorded.")
        return
    end
    SafeCall(C_QuestLine.RequestQuestLinesForMap, mapID)
    Print("Scanning " .. ZoneName(mapID) .. "...")
    if ns.SetStatus then ns.SetStatus("Scanning " .. ZoneName(mapID) .. "...") end
    C_Timer.After(1.5, function()
        local lines = SafeCall(C_QuestLine.GetAvailableQuestLines, mapID) or {}
        local found = 0
        for _, q in ipairs(lines) do
            if q.questID and q.x and q.y and not IsCompleted(q.questID) then
                local rec = GetRec(q.questID)
                rec.title = rec.title or q.questName
                if not rec.start then
                    rec.start = { map = mapID, x = q.x, y = q.y }
                end
                if C_TaskQuest and C_TaskQuest.RequestPreloadRewardData then
                    SafeCall(C_TaskQuest.RequestPreloadRewardData, q.questID)
                end
                found = found + 1
            end
        end
        -- Reward data arrives asynchronously; read it after a short wait.
        C_Timer.After(1.5, function()
            local priced = 0
            for _, q in ipairs(lines) do
                local rec = q.questID and DB.quests[q.questID]
                if rec then
                    local m = LogRewardMoney(q.questID)
                    if m and m > 0 then
                        SetMoney(rec, m, "map")
                        priced = priced + 1
                    end
                end
            end
            Print(string.format("Found %d available quest(s) in %s, %d with a gold reward the map could read.",
                found, ZoneName(mapID), priced))
            if ns.SetStatus then ns.SetStatus(nil) end
            if priced > 0 then
                Fun.Play("coin")
                if ns.FX and ns.FX.CoinBurst then ns.FX.CoinBurst(10) end
            end
            Refresh()
        end)
    end)
end

-------------------------------------------------------------------------------
-- Ranking
-------------------------------------------------------------------------------

-- Where to send you for a quest: if it's in your log, the next step
-- (usually the turn-in); otherwise the quest giver.
function ns.Target(rec)
    if InLog(rec.id) then
        if rec.nextStep then return rec.nextStep, "Next step" end
        if rec.finish then return rec.finish, "Turn in" end
    end
    if rec.start then return rec.start, "Pick up" end
    if rec.finish then return rec.finish, "Turn in" end
    return nil, nil
end
local Target = ns.Target

function ns.Ranked()
    local list = {}
    local myFaction = UnitFactionGroup("player")
    local myLevel = UnitLevel("player") or 1
    local here = PlayerPos()
    local o = DB.opts
    for id, rec in pairs(DB.quests) do
        local keep = (rec.money or 0) > 0
        if keep and o.hideCompleted and IsCompleted(id) then keep = false end
        if keep and rec.faction and myFaction and rec.faction ~= myFaction then keep = false end
        if keep and o.hideHigh and rec.level and rec.level > myLevel + (o.levelPad or 3) then keep = false end
        if keep and o.zoneOnly then
            local s, f = rec.start, rec.finish
            keep = (s and s.map == here) or (f and f.map == here) or false
        end
        if keep then list[#list + 1] = rec end
    end
    table.sort(list, function(a, b)
        if a.money ~= b.money then return a.money > b.money end
        return (a.title or "") < (b.title or "")
    end)
    return list
end

function ns.WayLine(rank, rec)
    local t, kind = Target(rec)
    if not t then return nil end
    return string.format("/way %s %.1f %.1f %d. %s - %s (%s)",
        ZoneName(t.map), t.x * 100, t.y * 100, rank,
        rec.title or ("Quest " .. rec.id), PlainMoney(rec.money), kind)
end

function ns.CountRecorded()
    local n = 0
    for _ in pairs(DB.quests) do n = n + 1 end
    return n
end

-------------------------------------------------------------------------------
-- Waypoints
-------------------------------------------------------------------------------

local uids = {}

function ns.ClearWaypoints()
    if TomTom then
        for _, uid in ipairs(uids) do SafeCall(TomTom.RemoveWaypoint, TomTom, uid) end
    end
    wipe(uids)
    if C_Map.ClearUserWaypoint then SafeCall(C_Map.ClearUserWaypoint) end
end

local function SetBlizzardPin(t)
    if not (C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(t.map)) then
        return false
    end
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(t.map, t.x, t.y))
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        C_SuperTrack.SetSuperTrackedUserWaypoint(true)
    end
    return true
end

local function WaypointTitle(rank, rec, kind)
    return string.format("%d. %s (%s) - %s", rank, rec.title or rec.id, PlainMoney(rec.money), kind)
end

-- Open the game's quest log with this quest selected. Works with the modern quest log
-- (inside the world map) and, as a fallback, a classic-style QuestLogFrame. Opening
-- Blizzard windows is left alone in combat. Returns true when the log was opened.
function ns.OpenInQuestLog(rec)
    if not InLog(rec.id) then return false end
    if InCombatLockdown and InCombatLockdown() then
        Print("The quest log opens after combat; click the quest again then.")
        return false
    end
    if QuestMapFrame_OpenToQuestDetails then
        if pcall(QuestMapFrame_OpenToQuestDetails, rec.id) then return true end
    end
    if QuestLogFrame then
        if C_QuestLog and C_QuestLog.SetSelectedQuest then SafeCall(C_QuestLog.SetSelectedQuest, rec.id) end
        if not QuestLogFrame:IsShown() then
            if ToggleQuestLog then SafeCall(ToggleQuestLog) else SafeCall(ShowUIPanel, QuestLogFrame) end
        end
        local idx = SafeCall(C_QuestLog.GetLogIndexForQuestID, rec.id)
        if idx and QuestLog_SetSelection then SafeCall(QuestLog_SetSelection, idx) end
        if QuestLog_Update then SafeCall(QuestLog_Update) end
        return true
    end
    if ToggleQuestLog then
        if C_QuestLog and C_QuestLog.SetSelectedQuest then SafeCall(C_QuestLog.SetSelectedQuest, rec.id) end
        SafeCall(ToggleQuestLog)
        return true
    end
    return false
end

-- Left-click on a row: quest log with the quest selected, plus its waypoint.
function ns.ClickQuest(rank, rec)
    local opened = ns.OpenInQuestLog(rec)
    if not opened and not InLog(rec.id) then
        Print((rec.title or ("Quest " .. rec.id)) .. " isn't in your quest log yet, so here's a waypoint to pick it up.")
    end
    ns.GoTo(rank, rec)
end

-- Send one quest (row right-click, or as part of a left-click).
function ns.GoTo(rank, rec)
    local t, kind = Target(rec)
    if not t then Print("No location recorded yet for " .. (rec.title or rec.id) .. ".") return end
    local title = WaypointTitle(rank, rec, kind)
    if TomTom and TomTom.AddWaypoint then
        local uid = TomTom:AddWaypoint(t.map, t.x, t.y,
            { title = title, from = ADDON, persistent = false, minimap = true, world = true })
        if uid then
            table.insert(uids, uid)
            SafeCall(TomTom.SetCrazyArrow, TomTom, uid, 15, title)
        end
    elseif not SetBlizzardPin(t) then
        Print("Can't place a pin on this map.")
        return
    end
    Fun.Play("map")
    Print("Waypoint: " .. title)
end

-- Send the ranked list to TomTom, #1 first, with the arrow on #1.
function ns.SendAll()
    local list = ns.Ranked()
    if #list == 0 then Print("No ranked quests to send yet.") return end
    if not (TomTom and TomTom.AddWaypoint) then
        Print("TomTom isn't loaded, so only #1 goes on the map pin. Use Copy /way list for the rest.")
        for i, rec in ipairs(list) do
            local t = Target(rec)
            if t then
                SetBlizzardPin(t)
                Fun.Play("map")
                Print("Pinned #" .. i .. ": " .. (rec.title or rec.id))
                return
            end
        end
        return
    end
    ns.ClearWaypoints()
    local sent, first = 0, nil
    for rank, rec in ipairs(list) do
        if sent >= (DB.opts.maxWaypoints or 15) then break end
        local t, kind = Target(rec)
        if t then
            local title = WaypointTitle(rank, rec, kind)
            local uid = TomTom:AddWaypoint(t.map, t.x, t.y,
                { title = title, from = ADDON, persistent = false, minimap = true, world = true })
            if uid then
                table.insert(uids, uid)
                sent = sent + 1
                if not first then first = { uid = uid, title = title } end
            end
        end
    end
    if first then SafeCall(TomTom.SetCrazyArrow, TomTom, first.uid, 15, first.title) end
    Fun.Play("coin")
    if ns.FX and ns.FX.CoinBurst then ns.FX.CoinBurst(12) end
    Print(string.format("Sent %d waypoint(s) to TomTom in ranking order. Arrow is on #1.", sent))
end

-------------------------------------------------------------------------------
-- Slash commands
-------------------------------------------------------------------------------

SLASH_GOLDQUESTS1 = "/gq"
SLASH_GOLDQUESTS2 = "/goldquests"
SlashCmdList.GOLDQUESTS = function(msg)
    local cmd, arg = (msg or ""):lower():match("^(%S*)%s*(.-)$")
    if cmd == "" or cmd == "show" then
        ns.Toggle()
    elseif cmd == "settings" or cmd == "options" or cmd == "config" then
        ns.ToggleSettings(true)
    elseif cmd == "way" then
        local n = tonumber(arg) or 10
        local shown = 0
        for rank, rec in ipairs(ns.Ranked()) do
            local l = ns.WayLine(rank, rec)
            if l then print(l) shown = shown + 1 end
            if shown >= n then break end
        end
        if shown == 0 then Print("No quests with a known location yet.") end
    elseif cmd == "tomtom" or cmd == "send" then
        ns.SendAll()
    elseif cmd == "copy" then
        ns.ShowCopy()
    elseif cmd == "scan" then
        ns.ScanZone()
    elseif cmd == "max" and tonumber(arg) then
        DB.opts.maxWaypoints = math.max(1, math.min(50, tonumber(arg)))
        Print("Will send up to " .. DB.opts.maxWaypoints .. " waypoints.")
    elseif cmd == "festive" and (arg == "on" or arg == "off" or arg == "auto") then
        DB.opts.festive = arg
        Print("Winter Veil look: " .. arg .. (arg == "auto" and " (Dec 15 - Jan 2)" or ""))
        if ns.ApplyTheme then ns.ApplyTheme() end
    elseif cmd == "snow" then
        DB.opts.snow = not DB.opts.snow
        Print("Snowfall " .. (DB.opts.snow and "on" or "off") .. ".")
        if ns.ApplyTheme then ns.ApplyTheme() end
    elseif cmd == "sound" then
        DB.opts.sound = not DB.opts.sound
        Print("Sounds " .. (DB.opts.sound and "on" or "off") .. ".")
    elseif cmd == "minimap" then
        DB.minimap.hide = not DB.minimap.hide
        if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
        Print("Minimap button " .. (DB.minimap.hide and "hidden" or "shown") .. ".")
    elseif cmd == "reset" then
        if arg == "confirm" then
            wipe(DB.quests)
            Print("All recorded quests cleared.")
            Refresh()
        else
            Print("This deletes every recorded quest. Type /gq reset confirm to do it.")
        end
    else
        Print("Everything is in the window: type /gq, then press Settings. Also in Options > AddOns > Gold Quests.")
        Print("Commands:")
        print("  /gq - open the ranked list")
        print("  /gq way [n] - print the top n /way commands in chat (default 10)")
        print("  /gq tomtom - send the ranked list to TomTom, #1 first")
        print("  /gq copy - open a copyable /way list")
        print("  /gq scan - record available quests in this zone")
        print("  /gq max <n> - how many waypoints to send (1-50)")
        print("  /gq settings - open the settings page")
        print("  /gq reset - clear recorded quests")
    end
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------

-- Same pattern as CraftProfit: any file can call ns.On("EVENT", fn). An event this
-- client doesn't know or doesn't allow is skipped instead of stopping the addon, and an
-- error inside a handler is shown once in chat instead of breaking everything after it.
local eventFrame = CreateFrame("Frame")
local handlers = {}
ns.badEvents = {}

local function eventIsValid(event)
    if C_EventUtils and C_EventUtils.IsEventValid then return C_EventUtils.IsEventValid(event) end
    return true
end

function ns.On(event, fn)
    if not handlers[event] then
        local ok = eventIsValid(event) and pcall(eventFrame.RegisterEvent, eventFrame, event)
        if not ok then
            ns.badEvents[#ns.badEvents + 1] = event
            return
        end
        handlers[event] = {}
    end
    table.insert(handlers[event], fn)
end

local reported = {}
function ns.ReportError(where, err)
    local key = tostring(where) .. tostring(err)
    if reported[key] then return end
    reported[key] = true
    Print("|cffff4040error in " .. tostring(where) .. ": " .. tostring(err) .. "|r")
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for _, fn in ipairs(list) do
        local ok, err = pcall(fn, ...)
        if not ok then ns.ReportError(event, err) end
    end
end)

local logPending = false
local function QueueLogScan()
    if logPending or not DB then return end
    logPending = true
    C_Timer.After(1, function()
        logPending = false
        local ok, err = pcall(ns.ScanLog)
        if not ok then ns.ReportError("quest log scan", err) end
        Refresh()
    end)
end

-- Optional events (the game may not let addons have them) are listed here so a
-- missing one isn't reported as a problem.
local OPTIONAL = { ADDON_ACTION_FORBIDDEN = true, ADDON_ACTION_BLOCKED = true }

ns.On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    InitDB()
end)

ns.On("PLAYER_LOGIN", function()
    if not DB then InitDB() end
    QueueLogScan()
    if ns.RegisterOptions then ns.RegisterOptions() end
    for _, e in ipairs(ns.badEvents) do
        if not OPTIONAL[e] then Print("|cffff8040this client doesn't offer the event " .. e .. "; that part is off.|r") end
    end
    Print("loaded. Click the gold pile on the minimap, or type /gq.")
end)

ns.On("QUEST_DETAIL", function() if DB then OnQuestDetail() end end)
ns.On("QUEST_COMPLETE", function() if DB then OnQuestComplete() end end)
ns.On("QUEST_TURNED_IN", function(...) if DB then OnQuestTurnedIn(...) end end)
ns.On("QUEST_ACCEPTED", QueueLogScan)
ns.On("QUEST_LOG_UPDATE", QueueLogScan)
ns.On("ZONE_CHANGED_NEW_AREA", Refresh)

local function OnBlocked(who, what)
    if who == ADDON then
        Print("|cffff6060The game blocked " .. tostring(what) .. ". Please report this with what you were doing.|r")
    end
end
ns.On("ADDON_ACTION_FORBIDDEN", OnBlocked)
ns.On("ADDON_ACTION_BLOCKED", OnBlocked)
