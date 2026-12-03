-- WoW runs Lua 5.1. Globals are listed by hand: only what the addon actually uses.
std = "lua51"
max_line_length = false

globals = {
  "AHPremiumDB",
  "AHPremiumCharDB",
  "AHPremium",
  -- /ahp slash command
  "SLASH_AHPREMIUM1", "SlashCmdList",
}

read_globals = {
  -- Lua extensions the client adds
  "time", "date", "tinsert", "hooksecurefunc",
  -- Dependencies
  "Auctionator", "Journalator",
  -- WoW API
  "C_Item", "C_MerchantFrame", "CreateFrame", "GetRealmName", "UnitFactionGroup",
  "GetMerchantNumItems", "GetMerchantItemInfo", "GetMerchantItemLink", "GetMerchantItemID", "IsPlayerSpell",
  "C_Container", "C_CurrencyInfo", "GetLootSlotInfo", "Enum", "TooltipDataProcessor",
  -- UI frames, mixins and the Settings panel
  "UIParent", "UISpecialFrames", "GameTooltip", "ContainerFrameCombinedBags", "ContainerFrame_Update",
  "Settings", "MinimalSliderWithSteppersMixin", "CreateSettingsButtonInitializer",
  -- Global strings
  "ITEM_SOULBOUND", "ITEM_BNETACCOUNTBOUND", "ITEM_ACCOUNTBOUND",
  "ITEM_BIND_ON_PICKUP", "ITEM_BIND_TO_ACCOUNT", "ITEM_BIND_TO_BNETACCOUNT",
}

files["spec/"] = {
  std = "+busted",
}
