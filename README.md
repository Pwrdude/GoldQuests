# Gold Quests

<img src="art/Icon-1024.png" width="96" alt="Gold Quests icon">

A World of Warcraft: Forever addon (client 1.60.x, Interface 16001; Forever uses the modern game
API) that ranks quests by the gold they pay on completion, #1 first, shows where to find each
one, and sends them to TomTom in that order.

## Look

| Gold rush (all year) | Winter Veil (Dec 15 - Jan 2) | Settings |
|---|---|---|
| ![Gold rush](art/screens/gold-rush.png) | ![Winter Veil](art/screens/winter-veil.png) | ![Settings](art/screens/settings.png) |

Mockups with example quests.

## Install

Copy the `GoldQuests` folder into `World of Warcraft\_forever_\Interface\AddOns\`, so you have
`AddOns\GoldQuests\GoldQuests.toc`. [TomTom](https://www.curseforge.com/wow/addons/tomtom) is
optional; without it Gold Quests uses the game's own map pin for #1.

## Use

Click the Gold Quests button on the minimap (or type `/gq`).

- **The list** ranks every recorded quest by gold. Each row shows the quest giver or turn-in
  NPC, the zone and coordinates. Hover a row for details. Click a quest to open it in your
  quest log (with its waypoint); right-click for the waypoint only.
- **Send All to TomTom** adds the ranked quests in order with the arrow on #1.
- **Copy /way List** opens one `/way` command per quest, ready for Ctrl+C.
- **Scan Zone** records the available-quest markers in your current zone.
- **Settings** holds every option: Winter Veil look, snow, sounds, minimap button, level
  range, how many waypoints to send, and clearing the recorded quests. The same page is
  under Options > AddOns > Gold Quests.

## Where the gold figures come from

Forever has no public quest database, so Gold Quests learns as you play. A figure is only
replaced by a more reliable one, in this order:

1. Zone scan (marked *est.*)
2. Quest log
3. Quest giver window
4. Turn-in window
5. Gold actually paid at turn-in

The list is saved account-wide, so every character benefits from what the others have seen.
Quests the current character has completed, and the other faction's quests, are hidden.

## Art

The interface textures in `GoldQuests/Media` are CraftProfit's (drawn by its
`art/make_media.py`). `art/make_icon.py` draws the Gold Quests icon, `art/make_icon.py minimap` the minimap
button's icon, and
`art/make_mockup.py [winter|goldrush] [settings]` draws the screenshots above. Both need Pillow.

## Releasing

1. Bump `## Version` in `GoldQuests/GoldQuests.toc`.
2. Add the release to `CHANGELOG.md`.
3. Commit as `Gold Quests X.Y.Z: summary`, tag `vX.Y.Z`, and push the tag.
