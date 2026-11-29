-- Generated from the changelog; do not edit. A fix to a line here is welcome as a PR or an issue.
-- What's New (UI/News.lua) reads it, newest entry first.

local _, CP = ...
if CP.stopped then return end

CP.CHANGES = {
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
    { version = "1.7.1", summary = "Shining patterns, fishing chances from Forever's own catches, and fishing pools only where your bites land.", sections = {
        { "Changed", {
            "Gathering: New patterns and patterns you can learn shine until you open them; the auction house Scan button circles",
        } },
        { "Fixed", {
            "Gathering: Fishing chances follow Forever's own drops",
            "Gathering: Fishing pools come from water you can land in",
        } },
    } },
}
