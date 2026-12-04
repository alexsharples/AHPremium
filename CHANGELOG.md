# Changelog

Changes to the AH Premium addon, newest first.

## 2.1.0 (2026-12-04)

- A quick AH search no longer makes every saved price fresh. A price now also needs Auctionator to have seen the item within "Prices stale after (hours)", counted in whole days and never less than one: today or yesterday, or up to 2 days ago at 48 hours. Older items with no auctions up show as stale, even straight after a full scan.

## 2.0.0 (2026-12-04)

- The two stale settings are now one, "Prices stale after (hours)", from 1 to 48 hours. Prices count as fresh for that long after your last Auctionator search on your realm and faction. The days setting is gone. If you had the hours setting on, your value is kept. If not, it's now 24, about the same as the old 1-day default. Until you've searched the AH on a faction, each item's own age is used instead, in whole days.
- Shorter tooltip lines. The "AH Premium:" label in front of the advice is gone, and the advice starts with a capital, for example "Sell on AH (+42% over vendor)". The colours are the same as before.

## 1.4.0 (2026-12-04)

- Looting and other bag changes no longer make AH Premium recheck bags that aren't open. No visible change, just less work.
- Fixed the ignored items window not updating when you used `/ahp ignore` or `/ahp unignore` while it was open.
- The check for bound items in tooltips now reads every "Soulbound", "Binds when picked up" and account-bound line, even if the game client doesn't define one of them. Before, one missing could stop the check early and let a bound item get advice.
- Fixed Bronze or Steel advice sometimes looking better than it was, right after login, before the game had loaded the other half's vendor price. The alloy is now left out until that price is known, usually by the next hover.
- Fixed "Stale after (hours)" counting an Auctionator scan on one faction as fresh prices for the other. Each faction on a realm now keeps its own last update time, as Auctionator keeps its own prices. Until you next scan or search at the AH on each faction, the day limit applies.
- Fixed bag coins in Bagnon not updating when you change a setting, ignore an item or close the auction house. They used to wait until Bagnon redrew the slot.
- Item prices and smelted bar prices now share one staleness check. No visible change.
- Fixed "Ignore vendor-bought items" sometimes missing items the first time you opened a vendor, before the game had loaded them. They're now learned on that first visit.
- Hovering ore you don't have, on the AH or at a vendor, now splits the Bronze or Steel advice by how many partners you carry, the same as when you have more ore than partners. Before, it read as if any amount could go to the alloy.

## 1.3.2 (2026-12-04)

- Fixed recipe tooltips (patterns, plans and the like) sometimes giving advice based on the price of the item they craft instead of the recipe itself.
- Fixed tradeable recipes getting no advice on their tooltip when the item they craft binds when picked up.

## 1.3.1 (2026-12-03)

- "Stale after (hours)" now replaces the day limit while it's on, instead of adding to it. Before, an item the last scan didn't list could still show as stale straight after a scan. Prices Auctionator hasn't seen in over 21 days are still always stale.

## 1.3.0 (2026-12-01)

- AH Premium now records the time Auctionator last updated prices on your realm, since Auctionator itself only keeps the date. It shows under the price breakdown, and `/ahp scan` prints it. Any Auctionator search counts as an update, not only a full scan.
- New "Stale after (hours)" setting marks prices stale when that last update is older than the limit. It's off (0) by default, so the existing day limit still applies alone.
- "Stale after (days)" can now be set to 0, so only prices Auctionator saw today count as fresh. Pair it with the hours setting for a tighter limit.
- Optional Journalator support. If you have Journalator installed, AH Premium checks how often you've sold an item before telling you to list it. Items that rarely sell, or are priced above anything you've sold them for, get "hold, list later" or "vendor it" instead, and the tooltip shows your chance of selling. Needs at least 3 past listings of the item. New settings: "Use Journalator sale history" and "Minimum sale rate" (default 50%). Hold items get no bag coin.

## 1.2.1 (2026-11-25)

- Bag refreshes do a little less work when checking smelting advice. No visible change.

## 1.2.0 (2026-11-25)

- Ore now gets smelting advice. If a bar sells for more than the ore, the tooltip tells you to smelt it first, and the bag coin agrees. Covers Copper, Tin, Silver, Iron, Gold, Mithril, Truesilver, Thorium and Dark Iron, plus Bronze and Steel when you're carrying the other half. Only recipes your character knows are suggested.
- If you have more ore than partners for an alloy (say 20 Copper and 3 Tin), the advice is split: how many to make into Bronze, and what to do with the rest.
- Items a vendor always has in stock, such as food, water and arrows, are skipped once you've seen them at a vendor. Turn this off with "Ignore vendor-bought items".
- The price lines under the verdict are now hidden by default. Turn on "Show price breakdown" in the options to get them back.

## 1.1.2 (2026-11-23)

- The grey vendor coin now sits in the top right of the slot, so it no longer covers the stack count.

## 1.1.1 (2026-11-23)

- AH Premium now sits under the Auctions group in the addon list.

## 1.1 (2026-11-23)

- Tooltips on bag items show the stack total (AH after cut / vendor) when the stack is above 1.
- Bag slots get a grey coin for items better sold to a vendor. Turn it off with "Show vendor icon".
- Bag icons refresh when the auction house closes, so they update after a fresh Auctionator scan.

## 1.0 (2026-11-22)

- First release. Adds a tooltip line saying whether to sell on the AH or vendor, a coin on bag slots worth selling on the AH, stale price marking, and a per-character ignore list (`/ahp list`).
