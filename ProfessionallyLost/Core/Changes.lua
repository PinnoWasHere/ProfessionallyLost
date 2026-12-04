-- Generated from the changelog; do not edit. A fix to a line here is welcome as a PR or an issue.
-- What's New (UI/News.lua) reads it, newest entry first.

local _, CP = ...
if CP.stopped then return end

CP.CHANGES = {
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
    { version = "1.9.1", summary = "A hotfix for an error some players saw after updating to 1.9.0.", sections = {
        { "Fixed", {
            "Guide: No error after updating when your last plan used a recipe that left the guide",
        } },
    } },
}
