-- Minimal WoW API stubs for unit testing the addon's logic files outside the game.
-- Each call to wow.load() resets every stub and loads the given files fresh, the way
-- the client does: each file gets (addonName, namespace) as its `...`.
local wow = {}

local function idOf(x)
  if type(x) == "number" then return x end
  return tonumber(x and x:match("item:(%d+)"))
end

function wow.link(id, name)
  return "|cffffffff|Hitem:" .. id .. "::::::::::::|h[" .. (name or "Item") .. "]|h|r"
end

-- files: list of addon files, loaded in TOC order. Returns SW and env, where env holds
-- the tables tests fill in:
--   items[id] = { name, quality, sellPrice, bindType }  (missing: info not cached)
--   prices[id], ages[id]  Auctionator price (copper) and age (days, nil when > 21 days)
--   counts[id]            bag counts
--   history[name] = { sold, failed, maxSold }  Journalator (only with opts.journalator)
--   now                   what time() returns
--   scanUpdate()          fires Auctionator's DB update callback
function wow.load(files, opts)
  opts = opts or {}
  local env = { items = {}, prices = {}, ages = {}, counts = {}, history = {}, now = 1700000000 }
  local scanCallback

  _G.AHPremiumDB, _G.AHPremiumCharDB, _G.AHPremium = nil, nil, nil
  _G.time = function() return env.now end
  _G.date = os.date
  _G.GetRealmName = function() return "TestRealm" end
  _G.UnitFactionGroup = function() return "Alliance" end
  _G.IsPlayerSpell = opts.knowsSpells == false and function() return false end or nil

  _G.C_Item = {
    GetItemInfo = function(x)
      local i = env.items[idOf(x)]
      if not i then return nil end
      return i.name, nil, i.quality, nil, nil, nil, nil, nil, nil, nil, i.sellPrice, nil, nil, i.bindType
    end,
    GetItemCount = function(id) return env.counts[id] or 0 end,
  }

  _G.Auctionator = { API = { v1 = {
    GetAuctionPriceByItemLink = function(_, link) return env.prices[idOf(link)] end,
    GetAuctionAgeByItemLink = function(_, link) return env.ages[idOf(link)] end,
    GetAuctionPriceByItemID = function(_, id) return env.prices[id] end,
    GetAuctionAgeByItemID = function(_, id) return env.ages[id] end,
    RegisterForDBUpdate = function(_, fn) scanCallback = fn end,
  } } }
  env.scanUpdate = function() scanCallback() end

  _G.Journalator = opts.journalator and { API = { v1 = {
    GetRealmSuccessCountByItemName = function(_, n) return env.history[n] and env.history[n].sold end,
    GetRealmFailureCountByItemName = function(_, n) return env.history[n] and env.history[n].failed end,
    GetRealmMaxSoldByItemName = function(_, n) return env.history[n] and env.history[n].maxSold or 0 end,
  } } } or nil

  local frames = {}
  _G.CreateFrame = function()
    local f = { events = {} }
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterEvent(e) self.events[e] = nil end
    function f:SetScript(_, fn) self.onEvent = fn end
    frames[#frames + 1] = f
    return f
  end

  local SW = {}
  for _, file in ipairs(files) do
    assert(loadfile(file))("AHPremium", SW)
  end
  for _, f in ipairs(frames) do
    if f.events.ADDON_LOADED and f.onEvent then f.onEvent(f, "ADDON_LOADED", "AHPremium") end
  end
  return SW, env
end

return wow
