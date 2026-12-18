# Changelog

Versions follow `MAJOR.MINOR.PATCH`. Each release is tagged `vX.Y.Z` and its number is the
`## Version` line in `GoldQuests/GoldQuests.toc`.

## 1.4.1 – 2026-12-18
- The minimap button now shows the main Gold Quests icon (pile of gold with the green
  locator badge) instead of the badge-free minimap version, which was removed.

## 1.4.0 – 2026-12-18
- Click a quest in the list to open the game's quest log with that quest selected (and set its
  waypoint). Uses `QuestMapFrame_OpenToQuestDetails`, with a classic-style `QuestLogFrame`
  fallback. Out of combat only; in combat it says to click again afterwards.
- A quest you haven't picked up yet gets a waypoint to its quest giver and a note in chat.
- Right-click a quest for the waypoint only. The row tooltip says which click does what.

## 1.3.1 – 2026-12-18
- Fix: Gold Quests didn't load in game (no minimap button, nothing recorded) since 1.2.1.
  1.2.1 registered `ADDON_ACTION_FORBIDDEN` and `ADDON_ACTION_BLOCKED` directly; when the
  client refuses an event, `RegisterEvent` raises an error and the rest of the file never ran.
- Events now use CraftProfit's pattern: `ns.On("EVENT", fn)` checks the event with
  `C_EventUtils.IsEventValid`, registers it inside `pcall`, and skips one the client doesn't
  offer. An error inside a handler is shown once in chat instead of breaking the addon.
- The minimap button is created at `PLAYER_LOGIN` from UI.lua, as CraftProfit does.

## 1.3.0 – 2026-12-18
- New icon in CraftProfit's style: bronze ring and dark field around a pile of gold coins
  (two stacks behind a heap), with the green map-pin badge. Shown in the window banner and
  the AddOns list.
- Minimap button has its own icon: the same pile with bigger, fewer coins and a heavier ring,
  without the badge, so it reads at the button's ~31 pixels.
- `art/make_icon.py` draws the icon; `art/make_icon.py minimap` draws the minimap icon.

## 1.2.1 – 2026-12-18
- Fix: "Gold Quests has been blocked from an action only available to the Blizzard UI".
  1.2.0 reassigned Blizzard's global `StaticPopupDialogs` table, which tainted the game's own
  pop-ups (delete item, abandon quest and others) so their protected actions were blocked and
  blamed on Gold Quests. Gold Quests no longer uses StaticPopup at all: Clear Recorded Quests
  now asks by turning into "Click again to confirm" for 5 seconds.
- The Options panel's Open Gold Quests button no longer calls `HideUIPanel` on Blizzard's
  settings window.
- Reading a quest's gold never changes the quest log's selected quest.
- If the game ever blocks a Gold Quests action again, the blocked function is named in chat.

## 1.2.0 – 2026-12-18
- Settings page in the window (**Settings** button next to Scan Zone), and the same page under
  Options > AddOns > Gold Quests. Everything that used to need a slash command is there:
  Winter Veil look (Auto / Always on / Off), falling snow, sounds, minimap button, hide
  completed, hide too-high quests and how many levels count as too high, how many quests to
  send to TomTom, and Clear Recorded Quests (asks first).
- `/gq settings` opens the settings page. `/gq` still opens the list.
- The settings page background is anchored to its frame explicitly; a no-argument
  `SetAllPoints()` leaves a region unplaced on Forever's client.
- First version kept in this repository.

## 1.1.0 – 2026-12-18
- Festive look matching CraftProfit: gold-rush theme all year and a Winter Veil theme
  Dec 15 - Jan 2 (snow-capped banner, holly, candy-cane ribbon, falling snow).
- Gold, silver and bronze medals with a pulsing glow on the three best-paying quests.
- Coin burst and sounds on zone scans and when waypoints go to TomTom; fanfare and a
  raid-warning banner when a turn-in pays more than any quest before it.
- Trophy bar: quest gold earned, turn-ins and best payday.
- Gold Quests icon (gold coin with a quest "!" and a map pin) in the window, the AddOns list
  and on a minimap button (left-click: list, right-click: send to TomTom).
- Styled copy window for the `/way` list.

## 1.0.0 – 2026-12-18
- Ranks quests by the gold they pay on completion, #1 first.
- Learns as you play: quest giver window, quest log, turn-in window, the gold actually paid at
  turn-in, and a zone scan of the map's available-quest markers. Records the quest giver,
  turn-in NPC and coordinates. Account-wide list.
- Filters: this zone only, hide too-high level, hide completed; other faction's quests are hidden.
- Click a row for a single waypoint; Send All to TomTom adds the ranked list in order with the
  arrow on #1; Copy /way List gives one `/way` command per quest. Falls back to the game's own
  map pin without TomTom.
