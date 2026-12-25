std = "lua51"
max_line_length = 110
exclude_files = { "dist" }
files["FarmPilotProbe"] = {
    globals = { "FarmPilotProbeDB", "FarmPilotProbeCharDB", "SlashCmdList", "SLASH_FARMPILOTPROBE1" },
    read_globals = {
        "issecretvalue", "issecrettable", "CreateFrame", "UIParent", "Minimap", "GameTooltip",
        "WorldMapFrame", "MailFrame", "AuctionHouseFrame", "ItemLocation", "InCombatLockdown",
        "GetBuildInfo", "GetLocale", "GetMoney", "GetTime", "time", "date", "strsplit", "ReloadUI",
        "C_Timer", "C_Item", "WOW_PROJECT_ID", "TRANSFER_ABORT_TOO_MANY_INSTANCES",
    },
}
files["tests"] = { std = "+lua51", ignore = { "212", "431", "432" } }
