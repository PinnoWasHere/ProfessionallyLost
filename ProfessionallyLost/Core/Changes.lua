-- Generated from the changelog; do not edit. A fix to a line here is welcome as a PR or an issue.
-- What's New (UI/News.lua) reads it, newest entry first.

local _, CP = ...
if CP.stopped then return end

CP.CHANGES = {
    { version = "1.10.2", summary = "Hotfix: when your level is too low for the next rank, the guide stops the step at your skill cap.", sections = {
        { "Fixed", {
            "Guide: When your level is too low for the next rank, the current step stops at your skill cap and asks only for the materials you can use now",
            "Guide: A rank your level can't train yet shows the level it needs, and the steps after it are dimmed",
        } },
    } },
    { version = "1.10.1", summary = "Hotfix: the guide no longer reopens after a reload when the profession window closed it.", sections = {
        { "Fixed", {
            "Guide: Closing the profession window keeps the guide closed after a reload",
        } },
    } },
    { version = "1.10.0", summary = "The Buy for guide button moves inside the default vendor window, with a setting to turn it off.", sections = {
        { "New", {
            "Settings: Turn off the Buy for guide button",
        } },
        { "Fixed", {
            "Guide: A sold-out pattern's card no longer suggests a recipe whose materials you can't get",
            "Vendors: Buy for guide no longer covers the Merchant and Buyback tabs",
        } },
    } },
}
