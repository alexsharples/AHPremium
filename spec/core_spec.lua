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

  it("skips Warbound items, but not Warbound until equipped", function()
    env.prices[ITEM], env.ages[ITEM] = 200, 0
    env.items[ITEM].bindType = 7
    assert.is_nil(SW.Evaluate(LINK))
    env.items[ITEM].bindType = 8
    assert.is_nil(SW.Evaluate(LINK))
    env.items[ITEM].bindType = 9 -- can be listed until it's equipped
    assert.equals("ah", SW.Evaluate(LINK).verdict)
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
    it("uses the day rule by default", function()
      env.prices[ITEM], env.ages[ITEM] = 200, 2
      assert.is_true(SW.Evaluate(LINK).stale)
      env.ages[ITEM] = nil -- over 21 days
      assert.is_true(SW.Evaluate(LINK).stale)
      env.ages[ITEM] = 1
      assert.is_false(SW.Evaluate(LINK).stale)
    end)

    it("uses the hours rule instead once a scan is recorded", function()
      SW.db.staleHours = 2
      env.prices[ITEM], env.ages[ITEM] = 200, 5
      env.scanUpdate()
      env.now = env.now + 3600
      assert.is_false(SW.Evaluate(LINK).stale) -- 1h since the scan, despite age 5 days
      env.now = env.now + 2 * 3600
      assert.is_true(SW.Evaluate(LINK).stale)
    end)

    it("falls back to the day rule when no scan is recorded", function()
      SW.db.staleHours = 2
      env.prices[ITEM], env.ages[ITEM] = 200, 0
      assert.is_false(SW.Evaluate(LINK).stale)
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
  end)
end)
