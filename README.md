# AH Premium

A World of Warcraft: Forever addon that tells you whether an item is worth more on the auction house or at a vendor, so you don't have to work it out.

## What it does

Hover over any item and AH Premium tells you whether to sell it on the AH or vendor it, and by how much one beats the other. It allows for the auction house's cut, so the numbers are what you'd actually take home.

- **Coins on your bags.** A gold coin marks items worth putting on the AH, and a grey coin marks ones you should vendor. You can sort through a full bag at a glance.
- **Smelting tips for miners.** If bars sell for more than the ore, it says so. It can suggest Bronze or Steel when you're carrying the other ingredient, and tells you how many to make.
- **Leaves out what doesn't matter.** Soulbound items, vendor basics like food and water, and anything you've chosen to hide get no advice.
- **Flags old prices.** Advice based on old prices is dimmed, so you know to check the AH again first.
- **Knows what actually sells.** With [Journalator](https://www.curseforge.com/wow/addons/journalator) installed, it checks how often you've sold an item before. If it rarely sells, you're told to hold it or vendor it instead of listing it.

AH Premium uses the prices [Auctionator](https://www.curseforge.com/wow/addons/auctionator) already saves, so you need Auctionator installed and at least one AH scan or search.

## How it works

**Prices.** AH Premium doesn't scan the auction house. It reads each item's last-seen price and its age from Auctionator's public API, and the vendor price from the game's item info. Prices are per item, and the price breakdown adds a line for the whole stack.

**The verdict.** The AH price, less the 5% AH cut, is compared with the vendor price. If it beats the vendor by at least the "AH premium over vendor" setting (10% by default), the tooltip reads "Sell on AH (+X% over vendor)". Otherwise it reads "Vendor it (AH +X%)". Items with no vendor price show "No vendor price, AH only", and items Auctionator hasn't seen show "No AH data".

**Stale prices.** AH Premium notes the clock time of each Auctionator update, per realm and faction, since Auctionator keeps separate prices for each faction on Forever. A price is stale once that update is older than "Prices stale after (hours)" (1 to 48, 24 by default), or once the item itself is older than that limit. Auctionator only records the day it last saw an item, so for the item the hours are turned into whole days, never less than one: up to 47 hours means seen today or yesterday, and 48 means up to 2 days ago. Both checks are needed because any Auctionator search counts as an update, even for one item. A search can still freshen items seen within those days, but not older ones. An item with no auctions up goes stale once it's older than that, even straight after a full scan. Until an update is recorded on a faction, only the item's age counts. Prices over 21 days old are always stale. A stale verdict is dimmed and tagged "(stale)", and gets no bag coin.

**Smelting.** Classic ores get advice only for smelting recipes your character knows. If the bar's AH price, after the cut, beats the ore's AH price after the cut and clears the vendor threshold, the advice is "Smelt to …, sell on AH". For Bronze and Steel, the other half's best price (AH or vendor, as a bar or as ore) is taken off the alloy's value, because smelting uses it up. Alloy advice is capped at the partners you carry. With more ore than partners, it reads "Smelt N to …", with a second "The rest, …" line for the leftover ore. Bar prices must be fresh to count.

**Sale history.** With Journalator's Statistics module loaded, AH Premium looks up how many times you've listed the item on this realm and how many sold. It needs at least 3 past listings. If today's AH price is above the most you've sold it for, the sale rate is scaled down to match. Below "Minimum sale rate" (50% by default), the advice becomes "Hold, list later" if the expected return (sale rate × AH price after cut) still beats the vendor, and "Vendor it" if it doesn't. Turn this off with "Use Journalator sale history".

**What's skipped.**
- Soulbound, bind-on-pickup and quest items
- Grey items, unless "Include junk" is on
- Items you've ignored, which are kept per character
- Items a vendor sells in unlimited stock, such as food, water and arrows. They're learned, account-wide, each time you open a vendor. Limited-stock items and those bought with tokens or honour still get advice.

**Bag coins.** These work with the default bags (separate or combined) and with Bagnon. They're refreshed when your bags change, when you close the AH, and when you change a setting or ignore an item. Bags that aren't open are skipped, and their coins are redrawn when they open.

**Saved data.** Settings, learned vendor items and the last update times are saved account-wide in `AHPremiumDB`. Your ignore list is saved per character in `AHPremiumCharDB`.

## Settings

Type `/ahp`, or open Esc > Options > AddOns > AH Premium. Turn on "Show price breakdown" to see the AH, vendor and smelted prices under the tooltip line.

- `/ahp ignore [item link]` hides advice for an item on the current character, and `/ahp unignore [item link]` brings it back. Shift-click the item to insert its link.
- `/ahp list` shows the items you've ignored.
- `/ahp scan` shows when Auctionator last updated prices for your realm and faction.

## Requirements

[Auctionator](https://www.curseforge.com/wow/addons/auctionator) must be installed and enabled. AH Premium doesn't collect prices itself. It reads the ones Auctionator saves, so the addon won't load without it.

Install Auctionator first, then run a scan at the auction house (Auctionator's full scan, or just search for the items you care about). Items Auctionator hasn't seen show "No AH data".

## Install

1. Install Auctionator (see above).
2. Extract the AH Premium zip into your WoW Forever addon directory (`World of Warcraft\_forever_\Interface\AddOns\`).
3. Restart the game.

## Install for development

Keep the repo here and link it into the game:

```powershell
New-Item -ItemType Junction -Path "I:\Games\World of Warcraft\_forever_\Interface\AddOns\AHPremium" -Target C:\dev\AHPremium
```

Then `/reload` in game after each change. A new or renamed file, or a TOC change, needs a full restart of the client.

## Licence

Copyright (c) 2026 Alex Sharples. Licensed under the GNU General Public License v3.0. See [LICENSE](LICENSE).
