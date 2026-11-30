-- Generated from the changelog; do not edit. A fix to a line here is welcome as a PR or an issue.
-- What's New (UI/News.lua) reads it, newest entry first.

local _, CP = ...
if CP.stopped then return end

CP.CHANGES = {
    { version = "1.9.0", summary = "Fishing and world tooltips, have / need counts everywhere, and a guide that never plans a recipe you can't make.", sections = {
        { "New", {
            "Fishing: A pool you can't fish yet says the skill it opens at",
            "Tooltips: Fishing pools, ore veins and herbs show what your guide needs and their auction price",
            "Guide: A shining marker shows where trainer recipes end and patterns take over",
        } },
        { "Changed", {
            "Gathering: Farm lists only what Mining, Herbalism, Fishing and Skinning gather, plus cooking meat and cloth",
            "Guide: Herbs, ore, gems, fish and leather are costed by gathering them, never by mob drops",
            "Fishing: The plan line shows how many catches the step takes",
            "Fishing: A pool shows how many casts the fish you still need take",
            "Guide: Material counts shade from red to green as you collect them",
            "Gathering: A profession at 300 no longer shows its Skill-ups",
            "Tooltips: ProfLost's name on tooltips shows in its gradient",
            "Vendors: Buy for guide buys for the step or extra you have selected",
            "Guide: Step cards show what one craft needs beside each material",
            "Guide: An extra's card reads like a step card",
            "Tooltips: Material tooltips show have / need and the best zone to farm for profit",
            "Tooltips: A material of your current step shows how much the step needs, in place of Guide Required",
            "Prices: Auction prices match Daylight UI's tooltip and show before the auction house's cut",
            "Guide: A step card's sale line is shorter",
            "Guide: Step cards drop the line saying which of your gathering professions a material comes from",
        } },
        { "Fixed", {
            "Guide: Journeyman First Aid asks level 10",
            "Guide: Elemental Water, Globe of Water and Essence of Water are costed by the elementals that drop them, not by rare finds in fishing patches",
            "Guide: Having Fishing no longer changes the Alchemy guide or other non-Cooking guides by counting fish as nearly free",
            "Gathering: Skinning's skill-ups show the skill a beast needs",
            "Guide: One craft reads 1 craft",
            "Gathering: A zone no longer lists beasts and fishing pools from the zone next door",
            "Guide: An extra under your step can replace the step's crafts entirely when you hold enough, so you skip a hard material",
            "Guide: Clicking a vendor window that overlaps the guide no longer closes the guide",
            "Gathering: Farm prices count the vendor price of items the game had not loaded yet",
            "Tooltips: A material's guide count matches the step card",
            "Guide: The guide no longer plans recipes that need a camp item such as the Iron Oven",
            "Guide: Without Fishing, Cooking's last points say to buy or catch the fish, with a slower green recipe as the other choice",
            "Guide: A step card's sale price compares auction and vendor after the auction house's cut",
            "Guide: A saved plan drops steps whose materials you can no longer get under Gather it yourself",
            "Guide: A sold-out pattern's card offers the auction house, says when the vendor restocks and never sends you in a circle",
        } },
    } },
    { version = "1.8.1", summary = "The guide opens with your profession window again, with a setting to turn it off.", sections = {
        { "Fixed", {
            "Guide: The guide opens with your profession window again, and closes with it unless you opened it yourself (Options: Open with profession window)",
        } },
    } },
    { version = "1.8.0", summary = "Extras under your current step: cheaper crafts from what you already hold, or a recipe your trainer teaches.", sections = {
        { "New", {
            "Guide: Extra crafts from what you hold appear under your current step, and circle when they first show",
            "Tooltips: Materials an extra under your step uses read Guide Required, in tooltips and bag marks",
        } },
        { "Changed", {
            "Guide: Available Skill Ups is gone; its recipes show as extras under your step",
            "Gathering: Right-click the zone name to go back to your zone",
            "Tour: Covers going back to your zone and the extras under your step",
            "Guide: Extras can be recipes your trainer teaches, with the fee and a waypoint",
        } },
        { "Fixed", {
            "Guide: Points from another recipe now lower your current step's crafts left",
            "Guide: Extras use your spare hides; the hides your cured hides take no longer count twice",
        } },
    } },
}
