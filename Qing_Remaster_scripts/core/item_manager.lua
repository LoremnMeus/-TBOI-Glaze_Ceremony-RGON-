local g = require("Qing_Remaster_scripts.core.globals")
local save = require("Qing_Remaster_scripts.core.savedata")
local enums = require("Qing_Remaster_scripts.core.enums")

local modReference
local Item_manager = {
	items = {},
}

function Item_manager.Init(mod)
	modReference = mod
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Darkness"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Touchstone"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_My_Hat"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Assassin_s_Eye"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Tech_9"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Giant_Punch"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Memory"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Gold_Rush"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Air_Flight"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Super_Bombs"))			--10
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Crown_of_the_Glaze"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Black_Map"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_The_Watcher"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Blaststone"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Brimstream"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Glaze_Mushroom"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Pageant_Cross_dresser"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Little_Duck"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Glaze_Item"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_TianYi"))				--20
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Mental_Hypnosis"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Colorblindness"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_My_Best_Friend"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Field"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Suture_Needle"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_More_Options"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Fate_s_Draw"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Ingestion_to_Night"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_My_Emblem"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_D773"))					--40
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Devil_s_Heart"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_DVF"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Air_Terror"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Book_of_Future"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Hyper_Velocity"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Wavering_Eyes"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Star_Pendulum"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Book_of_Thoth"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Aphasia"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Book_of_The_Law"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Book_of_Voice"))			--50
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Book_of_Vision"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Nazca"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Cloundy"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Iliaster"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Moment"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Lofty"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Theseus_s_Sign"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Heart_Change"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Cable_Jar"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Tiramisu"))				--60
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Live_Broadcast"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Drama_of_sorrow_and_joy"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Tzolkin"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Pareidolia"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Gospel"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Spectralsword"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Squiresaga"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Alchemy_Pot"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Tears_of_Pearl"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_D_NAN"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Risemara"))				--70
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Chiastolite"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Calamity"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Shadow_Bottle"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_The_True_Name"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Blue_Print"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Delicate_Flower"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Hypermnesia"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Tech_14"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Seeker_s_Eye"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Day_Dreamer"))			--80
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Disequilibrium"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Cheater_s_Blessing"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Philosopher_s_stone"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Ending_Count"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Destruction"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Fraternity"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Brilliant"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Dimension_Contact"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Book_of_Rune"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Final_Prism"))			--90
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_World_Arc"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Book_of_How_to_Fly"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Evil_Intervention"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Illumination"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Contemplation"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Book_of_6_sin"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Pathetique"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Dark_Mysticism"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Chasm"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Annihilation"))			--100
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_The_Suture_Needle"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Paranoia"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Mental_Disorder"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Cursed_Mask"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Nihilistic_Artificial_Eye"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Ritual_Sting"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Subera_Light"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Blood_Wing"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_D_Plus"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Glaze_Mirror"))			--110
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Shangrila"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Destiny_Anchor"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Phantom_Crown"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Acrotomophilia"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Loneliness"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Core_Brooch"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Inspiration"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Hunger_Burger"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Multiknife"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Dragon_Tooth"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Muscae_Volitantes"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Charon_s_Sign"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Dyson_Star"))
	local reserved_judgment = require("Qing_Remaster_scripts.items.Item_Reserved_Judgment")
	table.insert(Item_manager.items,#Item_manager.items + 1,reserved_judgment)
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Death_Sentence"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Remaster"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Bloody_Map"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Golden_Slot"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Procrastination"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Sacred_Mind_Shield"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Qing_Faceted_Market_Diamond"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Cup_Cat"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Abiogenesis"))
	local regenesis = require("Qing_Remaster_scripts.items.Item_Regenesis")
	table.insert(Item_manager.items,#Item_manager.items + 1,regenesis)
	do
		local save = require("Qing_Remaster_scripts.core.savedata")
		if save.bind_regenesis_module then
			save.bind_regenesis_module(regenesis)
		end
	end
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Ember"))
	local perhaps_chosen = require("Qing_Remaster_scripts.items.Item_Perhaps_Chosen")
	table.insert(Item_manager.items,#Item_manager.items + 1,perhaps_chosen)
	if reserved_judgment.bind_perhaps_chosen then
		reserved_judgment.bind_perhaps_chosen(perhaps_chosen)
	end
	if perhaps_chosen.bind_reserved_judgment then
		perhaps_chosen.bind_reserved_judgment(reserved_judgment)
	end
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Zero_Presence"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Tiny_Update"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Matryoshka_Marbles"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Bravery"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Isolation"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Exoneration_Certificate"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.celestial.runtime"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Ketu"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Rahu"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Thorn_Flower_Crown"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Alien_Savior"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Cake_Berry"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Rooted_Demon"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Incandescence_Flame"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Entombed_Demon"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Wishing"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Bewitching_Moon"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Golden_Compass"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_The_Witness"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Deadwood_of_Stillrite"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Snapped_Twig"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Minimal_Mushroom"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Escaped_Process"))

	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Baby_Tecro"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Baby_Anna"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Baby_Zeis"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Baby_Marri"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Baby_Autio"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Item_Baby_Lu"))
	table.insert(Item_manager.items,#Item_manager.items + 1,require("Qing_Remaster_scripts.items.Zeiz.Item_Dull_items"))
	--Item_manager.MakeItems()
end

function Item_manager.MakeItems()	--没有传入参数。
	for i = 1,#Item_manager.items do
		if Item_manager.items[i].ToCall then
			for j = 1,#(Item_manager.items[i].ToCall) do
				if Item_manager.items[i].ToCall[j] ~= nil and Item_manager.items[i].ToCall[j].Function ~= nil and Item_manager.items[i].ToCall[j].CallBack ~= nil then
					if Item_manager.items[i].ToCall[j].params == nil then
						modReference:AddCallback(Item_manager.items[i].ToCall[j].CallBack,Item_manager.items[i].ToCall[j].Function)
					else
						modReference:AddCallback(Item_manager.items[i].ToCall[j].CallBack,Item_manager.items[i].ToCall[j].Function,Item_manager.items[i].ToCall[j].params)
					end
				end
			end
		end
	end
end

return Item_manager
