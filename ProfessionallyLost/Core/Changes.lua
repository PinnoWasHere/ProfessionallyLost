-- Generated from the changelog; do not edit. A fix to a line here is welcome as a PR or an issue.
-- What's New (UI/News.lua) reads it, newest entry first.

local _, CP = ...
if CP.stopped then return end

CP.CHANGES = {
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
    { version = "1.7.0", summary = "Farm and gathering overhaul: Profit and Best farm with waypoints, honest material costs in every guide, a price addon choice, and Glowey's Recipes hand-offs.", sections = {
        { "New", {
            "Settings: Hand the leveling guide, buy lists or other parts to Glowey's Recipes from ProfLost's settings",
            "Prices: Choose which auction addon ProfLost takes prices from: TSM, Auctioneer, Auctionator, Daylight UI, Glowey's Recipes or ProfLost's own scan",
            "Gathering: Farm says Prices Stale, and how many days old, when the auction prices it uses are over a day old",
            "Guide: Click a gathered material on the step card to set a waypoint to the nearest place to get it",
            "Gathering: Profit and Best farm rows have a waypoint pin to the nearest spot for that material",
            "Tooltips: An ore's tooltip shows how many bars your guides still need of what it smelts into",
        } },
        { "Changed", {
            "Prices: Prices come from Daylight UI's Auction House or Auctionator when you use them; ProfLost's own scan fills the gaps",
            "Shop: The price line names the addon your prices come from, and the Scan prices button stops pulsing while another addon has prices",
            "Gathering: Uses about 1 MB less memory at login",
            "Guide: The tour shows Available Skill Ups, which never uses your guide's materials",
            "Prices: ProfLost's own scan is used before Glowey's Recipes' prices",
            "Guide: Tour cards light up the one thing on each card not to miss",
            "Gathering: Farm prices say whether they are auction house or vendor prices",
            "Gathering: Farm shows your profit and points to a better zone for your skill",
            "Gathering: Farm prices show the higher of the auction and vendor price",
            "Settings: Prices is one Price Addon dropdown, with Automatic and Professionally Lost's Own scan always on the list",
            "Farm: With Other zones on, the map shows the rest of your continent's routes and grind spots too",
            "Farm: Goods with no price yet keep the Profit heading, and Best farm still names zones whose goods have prices",
            "Settings: The Glowey's Recipes group has the same six switches as Glowey's Recipes' own page, and a change on either page shows on both",
            "Gathering: Farm's Best farm names the best other zones to farm by price, with no minimum",
            "Guide: Some steps in every profession change, since leather, cloth, herbs and ore are now counted by how often they really drop",
            "Farm: Enemy faction camps count as farm spots for the faction they're hostile to, such as the Kul Tiras camp in Durotar for the Horde",
            "Enchanting: Plans no longer count on disenchanting more greens than Enchanting needs, so a guide stops favouring those crafts once the dust is covered",
        } },
        { "Fixed", {
            "Guide: The guide window stays open through /reload and loading screens",
            "Guide: The guide and Gathering windows come to the front when clicked and let other windows come above them",
            "Guide: Quest steps such as First Aid's artisan quest have a map pin to the quest giver",
            "Guide: Available Skill Ups rows show the recipe name again",
            "Guide: An Available Skill Ups row's tooltip says what to buy first, and Craft waits until you have it",
            "Gathering: Skinning grind spots list scales and hides as well as leather",
            "Gathering: Grind spot pins never show in the middle of the screen when the minimap is hidden or replaced",
            "Gathering: Every grind spot shows its drop chances the same way",
            "Gathering: Farm's Profit heading lines up with the other headings and folds, and Best farm fits on one row",
            "Gathering: Farm's Best farm line highlights as one row",
            "Prices: TSM's prices count as soon as they load at login",
            "Prices: Auctioneer's prices count once it is ready and when a scan's prices are saved",
            "Gathering: Best farm stays on one line at any font size",
            "Farm: The Profit section shows in every zone, with a plain line when nothing there sells for your skills",
            "Gathering: While you plan another zone, your own zone's routes and grind spots stay at full strength and on the minimap",
            "Settings: Glowey's Recipes settings opens its own page, not Daylight UI's home",
            "Gathering: A grind spot's drop chances no longer show a broken \"|...\" or split an icon from its chance",
            "Gathering: Best farm and material waypoints no longer send you to Zephras Isle unless you're on it",
            "Guide: Steps no longer count on gathering a material your gathering skill or level can't reach yet, such as Green Whelp Scale before Skinning 170",
            "Guide: Level-as-you-go counts how often a hide, scale or gem drops when you skin or mine, so a recipe that needs one rare material no longer looks as cheap as plain leather",
            "Guide: Recipes that need a Heavy Hide or another hide are planned by how many skins the hide takes, instead of only from hides already in your bags",
            "Guide: An update never swaps out the step you're working on; new picks start from your next step",
            "Gathering: Farm prices shorten in narrow windows so the zone and material stay readable",
            "Guide: A bar counts as yours to smelt only once your Mining can mine its ore and learn the smelt",
            "Guide: Tailoring with Enchanting no longer asks for 20 Bolts of Woolen Cloth that no later step uses",
            "Guide: A route with a bolt, powder or other made-material step is no longer judged dearer than it is, so the guide stops passing it over for a costlier one",
            "Gathering: Profit, Best farm and map pins no longer send you to city or faction NPCs, quest and event NPCs, bosses or rares",
            "Gathering: Profit lists a Cooking good only where a creature drops it often enough to farm",
            "Gathering: A material pin that finds no spot says which item and level it needs, not a creature's name",
            "Item tooltips: An ore's tooltip counts the ore you already hold, bags and bank, and says how much is left to mine",
            "Item tooltips: Cloth, hides and other materials count everything the guide makes from them, less the bolts or cured hides you already hold",
            "Guide: A prep row such as Mithril Casing no longer asks for a craft or two more than it needs",
            "Gathering: Guides, farm spots, pins and map routes never send you into the other faction's territory, such as the Barrens for the Alliance",
            "Guide: Steps planned before the material cost fix are checked once more, and the step card says \"Guide updated\" when your step changed",
        } },
    } },
}
