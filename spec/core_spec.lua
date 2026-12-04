local wow = require("spec.helpers.wow")

local FILES = { "Core.lua", "Smelting.lua", "SaleHistory.lua" }
local ITEM = 1000
local LINK = wow.link(ITEM, "Thing")

describe("SW.ItemID", function()
  local SW = wow.load(FILES)

  it("reads the item ID from a link", function()
    assert.equals(ITEM, SW.ItemID(LINK))
  end)

  it("returns nil for nil or a non-item link", function()
    assert.is_nil(SW.ItemID(nil))
    assert.is_nil(SW.ItemID("|Hspell:123|h[Fireball]|h"))
  end)
end)

describe("SW.Evaluate", function()
  local SW, env

  -- sellPrice 100 throughout. With the 5% cut, an AH price of 200 nets 190.
  local function setup(opts)
    SW, env = wow.load(FILES, opts)
    env.items[ITEM] = { name = "Thing", quality = 1, sellPrice = 100, bindType = 0 }
  end

  before_each(function() setup() end)

  it("says ah when the AH net beats vendor by the threshold", function()
    env.prices[ITEM], env.ages[ITEM] = 200, 0
    local r = SW.Evaluate(LINK)
    assert.equals("ah", r.verdict)
    assert.equals(190, r.ahNet)
    assert.is_false(r.stale)
  end)

  it("says vendor when the AH net is under the threshold", function()
    env.prices[ITEM], env.ages[ITEM] = 110, 0 -- nets 104.5, 4.5% over vendor
    assert.equals("vendor", SW.Evaluate(LINK).verdict)
  end)

  it("says ahonly when the item has no vendor price", function()
    env.items[ITEM].sellPrice = 0
    env.prices[ITEM], env.ages[ITEM] = 500, 0
    local r = SW.Evaluate(LINK)
    assert.equals("ahonly", r.verdict)
    assert.is_nil(r.pct)
  end)

  it("says nodata when there's a vendor price but no AH price", function()
    assert.equals("nodata", SW.Evaluate(LINK).verdict)
  end)

  it("returns nil with neither price, or before item info is cached", function()
    env.items[ITEM].sellPrice = 0
    assert.is_nil(SW.Evaluate(LINK))
    env.items[ITEM] = nil
    assert.is_nil(SW.Evaluate(LINK))
  end)

  it("skips bound, bind on pickup and quest items", function()
    env.prices[ITEM], env.ages[ITEM] = 200, 0
    assert.is_nil(SW.Evaluate(LINK, true))
    env.items[ITEM].bindType = 1
    assert.is_nil(SW.Evaluate(LINK))
    env.items[ITEM].bindType = 4
    assert.is_nil(SW.Evaluate(LINK))
  end)

  it("skips junk unless includeJunk is on", function()
    env.items[ITEM].quality = 0
    env.prices[ITEM], env.ages[ITEM] = 200, 0
    assert.is_nil(SW.Evaluate(LINK))
    SW.db.includeJunk = true
    assert.equals("ah", SW.Evaluate(LINK).verdict)
  end)

  it("skips ignored items and learned vendor items", function()
    env.prices[ITEM], env.ages[ITEM] = 200, 0
    SW.charDB.ignored[ITEM] = true
    assert.is_nil(SW.Evaluate(LINK))
    SW.charDB.ignored[ITEM] = nil
    SW.db.vendorItems[ITEM] = true
    assert.is_nil(SW.Evaluate(LINK))
    SW.db.ignoreVendorItems = false
    assert.equals("ah", SW.Evaluate(LINK).verdict)
  end)

  describe("staleness", function()
    it("uses the item's age until a scan is recorded: 24 hours means today or yesterday", function()
      env.prices[ITEM], env.ages[ITEM] = 200, 2
      assert.is_true(SW.Evaluate(LINK).stale)
      env.ages[ITEM] = nil -- over 21 days
      assert.is_true(SW.Evaluate(LINK).stale)
      env.ages[ITEM] = 1
      assert.is_false(SW.Evaluate(LINK).stale)
    end)

    it("adds the hours rule once a scan is recorded", function()
      SW.db.staleHours = 2
      env.prices[ITEM], env.ages[ITEM] = 200, 0
      env.scanUpdate()
      env.now = env.now + 3600
      assert.is_false(SW.Evaluate(LINK).stale) -- seen today, 1h since the scan
      env.now = env.now + 2 * 3600
      assert.is_true(SW.Evaluate(LINK).stale) -- seen today, but 3h since the scan
    end)

    it("keeps an old price stale after a recent scan that didn't see the item", function()
      SW.db.staleHours = 24
      env.prices[ITEM], env.ages[ITEM] = 200, 5
      env.scanUpdate()
      assert.is_true(SW.Evaluate(LINK).stale) -- a one-item search doesn't freshen this
      env.ages[ITEM] = 1
      assert.is_false(SW.Evaluate(LINK).stale)
    end)

    it("turns the hours into whole days, at least 1, for the item's age when no scan is recorded", function()
      SW.db.staleHours = 2
      env.prices[ITEM], env.ages[ITEM] = 200, 1
      assert.is_false(SW.Evaluate(LINK).stale) -- under a day still allows yesterday
      env.ages[ITEM] = 2
      assert.is_true(SW.Evaluate(LINK).stale)
      SW.db.staleHours = 48
      env.ages[ITEM] = 2
      assert.is_false(SW.Evaluate(LINK).stale)
      env.ages[ITEM] = 3
      assert.is_true(SW.Evaluate(LINK).stale)
    end)

    it("doesn't make every price stale at the day rollover with a limit under 24 hours", function()
      SW.db.staleHours = 6
      env.prices[ITEM], env.ages[ITEM] = 200, 0
      env.scanUpdate()
      env.now = env.now + 600
      env.ages[ITEM] = 1 -- Auctionator's day has ticked over since the scan
      assert.is_false(SW.Evaluate(LINK).stale)
    end)

    it("still treats prices over 21 days old as stale under the hours rule", function()
      SW.db.staleHours = 2
      env.prices[ITEM], env.ages[ITEM] = 200, nil
      env.scanUpdate()
      assert.is_true(SW.Evaluate(LINK).stale)
    end)

    it("keeps the last update per faction, as Auctionator keeps prices", function()
      SW.db.staleHours = 2
      env.prices[ITEM], env.ages[ITEM] = 200, 0
      env.scanUpdate() -- on Alliance
      env.now = env.now + 3 * 3600
      assert.is_true(SW.Evaluate(LINK).stale) -- Alliance update 3h ago
      env.faction = "Horde"
      assert.is_nil(SW.LastScan())
      assert.is_false(SW.Evaluate(LINK).stale) -- no Horde update, so only the item's age counts
    end)

    it("moves saved settings from before 2.0.0 to the hours-only rule", function()
      SW = wow.load(FILES, { savedDB = { staleDays = 3, staleHours = 0 } })
      assert.equals(24, SW.db.staleHours) -- hours was off: the default
      assert.is_nil(SW.db.staleDays)
      SW = wow.load(FILES, { savedDB = { staleDays = 1, staleHours = 36 } })
      assert.equals(36, SW.db.staleHours) -- hours was on: kept
      assert.is_nil(SW.db.staleDays)
    end)
  end)

  describe("with Journalator sale history", function()
    before_each(function() setup({ journalator = true }) end)

    it("keeps ah when the item usually sells", function()
      env.prices[ITEM], env.ages[ITEM] = 200, 0
      env.history.Thing = { sold = 2, failed = 2 } -- 50%, not under the cut-off
      local r = SW.Evaluate(LINK)
      assert.equals("ah", r.verdict)
      assert.equals(0.5, r.saleChance)
    end)

    it("says vendor when the expected return falls under vendor", function()
      env.prices[ITEM], env.ages[ITEM] = 200, 0
      env.history.Thing = { sold = 1, failed = 3 } -- 25% of 190 is 47.5
      local r = SW.Evaluate(LINK)
      assert.equals("vendor", r.verdict)
      assert.equals(47.5, r.expectedNet)
      assert.near(-0.525, r.pct, 1e-9)
    end)

    it("says hold when the expected return still beats vendor", function()
      env.prices[ITEM], env.ages[ITEM] = 1000, 0
      env.history.Thing = { sold = 1, failed = 3 } -- 25% of 950 is 237.5
      assert.equals("hold", SW.Evaluate(LINK).verdict)
    end)

    it("ignores history with too few listings", function()
      env.prices[ITEM], env.ages[ITEM] = 200, 0
      env.history.Thing = { sold = 0, failed = 2 }
      local r = SW.Evaluate(LINK)
      assert.equals("ah", r.verdict)
      assert.is_nil(r.saleChance)
    end)
  end)

  describe("smelting", function()
    local ORE, BAR = 2770, 2840 -- Copper Ore, Copper Bar
    local ORE_LINK = wow.link(ORE, "Copper Ore")

    local function prices()
      env.items[ORE] = { name = "Copper Ore", quality = 1, sellPrice = 5, bindType = 0 }
      env.prices[ORE], env.ages[ORE] = 10, 0
      env.prices[BAR], env.ages[BAR] = 30, 0
    end

    it("says smelt when the bar beats the ore", function()
      prices()
      local r = SW.Evaluate(ORE_LINK)
      assert.equals("smelt", r.verdict)
      assert.equals("Copper Bar", r.smeltBar.name)
      assert.equals(28.5, r.smeltBar.net)
    end)

    it("ignores a stale bar price", function()
      prices()
      env.ages[BAR] = 3
      assert.equals("ah", SW.Evaluate(ORE_LINK).verdict)
    end)

    it("doesn't suggest smelting without the recipe", function()
      setup({ knowsSpells = false })
      prices()
      local r = SW.Evaluate(ORE_LINK)
      assert.equals("ah", r.verdict)
      assert.is_nil(r.smelt)
    end)

    it("judges the bar price by the same hours rule as the ore", function()
      prices()
      env.ages[BAR] = 0
      SW.db.staleHours = 2
      env.scanUpdate()
      assert.equals("smelt", SW.Evaluate(ORE_LINK).verdict) -- seen today, scanned just now
      env.now = env.now + 3 * 3600
      assert.equals("ah", SW.Evaluate(ORE_LINK).verdict)
    end)

    describe("alloys", function()
      local TIN_ORE, TIN_BAR, BRONZE = 2771, 3576, 2841

      -- Bronze: 2 bars net 76, less the Tin's 19, is 57 per Copper Ore. That beats the
      -- Copper Bar's 28.5.
      local function bronze()
        prices()
        env.items[TIN_BAR] = { name = "Tin Bar", quality = 1, sellPrice = 2, bindType = 0 }
        env.items[TIN_ORE] = { name = "Tin Ore", quality = 1, sellPrice = 1, bindType = 0 }
        env.prices[TIN_BAR], env.ages[TIN_BAR] = 20, 0
        env.prices[BRONZE], env.ages[BRONZE] = 40, 0
        env.counts[TIN_BAR] = 3
      end

      it("caps the alloy at the partners when there's more ore than partners", function()
        bronze()
        env.counts[ORE] = 20
        local r = SW.Evaluate(ORE_LINK)
        assert.equals("smelt", r.verdict)
        assert.equals("Bronze Bar (with Tin)", r.smeltBar.name)
        assert.equals(3, r.smeltBar.limit)
        assert.near(57, r.smeltBar.net, 1e-9)
        assert.equals("smelt", r.rest.verdict)
        assert.equals("Copper Bar", r.rest.smeltBar.name)
      end)

      it("doesn't cap it when the partners cover all the ore", function()
        bronze()
        env.counts[ORE] = 2
        local r = SW.Evaluate(ORE_LINK)
        assert.equals("Bronze Bar (with Tin)", r.smeltBar.name)
        assert.is_nil(r.smeltBar.limit)
        assert.is_nil(r.rest)
      end)

      it("caps it at the partners when holding none of the ore", function()
        bronze() -- no Copper Ore in the bags, as when hovering it on the AH
        local r = SW.Evaluate(ORE_LINK)
        assert.equals("Bronze Bar (with Tin)", r.smeltBar.name)
        assert.equals(3, r.smeltBar.limit)
        assert.equals("Copper Bar", r.rest.smeltBar.name)
      end)

      it("leaves the alloy out until the partner's vendor price is loaded", function()
        bronze()
        env.items[TIN_BAR] = nil
        local r = SW.Evaluate(ORE_LINK)
        assert.equals("Copper Bar", r.smeltBar.name)
        assert.is_true(env.requested[TIN_BAR])
      end)
    end)
  end)
end)

describe("vendor learning", function()
  local UNLIMITED, LIMITED, TOKEN = 3001, 3002, 3003

  it("learns unlimited items at a vendor, even before they're cached", function()
    local SW, env = wow.load(FILES)
    env.merchant = {
      { id = UNLIMITED, numAvailable = -1, cached = false },
      { id = LIMITED, numAvailable = 3, cached = true },
      { id = TOKEN, numAvailable = -1, extendedCost = true, cached = true },
    }
    env.fire("MERCHANT_SHOW")
    assert.is_true(SW.db.vendorItems[UNLIMITED])
    assert.is_nil(SW.db.vendorItems[LIMITED])
    assert.is_nil(SW.db.vendorItems[TOKEN])
  end)
end)
