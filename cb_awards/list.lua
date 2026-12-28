-- The awards: id, counter key, target, title, description.
-- The picture of each is textures/cb_awards_<id>.png.
local AW = cb_awards
local S = AW.S

local LIST = {
	-- dimensions and places
	{ "nether", "nether", 1, S("Hot Welcome"), S("Enter the Nether.") },
	{ "end", "end", 1, S("Edge of the World"), S("Enter the End.") },
	{ "place", "places", 1, S("Somebody Lived Here"), S("Find a Cubeborn structure: a village, a temple, a shipwreck...") },
	{ "places5", "places", 5, S("Tourist"), S("Visit 5 different kinds of structures.") },
	{ "places10", "places", 10, S("Archaeologist's Map"), S("Visit 10 different kinds of structures.") },
	-- fights
	{ "creeper", "creeper", 10, S("Quiet, Please"), S("Kill 10 creepers.") },
	{ "enderman", "enderman", 5, S("Don't Look at Me"), S("Kill 5 endermen.") },
	{ "blaze", "blaze", 10, S("Playing with Fire"), S("Kill 10 blazes.") },
	{ "fireball", "fireball", 1, S("Return to Sender"), S("Kill a ghast with its own fireball.") },
	{ "shulker", "shulker", 5, S("Hard Shell"), S("Kill 5 shulkers.") },
	{ "breeze", "breeze", 5, S("Against the Wind"), S("Kill 5 breezes.") },
	{ "evoker", "evoker", 1, S("Magic Trick Revealed"), S("Kill an evoker.") },
	{ "ravager", "ravager", 1, S("Bull by the Horns"), S("Kill a ravager.") },
	{ "elder_guardian", "elder_guardian", 1, S("Lord of the Deep"), S("Kill an elder guardian.") },
	{ "warden", "warden", 1, S("It Heard You"), S("Kill the warden.") },
	{ "wither", "wither", 1, S("Three Heads Are Not Better"), S("Take part in the victory over the wither.") },
	{ "dragon", "dragon", 1, S("End of the End"), S("Take part in the victory over the ender dragon.") },
	{ "mace", "mace", 1, S("Meteorite"), S("Hit someone with a mace after falling 10 blocks.") },
	{ "hunter10", "hunter", 10, S("Monster Hunter"), S("Kill 10 different kinds of Cubeborn monsters.") },
	{ "hunter20", "hunter", 20, S("Monster Encyclopedia"), S("Kill 20 different kinds of Cubeborn monsters.") },
	{ "totem", "totem", 1, S("Not Today"), S("Be saved from death by a totem of undying.") },
	-- villages
	{ "trade", "trade", 1, S("A Fair Deal"), S("Trade with a villager.") },
	{ "trade100", "trade", 100, S("Merchant"), S("Make 100 trades with villagers.") },
	{ "raid", "raid", 1, S("Village Defender"), S("Win a raid.") },
	{ "raid5", "raid", 5, S("Bring Them All"), S("Win 5 raids.") },
	{ "iron_golem", "iron_golem", 1, S("Hired Bodyguard"), S("Build an iron golem.") },
	-- animals and helpers
	{ "wolf", "wolf", 1, S("Best Friend"), S("Tame a wolf.") },
	{ "parrot", "parrot", 1, S("Real Pirate"), S("Let your parrot sit on your shoulder.") },
	{ "axolotl", "axolotl", 1, S("Cuteness in a Bucket"), S("Catch an axolotl in a bucket.") },
	{ "horn", "horn", 1, S("Everybody Heard That"), S("Blow a goat horn.") },
	{ "snow_golem", "snow_golem", 1, S("Do You Want to Build..."), S("Build a snow golem.") },
	{ "copper_golem", "copper_golem", 1, S("Storekeeper"), S("Build a copper golem.") },
	{ "happy_ghast", "happy_ghast", 1, S("Sky Taxi"), S("Ride a happy ghast.") },
	-- items
	{ "elytra", "elytra", 1, S("Look, No Engine"), S("Glide with elytra.") },
	{ "rocket", "rocket", 1, S("Now with an Engine"), S("Speed up with a firework rocket while gliding.") },
	{ "debris", "debris", 1, S("Buried in the Depths"), S("Dig ancient debris.") },
	{ "netherite", "netherite", 1, S("Better Than Diamond"), S("Upgrade a diamond item with netherite.") },
	{ "netherite5", "netherite", 5, S("Dressed in Netherite"), S("Upgrade 5 different items with netherite.") },
	{ "trim", "trim", 1, S("Tailor-Made"), S("Trim a piece of armor on a smithing table.") },
	{ "vault", "vault", 1, S("The Key Fits"), S("Open a vault in trial chambers.") },
	{ "vault10", "vault", 10, S("Safecracker"), S("Open 10 vaults.") },
	{ "brush", "brush", 1, S("Careful, It's Ancient"), S("Brush a suspicious block clean.") },
	{ "brush25", "brush", 25, S("Museum Worker"), S("Brush 25 suspicious blocks clean.") },
	{ "disc", "discs", 1, S("Music to My Ears"), S("Play a disc in a jukebox.") },
	{ "discs5", "discs", 5, S("DJ"), S("Play 5 different discs.") },
	-- magic
	{ "enchant", "enchant", 1, S("A Bit of Magic"), S("Enchant an item at an enchanting table.") },
	{ "enchant25", "enchant", 25, S("Archmage"), S("Enchant 25 items at an enchanting table.") },
	{ "brew", "brew", 1, S("Local Alchemist"), S("Brew a potion.") },
	{ "potions6", "potions", 6, S("Taster"), S("Drink 6 different potions.") },
	{ "beacon", "beacon", 1, S("Light to the Sky"), S("Be near when a beacon is turned on.") },
	{ "conduit", "conduit", 1, S("Heart of the Ocean"), S("Come within reach of a working conduit.") },
	{ "anchor", "anchor", 1, S("Home, Hot Home"), S("Set your respawn point at a respawn anchor.") },
	-- experience
	{ "level10", "level", 10, S("Apprentice"), S("Reach experience level 10.") },
	{ "level30", "level", 30, S("Experienced"), S("Reach experience level 30.") },
	{ "level50", "level", 50, S("Legend"), S("Reach experience level 50.") },
}
AW.LIST = LIST

for _, a in ipairs(LIST) do
	if AW.hooked[a[2]] then
		awards.register_award("cubeborn_" .. a[1], {
			title = a[4],
			description = a[5],
			icon = "cb_awards_" .. a[1] .. ".png",
			trigger = { type = "cubeborn", key = a[2], target = a[3], },
		})
	end
end
