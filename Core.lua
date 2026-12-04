local ADDON, SW = ...
_G.AHPremium = SW

SW.callerID = "AHPremium"
SW.AH_CUT = 0.05

SW.defaults = {
  thresholdPct = 10, -- AH net must beat vendor by this many percent
  staleHours = 24, -- 1 to 48: stale when Auctionator last updated this realm and faction longer ago, or the item is older in whole days (at least 1)
  includeJunk = false, -- grey (poor quality) items are skipped unless this is on
  showTooltip = true,
  showPriceBreakdown = false, -- price lines under the tooltip verdict
  showBagIcon = true,
  showVendorIcon = true,
  ignoreVendorItems = true, -- skip items seen on a vendor with unlimited stock (food, water, arrows)
  useSaleHistory = true, -- weigh Journalator's sale history when it's installed
  minSaleRatePct = 50, -- below this chance of selling, an AH item becomes hold or vendor
}

-- On Forever, Auctionator keeps separate prices per faction, so a scan on one
-- faction says nothing about how fresh the other's prices are.
local function scanKey()
  return GetRealmName() .. " " .. (UnitFactionGroup("player") or "")
end

local function initDB()
  AHPremiumDB = AHPremiumDB or {}
  for k, v in pairs(SW.defaults) do
    if AHPremiumDB[k] == nil then
      AHPremiumDB[k] = v
    end
  end
  -- Before 2.0.0 there was also a day limit, and hours could be 0 (off). Those
  -- players move to the 24-hour default, about the same as the old 1-day default.
  if AHPremiumDB.staleHours < 1 then AHPremiumDB.staleHours = SW.defaults.staleHours end
  AHPremiumDB.staleDays = nil
  AHPremiumDB.vendorItems = AHPremiumDB.vendorItems or {} -- [itemID] = true, learned at vendors
  AHPremiumDB.lastScan = AHPremiumDB.lastScan or {} -- ["realm faction"] = time() of Auctionator's last price update
  SW.db = AHPremiumDB

  AHPremiumCharDB = AHPremiumCharDB or {}
  AHPremiumCharDB.ignored = AHPremiumCharDB.ignored or {} -- [itemID] = true
  SW.charDB = AHPremiumCharDB

  -- Auctionator only stores the day an item was seen, so keep our own clock time.
  -- The callback gets no details: a full scan and a one-item search look the same.
  if Auctionator and Auctionator.API and Auctionator.API.v1 and Auctionator.API.v1.RegisterForDBUpdate then
    pcall(Auctionator.API.v1.RegisterForDBUpdate, SW.callerID, function()
      SW.db.lastScan[scanKey()] = time()
    end)
  end
end

function SW.LastScan()
  return SW.db and SW.db.lastScan[scanKey()]
end

-- "14:32 (3h ago)", or with the date when it wasn't today. nil if never recorded.
function SW.LastScanText()
  local t = SW.LastScan()
  if not t then return nil end
  local mins = math.max(0, math.floor((time() - t) / 60))
  local ago = mins < 60 and mins .. "m"
    or mins < 2880 and math.floor(mins / 60) .. "h"
    or math.floor(mins / 1440) .. "d"
  local when = date("%Y%m%d", t) == date("%Y%m%d") and date("%H:%M", t) or date("%d %b %H:%M", t)
  return when .. " (" .. ago .. " ago)"
end

-- Whether an AH price of this age (Auctionator's, in days) is stale. Shared by
-- SW.Evaluate and the bar prices in Smelting.lua, so both follow one rule.
-- Auctionator returns nil for age when the last sighting was over 21 days ago.
-- The item's own age must be within the hours limit in whole days, and at least
-- 1 so a limit under 24 hours doesn't make every price stale at the day
-- rollover: up to 47 hours means seen today or yesterday, 48 means up to 2 days
-- ago. Once an update is recorded for this realm and faction, its time must be
-- within the limit too. Both are needed because any search, even for one item,
-- counts as an update.
function SW.IsStale(age)
  if age == nil then return true end
  if age > math.max(1, math.floor(SW.db.staleHours / 24)) then return true end
  local last = SW.LastScan()
  return last ~= nil and time() - last > SW.db.staleHours * 3600
end

function SW.ItemID(link)
  local id = link and link:match("item:(%d+)")
  return id and tonumber(id)
end

-- A bar replaces the verdict when it beats the ore on the AH (and any bar already
-- chosen) and clears the vendor threshold. Bar prices are already fresh, so the
-- verdict isn't stale. A capped alloy goes last and keeps the verdict it replaced
-- as `rest`, for the ore it has no partner for. Kept outside SW.Evaluate so bag
-- refreshes don't create a closure per slot.
local function smeltOver(result, bar, sellPrice)
  -- Ore that rarely sells is compared on its expected return, not its list price.
  local oreNet = result.expectedNet or result.ahNet or 0
  if not bar or bar.net <= math.max(oreNet, result.smeltBar and result.smeltBar.net or 0) then return end
  local pct = sellPrice > 0 and bar.net / sellPrice - 1 or nil
  if pct and pct < SW.db.thresholdPct / 100 then return end
  if bar.limit then
    result.rest = { verdict = result.verdict, pct = result.pct, smeltBar = result.smeltBar, stale = result.stale,
      saleChance = result.saleChance }
  end
  result.verdict, result.smeltBar, result.pct, result.stale = "smelt", bar, pct, false
end

-- Returns a table, or nil when there is nothing worth showing.
--   verdict: "ah", "hold", "vendor", "smelt", "ahonly", "nodata"
--   ahPrice / vendorPrice: per item, copper. ahNet is ahPrice after the AH cut.
--   pct: ahNet / vendorPrice - 1, or the best bar's for "smelt" (nil when vendorPrice is 0)
--   stale: from SW.IsStale. True when the item is older than staleHours in whole
--     days (at least 1), or this realm and faction's last Auctionator update is older than
--     staleHours (prices over 21 days old are always stale)
--   smelt: bar prices for ores the player can smelt; smeltBar: the best, when verdict is "smelt"
--   rest: { verdict, pct, smeltBar, stale, saleChance } for ore left over when smeltBar.limit caps an alloy
--   saleChance, sold, failed: from Journalator's sale history, when it was used
--   expectedNet: saleChance x ahNet, set when a low sale chance changed the verdict
-- notInBags: how many of the item are on show outside the bags (a loot slot), so
-- alloy advice is capped against them too.
function SW.Evaluate(link, isBound, notInBags)
  if not link then return nil end

  local itemID = SW.ItemID(link)
  if itemID and SW.charDB and SW.charDB.ignored[itemID] then return nil end
  if itemID and SW.db.ignoreVendorItems and SW.db.vendorItems[itemID] then return nil end

  local name, _, quality, _, _, _, _, _, _, _, sellPrice, _, _, bindType = C_Item.GetItemInfo(link)
  if sellPrice == nil then return nil end -- item info not cached yet

  if quality == 0 and not SW.db.includeJunk then return nil end

  -- Soulbound, bind on pickup and quest items can't go on the AH.
  if isBound or bindType == 1 or bindType == 4 then return nil end

  local ahPrice, age
  if Auctionator and Auctionator.API and Auctionator.API.v1 then
    local ok, price = pcall(Auctionator.API.v1.GetAuctionPriceByItemLink, SW.callerID, link)
    if ok then ahPrice = price end
    if ahPrice then
      local okAge, a = pcall(Auctionator.API.v1.GetAuctionAgeByItemLink, SW.callerID, link)
      if okAge then age = a end
    end
  end

  local result = { vendorPrice = sellPrice, ahPrice = ahPrice }
  if ahPrice then
    result.stale = SW.IsStale(age)
    result.ahNet = ahPrice * (1 - SW.AH_CUT)
    if sellPrice == 0 then
      result.verdict = "ahonly"
    else
      result.pct = result.ahNet / sellPrice - 1
      result.verdict = result.pct >= SW.db.thresholdPct / 100 and "ah" or "vendor"
    end
  elseif sellPrice > 0 then
    result.verdict = "nodata"
  end

  -- An AH verdict only stands if the item tends to sell. Below the cut-off, hold it
  -- while the expected return (chance x AH price) still beats the vendor, else vendor.
  if SW.db.useSaleHistory and (result.verdict == "ah" or result.verdict == "ahonly") then
    local h = SW.SaleHistory(name, ahPrice)
    if h then
      result.saleChance, result.sold, result.failed = h.chance, h.sold, h.failed
      if h.chance < SW.db.minSaleRatePct / 100 then
        result.expectedNet = h.chance * result.ahNet
        local holds = result.verdict == "ahonly" or result.expectedNet >= sellPrice
        result.verdict = holds and "hold" or "vendor"
        -- Vendoring because it won't sell: show the expected AH return, not the list price.
        if not holds then result.pct = result.expectedNet / sellPrice - 1 end
      end
    end
  end

  result.smelt = SW.SmeltPrices(itemID, notInBags)
  local full, capped
  for _, bar in ipairs(result.smelt or {}) do
    if bar.limit then
      if not capped or bar.net > capped.net then capped = bar end
    elseif not full or bar.net > full.net then
      full = bar
    end
  end
  smeltOver(result, full, sellPrice)
  smeltOver(result, capped, sellPrice)

  if not result.verdict then return nil end
  return result
end

-- Remember items a vendor always has in stock, so they can be skipped. Limited-stock
-- and extended-cost (honour, tokens) entries are left out. Runs once per vendor window.
local function learnVendorItems()
  if not SW.db then return end
  local known, changed = SW.db.vendorItems, false
  for i = 1, GetMerchantNumItems() do
    local numAvailable, extendedCost
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
      local info = C_MerchantFrame.GetItemInfo(i)
      if info then numAvailable, extendedCost = info.numAvailable, info.hasExtendedCost end
    elseif GetMerchantItemInfo then
      local _
      _, _, _, _, numAvailable, _, _, extendedCost = GetMerchantItemInfo(i)
    end
    if numAvailable == -1 and not extendedCost then
      -- The link is nil until the item is cached; the ID isn't, so a first visit counts.
      local id = GetMerchantItemID and GetMerchantItemID(i) or SW.ItemID(GetMerchantItemLink(i))
      if id and not known[id] then
        known[id] = true
        changed = true
      end
    end
  end
  if changed and SW.RefreshBags then SW.RefreshBags() end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("MERCHANT_SHOW")
frame:SetScript("OnEvent", function(_, event, name)
  if event == "MERCHANT_SHOW" then
    learnVendorItems()
  elseif name == ADDON then
    initDB()
    frame:UnregisterEvent("ADDON_LOADED")
  end
end)
