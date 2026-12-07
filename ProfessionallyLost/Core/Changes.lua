-- Generated from the changelog; do not edit. A fix to a line here is welcome as a PR or an issue.
-- What's New (UI/News.lua) reads it, newest entry first.

local _, CP = ...
if CP.stopped then return end

CP.CHANGES = {
    { version = "1.11.1", summary = "Hotfix: the guide no longer sends you to a specialization trainer, such as Caryssia Moonhunter, for regular recipes.", sections = {
        { "Fixed", {
            "Guide: Trainer stops no longer send you to a specialization trainer for regular recipes",
        } },
    } },
    { version = "1.11.0", summary = "Specializations: preview what each one unlocks, choose one, and the guide follows the one you learn.", sections = {
        { "New", {
            "Guide: A Specialization row shows where each specialization opens; click it to preview everything each one unlocks and choose one",
            "Guide: Choosing a specialization adds its quest's turn-in crafts and a step to learn it, with a pin to the quest giver",
            "Guide: Once you learn a specialization the guide plans with its recipes, and it shows under the profession name",
        } },
        { "Changed", {
            "Gathering: In Farm, picking a crafting profession under Show lists the materials it uses that you can farm here",
            "Gathering: Mining from 275 now often goes to Mount Hyjal, where far more Rich Thorium has been found",
        } },
        { "Fixed", {
            "Guide: Leatherworking no longer plans patterns that need a specialization you don't have",
            "Guide: Cards name items right away instead of showing item numbers",
            "Guide: The step card's \"materials for\" count stops at the crafts the step still needs",
            "Guide: Recipes for items not yet discovered on Forever wait until someone finds them",
            "Gathering: A potion or other rare find fished from open water no longer counts as a fish",
        } },
    } },
    { version = "1.10.2", summary = "Hotfix: when your level is too low for the next rank, the guide stops the step at your skill cap.", sections = {
        { "Fixed", {
            "Guide: When your level is too low for the next rank, the current step stops at your skill cap and asks only for the materials you can use now",
            "Guide: A rank your level can't train yet shows the level it needs, and the steps after it are dimmed",
        } },
    } },
}
