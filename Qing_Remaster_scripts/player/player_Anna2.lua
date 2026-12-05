local g = require("Qing_Remaster_scripts.core.globals")
local save = require("Qing_Remaster_scripts.core.savedata")
local enums = require("Qing_Remaster_scripts.core.enums")
local auxi = require("Qing_Remaster_scripts.auxiliary.functions")
local sound_tracker = require("Qing_Remaster_scripts.auxiliary.sound_tracker")
local Charging_Bar_holder = require("Qing_Remaster_scripts.others.Charging_Bar_holder")
local unique_holder = require("Qing_Remaster_scripts.others.Unique_holder")
local delay_buffer = require("Qing_Remaster_scripts.auxiliary.delay_buffer")
local Attribute_holder = require("Qing_Remaster_scripts.others.Attribute_holder")
local ModConfig = require("Qing_Remaster_scripts.others.Mod_Config_Menu_holder")
local consistance_holder = require("Qing_Remaster_scripts.others.Consistance_holder")
local Wavering_Eyes = require("Qing_Remaster_scripts.items.Item_Wavering_Eyes")
local Imitate_item_holder = require("Qing_Remaster_scripts.callbacks.imitate_item_holder")
local item_displaying_holder = require("Qing_Remaster_scripts.callbacks.item_displaying_holder")
local player_offset_holder = require("Qing_Remaster_scripts.callbacks.player_offset_holder")
local Damage_holder = require("Qing_Remaster_scripts.mimics.Damage_holder")
local grid_entity = require("Qing_Remaster_scripts.grids.grid_entity")
local Epic_holder = require("Qing_Remaster_scripts.mimics.Epic_holder")
local Tech_5_holder = require("Qing_Remaster_scripts.mimics.Tech_5_holder")
local Shader_holder = require("Qing_Remaster_scripts.others.Shader_holder")
local Seeker_s_Eye = require("Qing_Remaster_scripts.items.Item_Seeker_s_Eye")
local Item_Assassin_s_Eye = require("Qing_Remaster_scripts.items.Item_Assassin_s_Eye")
local Flat_Stone_holder = require("Qing_Remaster_scripts.mimics.Flat_Stone_holder")
local Isaacs_Tear_holder = require("Qing_Remaster_scripts.mimics.Isaacs_Tear_holder")
local Jacob_ladder_holder = require("Qing_Remaster_scripts.mimics.Jacob_ladder_holder")
local attack_holder = require("Qing_Remaster_scripts.callbacks.attack_trigger_holder")
local Familiar_Control_Selector = require("Qing_Remaster_scripts.mimics.Familiar_Control_Selector")
local CharacterAttackCompat = require("Qing_Remaster_scripts.player.character_attack_compat")
local CharRound = require("Qing_Remaster_scripts.player.character_attack_round")
local dev_env = require("Qing_Remaster_scripts.core.dev_environment")

local item = {
	pre_ToCall = {},
	ToCall = {},
	myToCall = {},
	post_ToCall = {},
	entity = enums.Players.annA,
	own_key = "Player_annA_",
	Special_Des = {
		["zh"] = {
			["Item"] = {
				[CollectibleType.COLLECTIBLE_EPIC_FETUS] = {Name = "天风",Description = "我从天空落下",},
				[CollectibleType.COLLECTIBLE_DR_FETUS] = {Name = "天雷",Description = "轰炸机来袭",},
				[CollectibleType.COLLECTIBLE_BRIMSTONE] = {Name = "天火",Description = "坠落的火种",},
				[CollectibleType.COLLECTIBLE_MOMS_KNIFE] = {Name = "天伤",Description = "扎扎扎！",},
				[CollectibleType.COLLECTIBLE_SPIRIT_SWORD] = {Name = "天剑",Description = "第九分形",},
				[CollectibleType.COLLECTIBLE_DEATHS_TOUCH] = {Name = "天镰",Description = "斩尽汝敌",},
				[CollectibleType.COLLECTIBLE_TECHNOLOGY] = {Name = nil,Description = "激光已配置",},
				[CollectibleType.COLLECTIBLE_TECH_X] = {Name = nil,Description = "激光环已配置",},
				[CollectibleType.COLLECTIBLE_C_SECTION] = {Name = "天蝶",Description = "飞蛾幼体已配置",},
				[CollectibleType.COLLECTIBLE_HAEMOLACRIA] = {Name = nil,Description = "鲜血已配置",},
				[CollectibleType.COLLECTIBLE_LUDOVICO_TECHNIQUE] = {Name = "远程灾难传送器",Description = "灾祸追随着我",},
				[enums.Items.Book_of_6_sin] = {Name = "论贪婪",Description = "所欲无所不在",},
				[enums.Items.Calamity] = {Name = "灾天 · 天灾",Description = "灾难降诞",},
				[enums.Items.Shangrila] = {Name = "灾诞之日",Description = "神兵天降",},
				[enums.Items.Core_Brooch] = {Name = "我的胸针",Description = "神择灾诞",},
				
				[CollectibleType.COLLECTIBLE_BLOOD_OATH] = {Name = "天之誓言",Description = "为我落下",},
				[CollectibleType.COLLECTIBLE_SOY_MILK] = {Name = "灾害增生",Description = "祸不单行",},
				[CollectibleType.COLLECTIBLE_ALMOND_MILK] = {Name = "灾害腐生",Description = "福无双至",},
			},
		},
		["en"] = {
			["Item"] = {
			},
		},
	},
	attack_info = {
		[0] = {
			{frame = 0,offset = Vector(0,0),scale = Vector(1,1),A = 1,},
			{frame = 2,offset = Vector(0,5),scale = Vector(1.2,0.8),A = 1,},
			{frame = 10,offset = Vector(0,-35),scale = Vector(0.9,1.1),A = 1,},
			{frame = 15,offset = Vector(0,-42),scale = Vector(1,1),A = 1,},
			{frame = 20,offset = Vector(0,-45),scale = Vector(1.1,1.1),A = 1,},
			{frame = 25,offset = Vector(0,-47),scale = Vector(1.2,1.2),A = 1,},
			{frame = 30,offset = Vector(0,-50),scale = Vector(0,0),A = 0,},
			total = 30,
			port = 10,
			rport = 20,
			scythe = 18,
			init = true,
		},
		[0.1] = {				--反重力专用模板
			{frame = 0,offset = Vector(0,0),scale = Vector(1,1),A = 1,},
			{frame = 2,offset = Vector(0,10),scale = Vector(1.2,0.8),A = 1,},
			{frame = 10,offset = Vector(0,-55),scale = Vector(0.9,1.1),A = 1,},
			{frame = 15,offset = Vector(0,-72),scale = Vector(1,1),A = 1,},
			{frame = 20,offset = Vector(0,-75),scale = Vector(1.1,1.1),A = 1,},
			{frame = 24,offset = Vector(0,-77),scale = Vector(1.2,1.2),A = 1,},
			{frame = 28,offset = Vector(0,-60),scale = Vector(1.2,0),A = 0,},
			total = 28,
			waitable = 24,
			init = true,
		},
		[1] = {
			{frame = 0,offset = Vector(0,-60),scale = Vector(0,0),A = 0,RO = -1,GO = -1,BO = -1,},
			{frame = 2,offset = Vector(0,-30),scale = Vector(0.2,-2.4),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 4,offset = Vector(0,-10),scale = Vector(0.8,-1.2),A = 1,RO = -1,GO = -1,BO = -1,},
			{frame = 6,offset = Vector(2,0),scale = Vector(1.2,-0.8),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 8,offset = Vector(-2,5),scale = Vector(1.4,-1),A = 1,RO = -1,GO = -1,BO = -1,},
			{frame = 10,offset = Vector(2,0),scale = Vector(1.2,-0.6),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 12,offset = Vector(-2,-5),scale = Vector(1.2,0.6),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 14,offset = Vector(0,-10),scale = Vector(0.8,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 16,offset = Vector(0,0),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			total = 16,
			launch = 6,
			specialcast = 2,
		},
		[2] = {
			{frame = 0,offset = Vector(0,-40),scale = Vector(0.6,-1.4),A = 0,RO = -1,GO = -1,BO = -1,},
			{frame = 2,offset = Vector(0,-10),scale = Vector(0.8,-1.2),A = 0.5,RO = -1,GO = -1,BO = -1,},
			{frame = 4,offset = Vector(0,0),scale = Vector(1.2,-0.8),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 6,offset = Vector(0,10),scale = Vector(0.8,-1.2),A = 0.5,RO = -1,GO = -1,BO = -1,},
			{frame = 8,offset = Vector(0,30),scale = Vector(0.6,-1.4),A = 0,RO = -1,GO = -1,BO = -1,},
			total = 8,
			launch = 4,
			cast = 4,
		},
		[3] = {
			{frame = 0,offset = Vector(0,-300),scale = Vector(0,0),A = 0,RO = 1,GO = 1,BO = 1,},
			{frame = 30,offset = Vector(0,-300),scale = Vector(1,-1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 40,offset = Vector(0,0),scale = Vector(1,-1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 42,offset = Vector(0,-10),scale = Vector(1.2,-0.8),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 44,offset = Vector(0,10),scale = Vector(0.8,-1.2),A = 0,RO = -1,GO = -1,BO = -1,},
			{frame = 46,offset = Vector(-2,5),scale = Vector(1.4,-1),A = 1,RO = -1,GO = -1,BO = -1,},
			{frame = 48,offset = Vector(2,0),scale = Vector(1.2,-0.6),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 50,offset = Vector(-2,-5),scale = Vector(1.2,0.6),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 52,offset = Vector(0,-10),scale = Vector(0.8,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 54,offset = Vector(0,0),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			shake = {[40] = true,},
			shake2 = {[32] = true,[34] = true,[36] = true,[38] = true,},
			specialcast = 30,
			total = 54,
			fall = 32,
			launch = 40,
		},
		[4] = {
			{frame = 0,offset = Vector(-5,-80),scale = Vector(0,0.6),A = 0,RO = 0,GO = 0,BO = 0,},
			{frame = 2,offset = Vector(0,-80),scale = Vector(0.8,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 4,offset = Vector(5,-80),scale = Vector(0,0.6),A = 1,RO = 0,GO = 0,BO = 0,},
			total = 4,
			cast = 2,
		},
		[5] = {
			{frame = 0,offset = Vector(0,-80),scale = Vector(0,0),A = 0,RO = 0,GO = 0,BO = 0,},
			{frame = 2,offset = Vector(0,-86),scale = Vector(0.8,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 4,offset = Vector(0,-88),scale = Vector(1.2,0.8),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 6,offset = Vector(0,-90),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 8,offset = Vector(0,-95),scale = Vector(1,-1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 16,offset = Vector(0,0),scale = Vector(0.8,-1.4),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 18,offset = Vector(0,-10),scale = Vector(1.2,-0.8),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 20,offset = Vector(0,10),scale = Vector(0.8,-1.2),A = 0,RO = -1,GO = -1,BO = -1,},
			{frame = 22,offset = Vector(-2,5),scale = Vector(1.4,-1),A = 1,RO = -1,GO = -1,BO = -1,},
			{frame = 24,offset = Vector(2,0),scale = Vector(1.2,-0.6),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 26,offset = Vector(-2,-5),scale = Vector(1.2,0.6),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 28,offset = Vector(0,-10),scale = Vector(0.8,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 30,offset = Vector(0,0),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			total = 30,
			specialcast = 6,
			fall = 8,
			launch = 18,
		},
		[6] = {
			{frame = 0,offset = Vector(0,-80),scale = Vector(0,0),A = 0,RO = 0,GO = 0,BO = 0,},
			{frame = 2,offset = Vector(0,-86),scale = Vector(0.8,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 4,offset = Vector(0,-88),scale = Vector(1.2,0.8),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 6,offset = Vector(0,-90),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 8,offset = Vector(0,-120),scale = Vector(0,2.4),A = 1,RO = 0,GO = 0,BO = 0,},
			total = 8,
			cast = 6,
		},
		[7] = {
			{frame = 0,offset = Vector(0,-120),scale = Vector(0,0),A = 0,RO = 0,GO = 0,BO = 0,},
			{frame = 2,offset = Vector(0,-110),scale = Vector(1,-1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 4,offset = Vector(0,-90),scale = Vector(1,-1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 12,offset = Vector(0,0),scale = Vector(1,-1.8),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 14,offset = Vector(0,-10),scale = Vector(1.2,-0.8),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 16,offset = Vector(0,10),scale = Vector(0.8,-1.2),A = 0,RO = -1,GO = -1,BO = -1,},
			{frame = 18,offset = Vector(-2,5),scale = Vector(1.4,-1),A = 1,RO = -1,GO = -1,BO = -1,},
			{frame = 20,offset = Vector(2,0),scale = Vector(1.2,-0.6),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 22,offset = Vector(-2,-5),scale = Vector(1.2,0.6),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 24,offset = Vector(0,-10),scale = Vector(0.8,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 26,offset = Vector(0,-15),scale = Vector(1,1.4),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 32,offset = Vector(0,-20),scale = Vector(1.2,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 40,offset = Vector(0,0),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			shake = {[14] = true,},
			specialcast = 2,
			total = 40,
			launch = 14,
		},
		[8] = {
			{frame = 0,offset = Vector(0,-80),scale = Vector(0,0),A = 0,RO = 0,GO = 0,BO = 0,},
			{frame = 2,offset = Vector(0,-86),scale = Vector(0.8,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 4,offset = Vector(0,-88),scale = Vector(1.2,0.8),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 6,offset = Vector(0,-90),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 8,offset = Vector(0,-110),scale = Vector(0.6,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 10,offset = Vector(0,-150),scale = Vector(0,2.4),A = 1,RO = 0,GO = 0,BO = 0,},
			total = 10,
			cast = 6,
			steps = 1,
		},
		[8.1] = {
			{frame = 0,offset = Vector(0,-90),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 2,offset = Vector(0,-90),scale = Vector(1,-1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 4,offset = Vector(0,-80),scale = Vector(1,-1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 14,offset = Vector(0,0),scale = Vector(0.8,-1.8),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 16,offset = Vector(0,-10),scale = Vector(1.2,-0.8),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 18,offset = Vector(0,10),scale = Vector(0.8,-1.2),A = 0,RO = -1,GO = -1,BO = -1,},
			{frame = 20,offset = Vector(-2,5),scale = Vector(1.4,-1),A = 1,RO = -1,GO = -1,BO = -1,},
			{frame = 22,offset = Vector(2,0),scale = Vector(1.2,-0.6),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 24,offset = Vector(-2,-5),scale = Vector(1.2,0.6),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 26,offset = Vector(0,-10),scale = Vector(0.8,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 28,offset = Vector(0,0),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			cast = 2,
			no2separate = true,
			launch = 16,
			total = 28,
		},
		[9] = {
			{frame = 0,offset = Vector(0,-70),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 2,offset = Vector(0,-65),scale = Vector(1.4,0.6),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 8,offset = Vector(0,-120),scale = Vector(0.8,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 10,offset = Vector(0,-120),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 39,offset = Vector(0,-110),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 40,offset = Vector(0,-110),scale = Vector(1,-1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 42,offset = Vector(0,-90),scale = Vector(1,-1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 50,offset = Vector(0,0),scale = Vector(1,-1.8),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 52,offset = Vector(0,-10),scale = Vector(1.2,-0.8),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 54,offset = Vector(0,10),scale = Vector(0.8,-1.2),A = 0,RO = -1,GO = -1,BO = -1,},
			{frame = 56,offset = Vector(-2,5),scale = Vector(1.4,-1),A = 1,RO = -1,GO = -1,BO = -1,},
			{frame = 58,offset = Vector(2,0),scale = Vector(1.2,-0.6),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 60,offset = Vector(-2,-5),scale = Vector(1.2,0.6),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 62,offset = Vector(0,-10),scale = Vector(0.8,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 64,offset = Vector(0,-15),scale = Vector(1,1.4),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 70,offset = Vector(0,-20),scale = Vector(1.2,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 78,offset = Vector(0,0),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			shake = {[52] = true,},
			specialcast = 40,
			total = 78,
			launch = 52,
		},
		[9.1] = {
			{frame = 0,offset = Vector(0,-60),scale = Vector(0,0),A = 0,RO = 0,GO = 0,BO = 0,},
			{frame = 5,offset = Vector(0,-65),scale = Vector(1.2,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 8,offset = Vector(0,-70),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 12,offset = Vector(0,-70),scale = Vector(0.8,1.4),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 14,offset = Vector(0,-68),scale = Vector(1.2,0.8),A = 1,RO = 1,GO = 1,BO = 1,},
			{frame = 16,offset = Vector(0,-65),scale = Vector(1.1,1.1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 18,offset = Vector(0,-70),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			set = 14,
			total = 32,
		},
		[9.2] = {
			{frame = 0,offset = Vector(0,-70),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 2,offset = Vector(0,-70),scale = Vector(1.2,1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 4,offset = Vector(0,-70),scale = Vector(1,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 6,offset = Vector(0,-70),scale = Vector(1.2,1),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 8,offset = Vector(0,-70),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			cast = 6,
			total = 8,
		},
		[10] = {
			{frame = 0,offset = Vector(0,-90),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			total = 0,
			Step_forward = true,
		},
		[10.1] = {
			{frame = 0,offset = Vector(0,-60),scale = Vector(1,1),A = 0,RO = 0,GO = 0,BO = 0,},
			{frame = 2,offset = Vector(0,-60),scale = Vector(1.2,1.2),A = 1,RO = 0,GO = 0,BO = 0,},
			{frame = 4,offset = Vector(0,-60),scale = Vector(1,1),A = 0,RO = 0,GO = 0,BO = 0,},
			separate = 2,
			total = 4,
			separate_finfo = function(player,ent)
				local mul = 3
				local ret = {finfo = {},einfo = {[1] = {mul = mul,},},steps = 2,step = 1,}
				table.insert(ret.finfo,{id = 9.1,iid = 1,})
				table.insert(ret.finfo,{id = 9,iid = 1,})
				return ret
			end,
		},
		[10.2] = {
			{frame = 0,offset = Vector(0,-90),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
			total = 0,
			Step_forward = true,
		},
		[11] = {
			{frame = 0,offset = Vector(0,-90),scale = Vector(1,1),A = 0,RO = 0,GO = 0,BO = 0,},
			{frame = 60,offset = Vector(0,-90),scale = Vector(1,1),A = 0,RO = 0,GO = 0,BO = 0,},
			total = 60,
			cast = 2,
		},
		[12] = {
			{frame = 0,offset = Vector(0,-90),scale = Vector(1,1),A = 0,RO = 0,GO = 0,BO = 0,},
			{frame = 20,offset = Vector(0,-90),scale = Vector(1,1),A = 0,RO = 0,GO = 0,BO = 0,},
			total = 20,
			cast = 2,
		},
	},
	bomb_transfer_info = {
		[1] = {
			{frame = 0,vel = 0,},
			{frame = 8,vel = 1,},
			{frame = 16,vel = 1.5,},
			{frame = 32,vel = 2,},
		},
		[2] = {
			{frame = 0,vel = 2,},
			{frame = 2,vel = 10,},
			{frame = 8,vel = 20,},
			{frame = 16,vel = 30,},
		},
	},
	bomb_appear_info = {
		{frame = 0,val = -100,scale = Vector(1,1),A = 0,},
		{frame = 2,val = -100,scale = Vector(1,1),A = 0,},
		{frame = 6,val = 0,scale = Vector(1.2,0.8),A = 1,},
		{frame = 7,val = 0,scale = Vector(0.9,1.1),A = 1,},
		{frame = 8,val = 0,scale = Vector(1,1),A = 1,},
		total = 8,
	},
	planet_info = {
		{frame = 0,val = 0,},
		{frame = 0.5,val = 0.2,},
		{frame = 0.6,val = 0.8,},
		{frame = 1,val = 1,},
	},
	mirror_info = {
		{frame = 0,val = 1,},
		{frame = 10,val = 1,},
		{frame = 60,val = -1,},
	},
	shift_id = {
		[2] = 1,
		[4] = 3,
		[6] = 5,
		[8] = 7,
		[10] = 9,
		[10.1] = 9.1,
		[10.2] = 9.2,
		[12] = 11,
	},
	separate_finfo = {
		[1] = {
			[0] = {id = 8.1,},
		},
	},
	Scythe_info = {
		{frame = 0,val = -90,},
		{frame = 1,val = 0,},
		{frame = 1.2,val = 20,},
	},
	knife_speed_rate = {
		{frame = 0,val = 1,},
		{frame = 5,val = 1.5,},
		{frame = 10,val = 2,},
		{frame = 20,val = 2.5,},
	},
	fade_info = {
		{frame = 0,offset = Vector(0,0),scale = Vector(1,1),A = 1,RO = 0,GO = 0,BO = 0,},
		{frame = 4,offset = Vector(0,-50),scale = Vector(0,5),A = 0,RO = -1,GO = -1,BO = -1,},
		total = 4,
	},
	ignore_type = {
		[1] = true,
		[3] = true,
	},
	birth_info = {
		total = 30,
	},
	coal_info = {
		{frame = 0,val = 0,scale = Vector(1,1),},
		{frame = 80,val = 0.2,scale = Vector(1.1,1.1),},
		{frame = 160,val = 0.4,scale = Vector(1.2,1.2),},
		{frame = 250,val = 0.6,scale = Vector(1.3,1.3),},
		{frame = 500,val = 1,scale = Vector(1.4,1.4),},
		{frame = 1000,val = 2,scale = Vector(1.7,1.7),},
	},
	prop_info = {
		{frame = 0,val = 2,scale = Vector(1.7,1.7),},
		{frame = 80,val = 1,scale = Vector(1.4,1.4),},
		{frame = 160,val = 0.5,scale = Vector(1.2,1.2),},
		{frame = 200,val = 0,scale = Vector(1,1),},
		{frame = 300,val = -0.5,scale = Vector(0.7,0.7),},
		{frame = 500,val = -0.8,scale = Vector(0.1,0.1),},
	},
	choco_info = {
		{frame = 0,scale = Vector(0.5,0.5),},
		{frame = 1,scale = Vector(1,1),},
		{frame = 2,scale = Vector(1.4,1.4),},
	},
	cascade_info = {
		{frame = 0,val = 0,},
		{frame = 2,val = 50,},
		{frame = 5,val = 200,},
		{frame = 10,val = 400,},
		{frame = 15,val = 1000,},
		{frame = 20,val = 2000,},
		{frame = 30,val = 3000,},
		coll = 2,
	},
	Rlaser_info = {
		{frame = 0,val = 0,A = 0,},
		{frame = 10,val = 1,A = 0.5,},
		{frame = 20,val = 1.5,A = 1,},
		{frame = 30,val = 1,A = 0,},
		tot = 35,
	},
	Sword_info = {
		{frame = 0,A = 0,val = 0,},
		{frame = 2,A = 1,val = 0.3,},
		{frame = 4,A = 1,val = 1,},
		{frame = 8,A = 0,val = 1.2,},
		cut = 2, -- 命中判定
		torsion = 5, -- 落地后再打横扫 Torsion（frame 4 已到 edpos）
		total = 8,
	},
	mxdelay2cnt = 20,
	wait_mul = 2,
}

function item.wait_time(player)
	return 3 * 10 * (player.MaxFireDelay + 1)
end

function item.get_anna()
	for playerNum = 1,Game():GetNumPlayers() do
		local player = Game():GetPlayer(playerNum - 1)
		if player:GetPlayerType() == item.entity then return player end
	end
end

--l local player_Anna2 = require("Qing_Remaster_scripts.player.player_Anna2") local q = player_Anna2.fire_anna_phantom(Game():GetPlayer(0),Vector(200,200),Vector(0,0),{}) q.Rotation = 60

function item.fire_anna_phantom(player,pos,vel,params)
	params = params or {}
	local q = Isaac.Spawn(1000,enums.Entities.Phantom,0,pos,vel,player):ToEffect()
	local s = q:GetSprite()
	local d = q:GetData()
	auxi.copy_sprite(player:GetSprite(),s)
	d[item.own_key.."Base"] = {color = params.color,}
	d[item.own_key.."Anna"] = {}
	s.Color = params.color or Color(1,1,1,0.5,-1,-1,-1)
	--q:AddEntityFlags(EntityFlag.FLAG_INTERPOLATION_UPDATE)
	return q
end

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_TEAR_UPDATE, params = nil,
Function = function(_,ent)
	local d = ent:GetData()
	if d[item.own_key.."effect"] then
		local s = ent:GetSprite()
		if d[item.own_key.."effect"].Replay then d[item.own_key.."effect"].Replay = nil s:Play(d[item.own_key.."effect"].name or s:GetAnimation(),true) end
	end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_LASER_UPDATE, params = nil,
Function = function(_,ent)
	local d = ent:GetData()
	if d[item.own_key.."effect"] then
		ent.Velocity = Vector(0,0)
		local player = d[item.own_key.."effect"].player
		if (d[item.own_key.."effect"].wait or 0) > 0 then d[item.own_key.."effect"].wait = d[item.own_key.."effect"].wait - 1 end	
		if d[item.own_key.."effect"].cascade then
			d[item.own_key.."effect"].counter = (d[item.own_key.."effect"].counter or 0) + 1
			local cascade_leg = auxi.check_lerp(d[item.own_key.."effect"].counter,item.cascade_info).val
			ent.MaxDistance = cascade_leg
			--local dir = d[item.own_key.."effect"].cascade.dir
			--ent.Angle = auxi.checkrounded(dir,-90,cascade_dir / 90,1 - cascade_dir / 90,360) + 90
			--math.asin(math.sin(cascade_dir) * (math.cos(dir) + math.sin(dir))/math.sqrt(2)) * 180/3.1415 - 90
			--math.atan(math.tan(cascade_dir) * math.cos(dir)) * 180/3.1415 - 90 + auxi.checkrounded((math.atan(math.tan(dir) * math.cos(45)) * 180/3.1415 + 90)* (cascade_dir/3.1415 * 2),0,1,0,360)
			if d[item.own_key.."effect"].counter == item.cascade_info.coll then 
				ent.Visible = true
				ent.Mass = 1
			end
		end
	end
	if d[item.own_key.."MawLaser"] then
		local r = d[item.own_key.."MawLaser"].Radius or 80
		ent.Radius = (ent.Radius * 0.9) + r * 0.1
	end
	if d[item.own_key.."Reffect"] then
		d[item.own_key.."Reffect"].counter = (d[item.own_key.."Reffect"].counter or 0) + 1
		local info = auxi.check_lerp(d[item.own_key.."Reffect"].counter,item.Rlaser_info)
		--ent.Radius = d[item.own_key.."Reffect"].radius * info.val
		ent:GetSprite().Color = auxi.MulColor(auxi.table2color(info),d[item.own_key.."Reffect"].color)
		if d[item.own_key.."Reffect"].counter > item.Rlaser_info.tot then ent:Remove() end
	end
	if d[item.own_key.."LinkBrimstone"] and d[item.own_key.."LinkBrimstone"].pos then
		if auxi.check_all_exists(d[item.own_key.."LinkBrimstone"].linker) then
			ent.Position = d[item.own_key.."LinkBrimstone"].linker.Position
		else d[item.own_key.."LinkBrimstone"] = nil ent:SetTimeout(1) return end
		if d[item.own_key.."LinkBrimstone"].wait then
			if d[item.own_key.."LinkBrimstone"].wait > 0 then d[item.own_key.."LinkBrimstone"].wait = d[item.own_key.."LinkBrimstone"].wait - 1 else ent.Visible = true d[item.own_key.."LinkBrimstone"].wait = nil end
		end
		local dir = ent.Position - d[item.own_key.."LinkBrimstone"].pos
		ent.Angle = 180 + dir:GetAngleDegrees()
		ent.MaxDistance = dir:Length()
	end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_BOMB_RENDER, params = nil,
Function = function(_,ent)
	local d = ent:GetData()
	if d[item.own_key.."effect"] then
		if d[item.own_key.."effect"].NoFall ~= true then
			if d[item.own_key.."effect"].Rocket and d[item.own_key.."effect"].delta == nil then
				d[item.own_key.."effect"].Rocket.posoffset = d[item.own_key.."effect"].Rocket.posoffset or auxi.ProtectVector(ent.PositionOffset)
				ent.PositionOffset = d[item.own_key.."effect"].Rocket.posoffset
			end
		end
		if d[item.own_key.."effect"].Appear then
			local info = auxi.check_lerp(d[item.own_key.."effect"].Appear.counter or 0,item.bomb_appear_info)
			ent.PositionOffset = ent.PositionOffset + Vector(0,info.val)
		end
	end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_BOMB_UPDATE, params = nil,
Function = function(_,ent)
	local d = ent:GetData()
	if d[item.own_key.."effect"] then
		if d[item.own_key.."effect"].Reload then 
			local info = d[item.own_key.."effect"].Reload
			local s = ent:GetSprite() 
			s:Load(info.name or "gfx/player/anna/_anna_rocket.anm2",true) 
			if info.Rname then s:ReplaceSpritesheet(0,info.Rname) s:LoadGraphics() end
			s:Play("Idle",true) 
			d[item.own_key.."effect"].Reload = nil 
			ent.Visible = true
		end
		ent.Velocity = Vector(0,0)
		d[item.own_key.."effect"].counter = (d[item.own_key.."effect"].counter or 0) + 1
		if d[item.own_key.."effect"].NoFall ~= true then
			if d[item.own_key.."effect"].Rocket then
				if d[item.own_key.."effect"].Rocket and d[item.own_key.."effect"].delta == nil then
					d[item.own_key.."effect"].Rocket.posoffset = d[item.own_key.."effect"].Rocket.posoffset or auxi.ProtectVector(ent.PositionOffset)
					ent.PositionOffset = d[item.own_key.."effect"].Rocket.posoffset
				end
			else
				local vel = 2 * d[item.own_key.."effect"].counter - 1
				ent.PositionOffset = ent.PositionOffset + Vector(0,vel)
			end
			if d[item.own_key.."effect"].delta then 
				d[item.own_key.."effect"].delta_counter = (d[item.own_key.."effect"].delta_counter or 0) + 1
				local info2 = auxi.check_lerp(d[item.own_key.."effect"].delta_counter,item.bomb_transfer_info[2])
				ent.PositionOffset = ent.PositionOffset + Vector(0,info2.vel)
			end
		end
		if d[item.own_key.."effect"].Appear then
			local s = ent:GetSprite()
			d[item.own_key.."effect"].Appear.color = d[item.own_key.."effect"].Appear.color or auxi.table2color(s.Color)
			d[item.own_key.."effect"].Appear.scale = d[item.own_key.."effect"].Appear.scale or auxi.Vector2Table(s.Scale)
			d[item.own_key.."effect"].Appear.counter = (d[item.own_key.."effect"].Appear.counter or 0) + 1
			local info = auxi.check_lerp(d[item.own_key.."effect"].Appear.counter,item.bomb_appear_info)
			s.Color = auxi.MulColor(d[item.own_key.."effect"].Appear.color,Color(1,1,1,info.A,1,1,1))
			s.Scale = auxi.mul_t(auxi.ProtectVector(d[item.own_key.."effect"].Appear.scale),info.scale)
			ent.PositionOffset = ent.PositionOffset + Vector(0,info.val)
			if d[item.own_key.."effect"].Appear.counter > item.bomb_appear_info.total then d[item.own_key.."effect"].Appear = nil end
		end
		ent.PositionOffset = Vector(ent.PositionOffset.X,math.min(1,ent.PositionOffset.Y))
		ent.DepthOffset = 1
		ent.EntityCollisionClass = EntityCollisionClass.ENTCOLL_NONE
		if ent.PositionOffset.Y > -5 then
			if d[item.own_key.."effect"].Rocket then 
				local player = CharacterAttackCompat.resolve_entity_player(ent, auxi.check_spawner_player(ent))
				if not player then ent:SetExplosionCountdown(0) d[item.own_key.."effect"] = nil return end
				Epic_holder.trigger_epic_effect(ent.Position,ent.ExplosionDamage,ent.TearFlags,ent.Color,player,ent,auxi.get_epic_list(player),{dmgself = not d[item.own_key.."safe"],})
				ent:SetExplosionCountdown(0) d[item.own_key.."effect"] = nil
			else
				ent.PositionOffset = Vector(0,0)
				d[item.own_key.."effect"].NoFall = true
				ent:SetExplosionCountdown(999 - ent.FrameCount%8)
				if d[item.own_key.."effect"].Trigger then ent:SetExplosionCountdown(0) d[item.own_key.."effect"] = nil end
			end
		else ent:SetExplosionCountdown(999 - ent.FrameCount%8) end
	end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_EFFECT_UPDATE, params = enums.Entities.Phantom,
Function = function(_,ent)
	local s = ent:GetSprite()
	local d = ent:GetData()
	local player = CharacterAttackCompat.resolve_entity_player(ent, auxi.check_spawner_player(ent))
	if not player then return end
	local ctrlvel = false
	if d[item.own_key.."Anna"] then ctrlvel = true end
	d[item.own_key.."Base"] = d[item.own_key.."Base"] or {}
	--if d[item.own_key.."Base"].color then auxi.PrintTable(auxi.color2table(d[item.own_key.."Base"].color)) end
	for i = 1,1 do if d[item.own_key.."Fade"] then
		d[item.own_key.."Fade"].counter = (d[item.own_key.."Fade"].counter or 0) + 1
		local info = auxi.check_lerp(d[item.own_key.."Fade"].counter or 0,item.fade_info)
		ent.SpriteScale = info.scale
		ent.PositionOffset = info.offset
		s.Color = auxi.MulColor(Color(1,1,1,info.A,1,1,1),d[item.own_key.."Base"].color or Color(1,1,1,0.5,-1,-1,-1))
		if d[item.own_key.."Fade"].counter > item.fade_info.total then d[item.own_key.."Fade"] = nil ent:Remove() return end
	elseif d[item.own_key.."Attack"] then
		local fminfo = d[item.own_key.."Attack"].forms[d[item.own_key.."Attack"].step or 0] or {}
		local finfo = item.attack_info[fminfo.id or 0]
		local einfo = d[item.own_key.."Attack"].extra_info[fminfo.iid or 1] or {}
		if fminfo.Slowdown then ctrlvel = false ent.Velocity = ent.Velocity * 0.5 end
		if finfo.waitable and finfo.waitable == d[item.own_key.."Attack"].counter and d[item.own_key.."Attack"].wait then
			local gdir = auxi.ggdir(player,true,true,nil,nil,{ignore_canwork = true,real = true,})
			d[item.own_key.."Attack"].waitcounter = (d[item.own_key.."Attack"].waitcounter or 0) + 1
			if d[item.own_key.."Attack"].waitcounter > item.wait_time(player) or player:GetData()[item.own_key.."Attack"] then
			elseif Game():IsPaused() or (not auxi.g_dir_can_work(player)) or gdir:Length() > 0.05 then break end
		end
		if d[item.own_key.."Attack"].Hide then 
			d[item.own_key.."Attack"].Hide = d[item.own_key.."Attack"].Hide - 1 
			if d[item.own_key.."Attack"].Hide < 0 then d[item.own_key.."Attack"].Hide = nil ent.Visible = true
			else ent.Visible = false break end
		end
		if fminfo.wait then fminfo.wait = fminfo.wait - 1 if fminfo.wait <= 0 then fminfo.wait = nil end break end
		if item.hold_knife_impact(d[item.own_key.."Attack"], finfo, 2) then break end
		d[item.own_key.."Attack"].counter = (d[item.own_key.."Attack"].counter or 0) + 2
		local info = auxi.check_lerp(d[item.own_key.."Attack"].counter or 0,finfo)
		d[item.own_key.."Record"] = d[item.own_key.."Record"] or {}
		d[item.own_key.."Record"].BaseScale = Vector(1,1)
		ent.SpriteScale = auxi.mul_t(info.scale,einfo.scale or Vector(1,1))
		ent.PositionOffset = info.offset
		--s.Scale = info.scale
		s.Color = auxi.MulColor(Color(1,1,1,info.A,1,1,1),d[item.own_key.."Base"].color or Color(1,1,1,0.5,-1,-1,-1))
		item.trigger_finfo(player,ent,finfo,einfo,{counter = d[item.own_key.."Attack"].counter,pos = ent.Position + ent.PositionOffset,})
		if d[item.own_key.."Attack"].counter > finfo.total then
			local nxfminfo = d[item.own_key.."Attack"].forms[(d[item.own_key.."Attack"].step or 0) + 1]
			while(nxfminfo and item.attack_info[nxfminfo.id or 0].Step_forward) do
				d[item.own_key.."Attack"].step = (d[item.own_key.."Attack"].step or 0) + 1
				nxfminfo = d[item.own_key.."Attack"].forms[(d[item.own_key.."Attack"].step or 0) + 1]
			end
			if nxfminfo then
				local nxeinfo = d[item.own_key.."Attack"].extra_info[nxfminfo.iid or -1]
				if nxeinfo and nxeinfo.pos and d[item.own_key.."Attack"].NoPos == nil then
					Game():MakeShockwave(ent.Position + ent.PositionOffset,0.035,0.025,10) 
					ent.Position = nxeinfo.pos
				end
				if d[item.own_key.."Attack"].ForceWise then 
					local pos = (auxi.get_nearest_enemy(nil,ent.Position) or ent).Position
					ent.Position = pos
				end
			end
			d[item.own_key.."Attack"].counter = 0
			d[item.own_key.."Attack"].step = (d[item.own_key.."Attack"].step or 0) + 1
			if auxi.check_all_exists(d[item.own_key.."Attack"].port) then
				d[item.own_key.."Attack"].port:GetData()[item.own_key.."AnnaPort"].Fade = true
				d[item.own_key.."Attack"].port = nil
			end
			local should_end = false
			if d[item.own_key.."Attack"].OneStep then
				if d[item.own_key.."Attack"].OneStep > 0 then d[item.own_key.."Attack"].OneStep = d[item.own_key.."Attack"].OneStep - 1 end
				if d[item.own_key.."Attack"].OneStep <= 0 then should_end = true end
			end
			if should_end or (d[item.own_key.."Attack"].total and d[item.own_key.."Attack"].step >= d[item.own_key.."Attack"].total) then
				release_dive_round(d[item.own_key.."Attack"], player)
				d[item.own_key.."Attack"] = nil
				d[item.own_key.."Fade"] = {}
			end
		end
	end end
	if ctrlvel then ent.Velocity = Vector(0,0) end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_PLAYER_RENDER, params = nil,
Function = function(_,player,offset)
	local d = player:GetData()
	if player:GetPlayerType() == item.entity then
		if (Game():GetRoom():GetRenderMode() ~= RenderMode.RENDER_WATER_REFLECT) then
			local cnt = (d[item.own_key.."charge"] or 0)
			local shotinfo = auxi.getshotinfo(player,{Extra = true,})
			local chocolate = auxi.has_have_coll(player, CollectibleType.COLLECTIBLE_CHOCOLATE_MILK)
			cnt = cnt * item.mxdelay2cnt / player.MaxFireDelay
			local chocolate_cnt = chocolate and math.max(0, math.min(100, cnt - 100)) or 0
			cnt = cnt / (chocolate and 1 or (shotinfo.mx or 1))
			local mx_cnt = player.MaxFireDelay / item.mxdelay2cnt
			local ret = Charging_Bar_holder.render_me(player,{name1 = item.own_key,name2 = item.own_key,name3 = item.own_key,loadname = "gfx/effects/chargebar/chargebar_Anna.anm2",
				check1 = function(val,ent)
					return cnt > 5
				end,
				check2 = function(val,ent) 
					return cnt >= 100
				end,
				check3 = function(val,ent)
					return math.ceil(cnt)
				end,
				signal1 = function(ent)
				end,
			})
			if chocolate then
				Charging_Bar_holder.render_me(player, {name1 = item.own_key.."chocolate_counter", name2 = item.own_key.."chocolate_counter", name3 = item.own_key.."chocolate_counter",
					loadname = "gfx/player/anna/chargebar_Anna_Chocolate.anm2", offset = ret.pos, color = Color(0.78, 0.46, 0.26, 1),
					check1 = function() return chocolate_cnt > 0 end,
					check2 = function() return chocolate_cnt >= 100 end,
					check3 = function() return math.ceil(chocolate_cnt) end,
				})
			end
			if auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_ANTI_GRAVITY) then
				Charging_Bar_holder.render_me(player,{name1 = item.own_key.."anti_counter",name2 = item.own_key.."anti_counter",name3 = item.own_key.."anti_counter",loadname = "gfx/effects/chargebar/chargebar_Anna_Anti.anm2",
					check1 = function(val,ent)
						return val > 5
					end,
					check2 = function(val,ent)
						return val >= item.wait_mul * mx_cnt * 100
					end,
					check3 = function(val,ent)
						return math.ceil(val/mx_cnt/item.wait_mul)
					end,
					signal1 = function(ent)
					end,
				})
			end
			if d[item.own_key.."Attack"] and d[item.own_key.."Attack"].birth then
				local cnt = d[item.own_key.."Attack"].birth.counter or 0
				Charging_Bar_holder.render_me(player,{name1 = item.own_key.."birth_counter",name2 = item.own_key.."birth_counter",name3 = item.own_key.."birth_counter",loadname = "gfx/effects/chargebar/chargebar_Anna_Birth.anm2",
					check1 = function(val,ent)
						return cnt > 5
					end,
					check2 = function(val,ent)
						return cnt >= item.birth_info.total
					end,
					check3 = function(val,ent)
						return math.ceil(cnt/item.birth_info.total * 100)
					end,
					signal1 = function(ent)
					end,
				})
			end
		end
	end
end,
})

table.insert(item.myToCall,#item.myToCall + 1,{CallBack = enums.Callbacks.POST_CHECK_PLAYER_POSITIONOFFSET, params = nil,
Function = function(_,player,value)
	local d = player:GetData()
	if d[item.own_key.."Attack"] then
		local finfo = item.attack_info[(d[item.own_key.."Attack"].forms[d[item.own_key.."Attack"].step or 0] or {}).id or 0]
		value.Offset = value.Offset + auxi.check_lerp(d[item.own_key.."Attack"].counter or 0,finfo).offset
		value.Remove = false
	end
end,
})

-- M6.1: dive / phantom sequence = persistent Attack (not grouping cohort).
local function attach_round_attack(attack_tab, player, opts)
	if not attack_tab or not player then return nil end
	local existing = attack_tab.round_attack
	if existing and existing.active and not existing.ending then
		return existing
	end
	attack_tab.round_attack = CharRound.open_persistent_player_attack(player, "tear", opts or {
		reason = "anna2_dive",
		position = player.Position,
	})
	if attack_tab.round_attack then
		attack_tab.round_attack._anna2_holders = 1
	end
	player:GetData()[item.own_key.."round_attack"] = attack_tab.round_attack
	return attack_tab.round_attack
end

-- share=true: Phantom_mult concurrent holders. share=false/nil: ownership transfer (weapon 8).
local function restore_round_after_deepcopy(dst_tab, round_attack, share)
	if dst_tab and round_attack then
		dst_tab.round_attack = round_attack
		if share then
			round_attack._anna2_holders = (round_attack._anna2_holders or 1) + 1
		end
	end
	return dst_tab
end

local function release_dive_round(attack_tab, player)
	local pd = player and player:GetData()
	local round = (attack_tab and attack_tab.round_attack)
		or (pd and pd[item.own_key.."round_attack"])
	if attack_tab then attack_tab.round_attack = nil end
	if not round then
		if pd then pd[item.own_key.."round_attack"] = nil end
		return
	end
	local holders = (round._anna2_holders or 1) - 1
	round._anna2_holders = holders
	if holders <= 0 then
		CharRound.seal_persistent_attack(round)
		if pd then pd[item.own_key.."round_attack"] = nil end
	end
end

local function resolve_dive_round(player, ent)
	local ed = ent and ent:GetData()
	local pd = player and player:GetData()
	local tab = (ed and ed[item.own_key.."Attack"]) or (pd and pd[item.own_key.."Attack"])
	if tab then
		return attach_round_attack(tab, player, {
			reason = "anna2_dive",
			position = (ent and ent.Position) or player.Position,
			emitter = ent or player,
		})
	end
	return pd and pd[item.own_key.."round_attack"]
end

local function with_anna2_fire(player, ent, reason, fn)
	if CharRound.holder.PeekFireContext() then
		return fn()
	end
	local attack = resolve_dive_round(player, ent)
	if attack and attack.active and not attack.ending then
		return CharRound.with_inherit_attack(attack, {
			reason = reason or "anna2_fire",
			emitter = ent or player,
		}, fn)
	end
	-- No live dive Attack: never open a cohort (would spam Create every frame from
	-- idle release_launch / residual cleanup). Missing parent → untracked.
	return CharRound.with_untracked(reason or "anna2_orphan_fire", fn)
end

function item.cast_bomb(player,pos,vel,params)
	params = params or {}
	local opts = attack_holder.CopyFireContext("anna2_cast_bomb") or { mode = "untracked", reason = "anna2_cast_bomb_orphan" }
	local q = attack_holder.FireBomb(player, pos, vel, opts)
	local d = q:GetData()
	d[item.own_key.."effect"] = {counter = 0,}
	if params.Appear and params.Rocket then d[item.own_key.."effect"].Appear = {counter = 0,} end
	if q.Variant == 19 or params.Rocket == true then 
		local s1 = (q.Variant == 19)
		local s = q:GetSprite()
		d[item.own_key.."effect"].Rocket = {}
		q.Variant = 0 
		if s1 then s.Rotation = 90
		else 
			d[item.own_key.."effect"].Reload = {} 
			q.Visible = false
			if params.main then else d[item.own_key.."effect"].Reload.Rname = "gfx/effects/rockets/Small_missile.png" end
		end
	end
	if q.Variant == 20 and q.SubType == 1 then q.Variant = 17 d[item.own_key.."effect"].Rocket = {} end
	return q
end

function item.check_brim_mode(weap,player,tearflags)
	local ret = 0
	if weap == 2 or auxi.has_have_coll(player,118) then
		if weap == 2 and auxi.has_have_coll(player,118) then ret = 2 else ret = 1 end
	end
	if (tearflags & BitSet128(1<<60,0) == BitSet128(1<<60,0)) then 
		ret = ret | 4
	end
	return ret
end

function item.cast_brim(player,pos,vel,params)
	params = params or {}
	if (params.mode and params.mode == 1) or (not params.tri and not params.both) then params.charge = (params.charge or 1) * 0.5 end
	local tearflags = params.tearflags
	params.tri = params.tri or (tearflags and (tearflags & BitSet128(1<<60,0) == BitSet128(1<<60,0)))
	local brim_opts = attack_holder.CopyFireContext("anna2_cast_brim") or { mode = "untracked", reason = "anna2_cast_brim_orphan" }
	brim_opts.damage_multiplier = params.charge or 1
	local q = attack_holder.FireBrimstone(player, vel, brim_opts)
	q.CollisionDamage = 0
	q:SetTimeout(99)
	q.Mass = 0
	q.DisableFollowParent = true
	q.Variant = 5
	q.Position = pos
	q.TearFlags = (tearflags or q.TearFlags) & ~(BitSet128(1<<19,0) | BitSet128(1<<38,0))
	if (params.mode and (params.mode & 4 == 4)) or params.tri then 
		q.Variant = 3 q:GetSprite().Color = player.TearColor if (params.mode and params.mode == 1) or (not params.both) then q:SetMaxDistance(90) end
		local s = q:GetSprite() s:Load("gfx/007.003_Shoop Laser.anm2",true) s:Play("LargeRedLaser",true)
	end
	q:GetData()[item.own_key.."effect"] = {player = player,}
	if params.skip then
	else q:Update() q:Update() end
	SFXManager():Stop(SoundEffect.SOUND_REDLIGHTNING_ZAP_WEAK)
	SFXManager():Stop(SoundEffect.SOUND_REDLIGHTNING_ZAP)
	SFXManager():Stop(SoundEffect.SOUND_REDLIGHTNING_ZAP_STRONG)
	SFXManager():Stop(SoundEffect.SOUND_REDLIGHTNING_ZAP_BURST)
	SFXManager():Stop(SoundEffect.SOUND_ANGEL_BEAM)
	return q
end

function item.release_launch(player,ent,params)
	params = params or {}
	local d = player:GetData()
	-- Idle PLAYER_UPDATE calls this every frame when not diving; skip empty work
	-- so Attack Fire Context is never opened for a no-op.
	if not d[item.own_key.."Bomb"] and not d[item.own_key.."Brim"] then
		return
	end
	return with_anna2_fire(player, ent, "anna2_release_launch", function()
	local tearflags = params.tearflags or BitSet128(0,0)
	if d[item.own_key.."Bomb"] then
		for u,v in pairs(d[item.own_key.."Bomb"]) do
			if auxi.check_all_exists(v) then
				v:GetData()[item.own_key.."effect"] = v:GetData()[item.own_key.."effect"] or {}
				v:GetData()[item.own_key.."effect"].Trigger = true
				v:GetData()[item.own_key.."effect"].delta = true
			end
		end
		d[item.own_key.."Bomb"] = nil
	end
	if d[item.own_key.."Brim"] then
		for u,v in pairs(d[item.own_key.."Brim"]) do
			if auxi.check_exists(v) then
				if v:GetData()[item.own_key.."effect"] == nil or (v:GetData()[item.own_key.."effect"].main == nil) then
					local cnt = auxi.choose(1,2,3,4)
					for i = 1,cnt do
						local dir = (ent.Position - v.Position):GetAngleDegrees() + 90 + 90 * (i - 0.5) / cnt - 45
						v:SetTimeout(40)
						local q = item.cast_brim(player,v.Position,auxi.get_by_rotate(nil,dir,1),{charge = 0.2,tearflags = tearflags,})
						q.Visible = false
						q:SetMaxDistance(0)
						q:GetData()[item.own_key.."effect"].wait = 10
						q:GetData()[item.own_key.."effect"].cascade = {dir = dir,}
						q:SetTimeout(30)
					end
				else
					v:SetTimeout(40)
					local rnd = auxi.random_1() * 360
					local cnt = auxi.choose(5,6,7,8)
					for i = 1,cnt do
						local q = item.cast_brim(player,ent.Position,auxi.get_by_rotate(nil,rnd + i * 360/cnt,1),{charge = 0.2,tearflags = tearflags,})
						q.Visible = false
						q:SetMaxDistance(0)
						q:GetData()[item.own_key.."effect"].wait = 10
						q:GetData()[item.own_key.."effect"].cascade = {dir = rnd + i * 360/cnt,}
						q:SetTimeout(30)
					end
				end
			end
		end
		d[item.own_key.."Brim"] = nil
	end
	if not d[item.own_key.."Bomb"] and not d[item.own_key.."Brim"] then
		-- Keep persistent dive Attack until dive ends; do not Seal here.
	end
	end)
end

local function knife_preaim_hover(aim, target_pos)
	local base = aim.origin + aim.offset
	-- 刀的可见位置还带有 -90 的 PositionOffset；用可见刀尖与目标计算向下夹角。
	local y = math.max(base.Y - 120, math.min(base.Y, target_pos.Y + 30))
	local downward = target_pos.Y - (y - 90)
	local cone_width = math.max(0, downward) * math.tan(math.rad(30))
	local wanted_x = math.max(target_pos.X - cone_width, math.min(base.X, target_pos.X + cone_width))
	local x = base.X + math.max(-100, math.min(100, wanted_x - base.X))
	local hover = Vector(x, y)
	local angle = downward > 0 and math.deg(math.atan(math.abs(target_pos.X - x), downward)) or 180
	local move = (hover - base):Length()
	local score = move * 1.2 + math.max(0, angle - 30) * 6
		+ (target_pos - aim.origin):Length() * 0.08
	return hover, score
end

function item.control_linkers(player,ent,params)
	params = params or {}
	if auxi.check_all_exists(ent:GetData()[item.own_key.."linked_bomb"]) then
		local q = ent:GetData()[item.own_key.."linked_bomb"]
		q.PositionOffset = params.pos - ent.Position + Vector(0,15) * math.abs(ent.SpriteScale.Y)		--!!
		q.Position = ent.Position
	end
	if auxi.check_exists(ent:GetData()[item.own_key.."linked_brim"]) then
		local q = ent:GetData()[item.own_key.."linked_brim"]
		q.PositionOffset = params.pos - ent.Position + Vector(0,15) * math.abs(ent.SpriteScale.Y)
		q.PositionOffset = Vector(q.PositionOffset.X,math.min(0,q.PositionOffset.Y))
		q.Position = ent.Position
	end
	if ent:GetData()[item.own_key.."linked_knife"] then
		local d2 = ent:GetData()
		local knives = d2[item.own_key.."linked_knife"]
		d2[item.own_key.."knife"] = d2[item.own_key.."knife"] or {rnd = auxi.random_1() * 360,}
		d2[item.own_key.."knife"].counter = (d2[item.own_key.."knife"].counter or 0) + 1
		local cnt = d2[item.own_key.."knife"].counter
		local attack = d2[item.own_key.."Attack"]
		local form = attack and attack.forms and attack.forms[attack.step or 0]
		local knife_stage = form and form.id == 9
		local preaim = knife_stage and (attack.counter or 0) < item.attack_info[9].specialcast - 8
		local locked_aim = knife_stage and not preaim
			and (attack.counter or 0) < item.attack_info[9].specialcast
		if preaim then
			local enemies = auxi.getenemies()
			local assigned, used = {}, {}
			for u,v in ipairs(knives) do
				local knife_data = v:GetData()[item.own_key.."AnnaKnife"]
				if not knife_data.preaim then
					local rng = player:GetCollectibleRNG(CollectibleType.COLLECTIBLE_MOMS_KNIFE)
					knife_data.preaim = {
						origin = Vector(v.Position.X, v.Position.Y),
						offset = Vector((u - (#knives + 1) / 2) * 60 + (rng:RandomFloat() - 0.5) * 16,
							-45 - rng:RandomFloat() * 20),
					}
				end
			end
			-- 全局选最合适的刀/敌人配对，先尽量一刀一个目标，再允许重复。
			for _ = 1,math.min(#knives, #enemies) do
				local best_knife, best_enemy, best_score
				for u,v in ipairs(knives) do
					if not assigned[u] then
						local aim = v:GetData()[item.own_key.."AnnaKnife"].preaim
						for _, enemy in ipairs(enemies) do
							if not used[GetPtrHash(enemy)] then
								local _, score = knife_preaim_hover(aim, enemy.Position)
								if aim.target and auxi.check_all_exists(aim.target)
									and GetPtrHash(aim.target) ~= GetPtrHash(enemy) then score = score + 25 end
								if not best_score or score < best_score then
									best_knife, best_enemy, best_score = u, enemy, score
								end
							end
						end
					end
				end
				if not best_knife then break end
				assigned[best_knife] = best_enemy
				used[GetPtrHash(best_enemy)] = true
			end
			for u,v in ipairs(knives) do
				local aim = v:GetData()[item.own_key.."AnnaKnife"].preaim
				local target = assigned[u]
				if not target then
					local best_score
					for _, enemy in ipairs(enemies) do
						local _, score = knife_preaim_hover(aim, enemy.Position)
						if aim.target and auxi.check_all_exists(aim.target)
							and GetPtrHash(aim.target) ~= GetPtrHash(enemy) then score = score + 25 end
						if not best_score or score < best_score then target, best_score = enemy, score end
					end
				end
				aim.target = target
				-- 无敌人时三把刀与安娜攻击同一个当前位置。
				aim.target_pos = target and target.Position or ent.Position
				local hover_pos = knife_preaim_hover(aim, aim.target_pos)
				v.Velocity = (hover_pos - v.Position) * 0.3
				v.PositionOffset = v.PositionOffset * 0.65 + Vector(0,-90) * 0.35
				v:GetSprite().Rotation = (aim.target_pos - (v.Position + v.PositionOffset)):GetAngleDegrees() - 90
			end
		elseif locked_aim then
			for _,v in ipairs(knives) do
				local aim = (v:GetData()[item.own_key.."AnnaKnife"] or {}).preaim
				if aim then
					local target = aim.target
					if target and auxi.check_all_exists(target) and auxi.isenemies(target) and not target:IsDead() then
						aim.target_pos = target.Position
					end
					v.Velocity = Vector(0,0)
					v:GetSprite().Rotation = (aim.target_pos - (v.Position + v.PositionOffset)):GetAngleDegrees() - 90
				end
			end
		else
			for u,v in ipairs(knives) do
				v.PositionOffset = params.pos - ent.Position + Vector(0,math.sin(math.rad(cnt * 15 + u * 360/#knives)) * 10)
				local tgpos = ent.Position + auxi.get_by_rotate(nil,d2[item.own_key.."knife"].rnd + cnt * 15 + u * 360/#knives,40 * ent.SpriteScale.X)
				v.Velocity = (tgpos - v.Position) * 0.2
			end
		end
	end
end

function item.release_linked_knives(player, ent)
	local data = ent:GetData()
	local knives = data[item.own_key.."linked_knife"]
	if not knives then return end
	local attack = data[item.own_key.."Attack"]
	for i = 1,#knives do
		local knife = table.remove(knives, 1)
		local aim = (knife:GetData()[item.own_key.."AnnaKnife"] or {}).preaim
		local target_pos = aim and aim.target_pos
		knife:GetData()[item.own_key.."Cast"] = {
			counter = 0,
			dir = target_pos and (target_pos - knife.Position) or (knife.Position - ent.Position),
			tgpos = target_pos,
			locked = aim ~= nil,
			target = aim and aim.target,
			last_target_pos = target_pos,
		}
		if attack then
			-- Effect Update 是 30 Hz，玩家攻击计数是 60 Hz；落下高度收敛通常决定抵达时间。
			local rate = 0.2 * math.min(1.5, math.max(0.1, player.ShotSpeed))
			local height = math.abs(knife.PositionOffset.Y + 16)
			local fall_ticks = height > 5 and math.ceil(math.log(5 / height) / math.log(1 - rate)) or 0
			local expected = (attack.counter or 0) + fall_ticks * 2 + 2
			attack.knife_expected_launch = math.max(attack.knife_expected_launch or 0, expected)
		end
	end
	if #knives == 0 then
		data[item.own_key.."linked_knife"] = nil
		if attack then
			attack.knife_hold_remaining = math.max(0, (attack.knife_expected_launch or 52) - 52)
		end
	end
end

function item.hold_knife_impact(attack, finfo, step)
	if finfo ~= item.attack_info[9] or not attack.knife_all then return false end
	if attack.counter == finfo.specialcast and (attack.knife_hold_remaining or 0) > 0 then
		attack.knife_hold_remaining = math.max(0, attack.knife_hold_remaining - step)
		return true
	end
	if attack.counter < finfo.launch - step or attack.counter >= finfo.launch then return false end
	for _, knife in ipairs(attack.knife_all) do
		if auxi.check_all_exists(knife) and not knife:GetData()[item.own_key.."Trigger"] then
			attack.knife_waiting_for_landing = true
			return true
		end
	end
	if attack.knife_waiting_for_landing then
		attack.knife_landing_margin = (attack.knife_landing_margin or 0) + step
		if attack.knife_landing_margin <= 2 then return true end
	end
	return false
end

function item.trigger_finfo(player,ent,finfo,einfo,params)
	return with_anna2_fire(player, ent, "anna2_finfo", function()
	params = params or {}
	local d = player:GetData()
	local tearHitParams = einfo.tearHitParams or player:GetTearHitParams(WeaponType.WEAPON_TEARS,1,auxi.choose(0,1))
	local tearflags = (einfo.tearflags or BitSet128(0,0)) | tearHitParams.TearFlags
	local dmg = tearHitParams.TearDamage * 5 * (einfo.dmgmul or 1) * (params.dmgrate or 1)
	if finfo.launch and finfo.launch == params.counter then 
		item.anna_attack(player,ent,ent.Position,einfo,params) 
		if params.main then
			item.release_launch(player,ent,tearflags)
		end
		if auxi.check_all_exists(ent:GetData()[item.own_key.."linked_bomb"]) then
			local q = ent:GetData()[item.own_key.."linked_bomb"]
			q.PositionOffset = Vector(0,0)
			ent:GetData()[item.own_key.."linked_bomb"] = nil
		end
		if auxi.check_exists(ent:GetData()[item.own_key.."linked_brim"]) then
			local q = ent:GetData()[item.own_key.."linked_brim"]
			q.PositionOffset = Vector(0,10)
			ent:GetData()[item.own_key.."linked_brim"] = nil
		end
	end
	local weap = einfo.weap or auxi.get_weapon(player)
	if (finfo.fall or finfo.specialcast or -1) == params.counter then 
		if d[item.own_key.."Bomb"] then
			for u,v in pairs(d[item.own_key.."Bomb"]) do
				if auxi.check_all_exists(v) then
					v:GetData()[item.own_key.."effect"] = v:GetData()[item.own_key.."effect"] or {}
					v:GetData()[item.own_key.."effect"].delta = true
				end
			end
		end
	end
	if finfo.specialcast and finfo.specialcast == params.counter then 
		if (weap == 5 or weap == 6) or (auxi.has_have_coll(player,168) or auxi.has_have_coll(player,52)) then
			local both = (auxi.has_have_coll(player,168) and weap == 6) or (auxi.has_have_coll(player,52) and weap == 5)
			local rocket = auxi.has_have_coll(player,168) or weap == 6
			local q = item.cast_bomb(player,ent.Position,Vector(0,0),{Rocket = rocket,main = true,})
			if (ent:GetData()[item.own_key.."Attack"] or {}).ForceWise then q:GetData()[item.own_key.."safe"] = true end
			q:GetData()[item.own_key.."effect"].NoFall = true
			ent:GetData()[item.own_key.."linked_bomb"] = q
			d[item.own_key.."Bomb"] = d[item.own_key.."Bomb"] or {}
			table.insert(d[item.own_key.."Bomb"],q)
		end
		if weap == 2 or auxi.has_have_coll(player,118) then
			local both = weap == 2 and auxi.has_have_coll(player,118)
			local q = item.cast_brim(player,ent.Position,Vector(0,-1),{both = both,tearflags = tearflags,})
			q:GetData()[item.own_key.."effect"].main = true
			d[item.own_key.."Brim"] = d[item.own_key.."Brim"] or {}
			ent:GetData()[item.own_key.."linked_brim"] = q
			table.insert(d[item.own_key.."Brim"],q)
		elseif (tearflags & BitSet128(1<<60,0) == BitSet128(1<<60,0)) then
			local cnt = auxi.choose(3,4,5) local rnd = auxi.random_1() * 360
			for i = 1,cnt do
				local q = item.cast_brim(player,ent.Position,Vector(0,-1),{tearflags = tearflags,charge = 0.33,})
				q.Angle = rnd + i * 360/cnt
				q:SetTimeout(5)
				--q.Velocity = auxi.get_by_rotate(nil,q.Angle + 180,10 * player.ShotSpeed)
			end
		end
		if weap == 13 or auxi.has_have_coll(player,579) then
			local both = (weap == 13 and auxi.has_have_coll(player,579))
			local q = Isaac.Spawn(1000,enums.Entities.AnnaHelper,0,ent.Position,Vector(0,0),player)
			local d2 = q:GetData()
			local mul = 1
			d2[item.own_key.."Sword"] = {mul = mul,rdpos = ent.Position,}
			auxi.copy_sprite(player:GetSprite(),q:GetSprite())
			einfo.Sword = {}
			q.Visible = false
		end
		item.release_linked_knives(player, ent)
	end
	if finfo.cast and finfo.cast == params.counter then 
		local fired = false
		local brimmode = item.check_brim_mode(weap,player,tearflags)
		if (weap == 5 or weap == 6) or (auxi.has_have_coll(player,168) or auxi.has_have_coll(player,52)) then
			local both = (auxi.has_have_coll(player,168) and weap == 6) or (auxi.has_have_coll(player,52) and weap == 5)
			local rocket = auxi.has_have_coll(player,168) or weap == 6
			local q = item.cast_bomb(player,ent.Position,Vector(0,0),{Rocket = rocket,Appear = not both,})
			if (ent:GetData()[item.own_key.."Attack"] or {}).ForceWise then q:GetData()[item.own_key.."safe"] = true end
			q.PositionOffset = params.pos - ent.Position
			d[item.own_key.."Bomb"] = d[item.own_key.."Bomb"] or {}
			table.insert(d[item.own_key.."Bomb"],q)
		end
		if weap == 13 or auxi.has_have_coll(player,579) then
			local both = (weap == 13 and auxi.has_have_coll(player,579))
			local q = Isaac.Spawn(1000,enums.Entities.AnnaHelper,0,ent.Position,Vector(0,0),player)
			local d2 = q:GetData()
			local mul = 1
			if both then mul = 3 end
			d2[item.own_key.."Sword"] = {mul = mul,brimmode = brimmode,}
			auxi.copy_sprite(player:GetSprite(),q:GetSprite())
			einfo.Sword = {}
			q.Visible = false
			fired = true
		end
		if ent:GetData()[item.own_key.."linked_knife"] then
			local d2 = ent:GetData()
			local tg = d2[item.own_key.."linked_knife"][#d2[item.own_key.."linked_knife"] ]
			tg:GetData()[item.own_key.."Cast"] = {counter = 0,dir = tg.Position - ent.Position,brimmode = brimmode,}
			table.remove(d2[item.own_key.."linked_knife"],#d2[item.own_key.."linked_knife"])
			if #d2[item.own_key.."linked_knife"] == 0 then d2[item.own_key.."linked_knife"] = nil end
			fired = true
		end
		if (weap == 2 or auxi.has_have_coll(player,118) or (tearflags & BitSet128(1<<60,0) == BitSet128(1<<60,0))) and fired ~= true then
			if finfo.no2separate then
				local both = (weap == 2 and auxi.has_have_coll(player,118))
				local q = item.cast_brim(player,ent.Position,Vector(0,-1),{both = both,tearflags = tearflags,})
				d[item.own_key.."Brim"] = d[item.own_key.."Brim"] or {}
				ent:GetData()[item.own_key.."linked_brim"] = q
				table.insert(d[item.own_key.."Brim"],q)
			else
				local q = item.fire_anna_phantom(player,ent.Position,Vector(0,0),{})
				local d2 = q:GetData()
				local info = auxi.check_if_any(item.separate_finfo[1],player,ent)
				d2[item.own_key.."Attack"] = {target = q,counter = 0,step = 0,forms = info.finfo or info,extra_info = info.einfo or {[1] = auxi.deepCopy(einfo),},OneStep = info.steps or finfo.steps or 1,}
				attach_round_attack(d2[item.own_key.."Attack"], player, { reason = "anna2_separate", position = ent.Position, emitter = q })
			end
		end
	end
	item.control_linkers(player,ent,params)
	if finfo.separate and finfo.separate == params.counter then 
		local q = item.fire_anna_phantom(player,ent.Position,Vector(0,0),{})		--!!
		local d2 = q:GetData()
		local info = auxi.check_if_any(finfo.separate_finfo,player,ent)
		d2[item.own_key.."Attack"] = {target = q,counter = 0,step = info.step or 0,forms = info.finfo or info,extra_info = info.einfo or {},OneStep = info.steps or finfo.steps,}
		attach_round_attack(d2[item.own_key.."Attack"], player, { reason = "anna2_separate", position = ent.Position, emitter = q })
		if ent:GetData()[item.own_key.."Base"] then q:GetData()[item.own_key.."Base"].color = ent:GetData()[item.own_key.."Base"].color end
	end
	if finfo.set and finfo.set == params.counter then 
		ent:GetData()[item.own_key.."linked_knife"] = ent:GetData()[item.own_key.."linked_knife"] or {}
		local attack = ent:GetData()[item.own_key.."Attack"]
		if attack then attack.knife_all = {} end
		einfo.Knife = {}
		local mul = einfo.mul or 3
		for i = 1,mul do 
			local q = Isaac.Spawn(1000,enums.Entities.AnnaHelper,0,ent.Position,Vector(0,0),player)
			local s2 = q:GetSprite()
			s2:Load("gfx/player/anna/_anna_knife.anm2")
			s2:Play("Appear",true)
			q:GetData()[item.own_key.."AnnaKnife"] = {counter = 0,linker = ent,}
			table.insert(ent:GetData()[item.own_key.."linked_knife"],q)
			if attack then table.insert(attack.knife_all, q) end
		end
	end
	if finfo.scythe and finfo.scythe == params.counter and auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_DEATHS_TOUCH) then
		--local pos = auxi.find_target_on_dir(((ent:GetData()[item.own_key.."Attack"] or {}).target or ent).Position,auxi.random_r(),nil,{leg = player.TearRange * 0.5,leg2 = 0.1 * player.TearRange,}).pos
		local tg = (ent:GetData()[item.own_key.."Attack"] or {}).target or ent local tent = auxi.get_nearest_enemy(nil,tg.Position) or tg
		local q = Isaac.Spawn(1000,enums.Entities.AnnaHelper,0,tent.Position,Vector(0,0),player)
		local d2 = q:GetData()
		local mul = 1
		local dir = q.Position - params.pos
		if auxi.check_for_the_same(tent,ent) then dir = q.Position - player.Position end
		d2[item.own_key.."Sword"] = {mul = mul,Scythe = true,recorddir = {[1] = dir:Normalized(),},}
		q.Visible = false
		auxi.copy_sprite(player:GetSprite(),q:GetSprite())
	end
	if tearflags & BitSet128(1<<57,0) == BitSet128(1<<57,0) and finfo.total == params.counter and finfo.port then
		local tg = (ent:GetData()[item.own_key.."Attack"] or {}).target or ent
		local dir = tg.Position - params.pos
		local q = Isaac.Spawn(7,10,0,params.pos,Vector(0,0),player):ToLaser()
		q.Angle = dir:GetAngleDegrees()
		q.MaxDistance = dir:Length()
		q:SetTimeout(2)
		q.OneHit = true
		q.CollisionDamage = dmg * 0.3
		q.PositionOffset = Vector(0,0)
	end
	--if finfo.shake2 and auxi.check_if_any(finfo.shake2[params.counter],player,ent) then Game():MakeShockwave(params.pos,0.5,0.25,2) end
	if params.main and finfo.shake and auxi.check_if_any(finfo.shake[params.counter],player,ent) then
		Game():MakeShockwave(params.pos,1,0.05,20) 
		Game():ShakeScreen(60)
	end
	if tearflags & BitSet128(1<<2,0) == BitSet128(1<<2,0) and finfo.launch then
		if params.counter < finfo.launch then 
			local tg = auxi.get_nearest_enemy(nil,ent.Position)
			if auxi.check_all_exists(tg) then ent.Velocity = (tg.Position - ent.Position) * 0.4 * math.min(2,player.ShotSpeed)
			else ent.Velocity = Vector(0,0) end
		elseif params.counter == finfo.launch then ent.Velocity = Vector(0,0) end
	end
	if tearflags & BitSet128(1<<31,0) == BitSet128(1<<31,0) then
		if auxi.check_all_exists(ent:GetData()[item.own_key.."Godhead"]) then else
			local q = Isaac.Spawn(1000,enums.Entities.AnnaHelper,0,ent.Position,Vector(0,0),player)
			ent:GetData()[item.own_key.."Godhead"] = q
			q:GetData()[item.own_key.."Godhead"] = {linker = ent,Update = 2,}
			local s2 = q:GetSprite() s2:Load("gfx/effects/anna/Halo_godhead_ring.anm2",true) s2:Play("Idle",true)
		end
		local q = ent:GetData()[item.own_key.."Godhead"]
		if auxi.check_all_exists(q) then
			q.Position = ent.Position
			q.PositionOffset = params.pos - ent.Position + auxi.mul_t(Vector(0,-10),auxi.ProtectVector(ent.SpriteScale))
			q.DepthOffset = ent.DepthOffset - 5
			-- 光环视觉和判定共用道具尺寸，避开幻影动画的压缩帧。
			q:GetSprite().Scale = auxi.ProtectVector(einfo.scale or Vector(1,1))
			q:GetData()[item.own_key.."Godhead"].Update = 2
			q:GetData()[item.own_key.."Godhead"].counter = (q:GetData()[item.own_key.."Godhead"].counter or 0) + 1
			local range = 100 * (einfo.range_mul or 1)
			local n_entity = Isaac.GetRoomEntities()
			if q:GetData()[item.own_key.."Godhead"].counter % 3 == 2 then for u,v in pairs(n_entity) do if (v.Position - params.pos):Length() < range then 
				if auxi.isenemies(v) or ((not v:HasEntityFlags(EntityFlag.FLAG_FRIENDLY)) and auxi.check_if_any(item.ignore_type[v.Type],v) ~= true) then
					v:TakeDamage(dmg * 0.1,0,EntityRef(player),0) 
				end
			end end end
		end
	end	
	end)
end

function item.anna_attack(player,ent,pos,einfo,params)
	return with_anna2_fire(player, ent, "anna2_attack", function()
	einfo = einfo or {}
	params = params or {}
	-- 主攻击与宝宝副本共用同一份 TearParams 采样，避免概率 flag/颜色在同次攻击内各自重投。
	einfo.tearHitParams = einfo.tearHitParams
		or player:GetTearHitParams(WeaponType.WEAPON_TEARS,1,auxi.choose(0,1))
	-- 只在里 Anna 的统一落点攻击入口复制；表 Anna 位于 player_Anna.lua，不经过此路径，
	-- 因此不会被引入里 Anna 的 Maw/black-hole 等新效果。
	if not params.advanced_familiar_copy then
		local CharacterFamiliars = require("Qing_Remaster_scripts.mimics.Character_Advanced_Familiars_holder")
		CharacterFamiliars.dispatch_registered_copies(player, {
			aim_dir = params.dir or einfo.dir,
			damage_mul = tonumber(einfo.dmgmul) or 1,
		})
		do
			local ok, EvilEye = pcall(require, "Qing_Remaster_scripts.mimics.Craft_Evil_Eye_holder")
			if ok and EvilEye and EvilEye.notify_player_attack then
				EvilEye.notify_player_attack(player, params.dir or einfo.dir)
			end
		end
	end
	if params.noshock ~= true then 
		if player:GetEffects():HasCollectibleEffect(CollectibleType.COLLECTIBLE_MEGA_MUSH) then
			local q = Isaac.Spawn(1000,61,0,pos,Vector(0,0),player):ToEffect()
			q.Parent = player
		end
		Game():MakeShockwave(pos,0.035,0.025,10) 
	end
	local n_entity = Isaac.GetRoomEntities()
	local tearHitParams = einfo.tearHitParams or player:GetTearHitParams(WeaponType.WEAPON_TEARS,1,auxi.choose(0,1))
	local tearflags = (einfo.tearflags or BitSet128(0,0)) | tearHitParams.TearFlags
	local tearcolor = params.color or einfo.tearcolor or tearHitParams.TearColor
	local dmg = tearHitParams.TearDamage * 5 * (einfo.dmgmul or 1) * (params.dmgrate or 1)
	-- SpriteScale 是幻影 squash/stretch 动画态，只供探针观察；
	-- 命中与派生效果统一使用攻击计划里的显式尺寸倍率。
	local visual_scale_mul = ent.SpriteScale:Length() / math.sqrt(2)
	-- 巧克力豆奶的命中范围随蓄力增长；动画 SpriteScale 仍不参与判定。
	local weapon_range_mul = (params.rangerate or 1) * (einfo.range_mul or 1)
	local impact_scale_mul = weapon_range_mul
	local env = dev_env
	local range_probe = dev_env.get_loaded_probe and dev_env.get_loaded_probe("Qing_Remaster_scripts.debug.anna_attack_range_probe")
	local probe_on = range_probe and range_probe.is_enabled and range_probe.is_enabled()
	local tuning = probe_on and range_probe.get_tuning and range_probe.get_tuning() or nil
	local hit_base_size = tuning and tuning.hit_base_size or 50
	local hit_range_scale = tuning and tuning.hit_range_scale or 1
	local range_factor = math.sqrt(math.max(0, player.TearRange) / 260)
	local range = hit_base_size * weapon_range_mul * math.max(0, 1 + hit_range_scale * (range_factor - 1))
	-- 环只由自身基准、射程和武器倍率决定，不继承角色或幻影的动画 Scale。
	local ring_range_scale = tuning and tuning.ring_range_scale or 1
	local ring_scale_mul = weapon_range_mul * (tuning and tuning.ring_base_scale or 1)
		* math.max(0, 1 + ring_range_scale * (range_factor - 1))
	local weap = einfo.weap or auxi.get_weapon(player)
	local clear_tear = (tearflags & BitSet128(1<<34,0) == BitSet128(1<<34,0)) or auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_LOST_CONTACT)
	local magnet_tear = (tearflags & BitSet128(0,1<<(66-64)) == BitSet128(0,1<<(66-64))) or player:HasTrinket(TrinketType.TRINKET_SUPER_MAGNET)
	local knock = (tearflags & BitSet128(1<<24,0) == BitSet128(1<<24,0))
	if tearflags & BitSet128(1<<6,0) == BitSet128(1<<6,0) then range = range + 15 end
	if tearflags & BitSet128(1<<18,0) == BitSet128(1<<18,0) then range = range + 15 end
	local cnt = 0
	local watch = probe_on and {} or nil
	for u,v in pairs(n_entity) do
		local dist = (v.Position - pos):Length()
		local body = v.Size or 0
		local reached = dist <= range + body
		if watch and v.Type ~= 9 and dist <= range + body + 72 then
			local enemy = auxi.isenemies(v)
			local prop = (not enemy)
				and (not v:HasEntityFlags(EntityFlag.FLAG_FRIENDLY))
				and auxi.check_if_any(item.ignore_type[v.Type], v) ~= true
				and v.HitPoints < 10
			if enemy or prop then
				watch[#watch + 1] = {
					x = v.Position.X, y = v.Position.Y,
					size = body, dist = dist,
					old_hit = dist < range, new_hit = reached,
					kind = enemy and "enemy" or "prop",
				}
			end
		end
		if reached then
			if v.Type == 9 then
				local mul = -1
				if clear_tear then mul = -8 end
				v:AddVelocity((pos - v.Position):Normalized() * (mul))
			elseif auxi.isenemies(v) then 
				v:TakeDamage(dmg,0,EntityRef(player),0)
				Damage_holder.damage_with(player,v,{Luck = player.luck,dmg = dmg,tearflags = tearflags,tearcolor = tearcolor,player = player,Anna = true,}) 
				cnt = cnt + 1
			elseif (not v:HasEntityFlags(EntityFlag.FLAG_FRIENDLY)) and auxi.check_if_any(item.ignore_type[v.Type],v) ~= true and v.HitPoints < 10 then
				for i = 1,4 do v:TakeDamage(2.5,0,EntityRef(player),0) end
				if v.MaxHitPoints > 0 and v.HitPoints > 0 then cnt = cnt + 1 end
			end
		end
	end
	if watch and range_probe.record then
		local visual = params.pos
		local attack = ent:GetData()[item.own_key.."Attack"]
		local form = attack and attack.forms and attack.forms[attack.step or 0]
		range_probe.record({
			pos = {x = pos.X, y = pos.Y},
			visual = visual and visual.X and {x = visual.X, y = visual.Y} or nil,
			range = range,
			tear_range = player.TearRange,
			scale_x = ent.SpriteScale.X, scale_y = ent.SpriteScale.Y,
			visual_scale_mul = visual_scale_mul,
			impact_scale_mul = impact_scale_mul,
			ring_scale_mul = ring_scale_mul,
			tuning = tuning,
			attack_id = form and form.id or nil,
			attack_step = attack and attack.step or nil,
			attack_counter = attack and attack.counter or nil,
			entity_type = ent.Type,
			entity_variant = ent.Variant,
			targets = watch,
		})
	end
	local round = nil
	do
		local ctx = CharRound.holder.PeekFireContext and CharRound.holder.PeekFireContext()
		if ctx and ctx.attack and ctx.attack.active and not ctx.attack.ending then
			round = ctx.attack
		else
			local ed = ent and ent:GetData()
			local tab = ed and ed[item.own_key.."Attack"]
			local pd = player:GetData()
			round = (tab and tab.round_attack) or (pd and pd[item.own_key.."round_attack"])
		end
	end
	if round and round.active and not round.ending then
		attack_holder.EmitDpsSample(round, ent, {
			position = pos,
			reason = "anna2_impact",
			sample_weight = 1,
		})
		if not params.advanced_familiar_copy then
			local dir = params.dir or einfo.dir or Vector(0, 1)
			local snap = item.build_aeon_impact_snapshot(player, dir, einfo, params, weap)
			CharacterAttackCompat.attach_attack_snapshot(round, snap)
			-- Impact may deal area damage with no Fire* member; bind a 1-frame marker so Aeon MEMBER_BOUND can capture.
			local marker = auxi.fire_nil(pos, Vector.Zero, {cooldown = 1})
			if marker then
				CharRound.holder.BindMember(round, marker, {
					role = "primary",
					reason = "anna2_impact_marker",
					direction = dir,
				})
			end
		end
	else
		if not item._anna2_sample_orphan_warned then
			item._anna2_sample_orphan_warned = true
			Isaac.DebugString("[Qing AttackHolder] Anna2 impact sample missing round_attack; EmitSyntheticSample fallback.")
		end
		attack_holder.EmitSyntheticSample(player, {
			family = "tear",
			source_entity = ent,
			position = pos,
			sample_weight = 1,
			reason = "anna2_impact_orphan",
			synthetic_kind = "sample",
		})
	end
	Isaacs_Tear_holder.add_tear(player)
	if tearflags & BitSet128(1<<12,0) == BitSet128(1<<12,0) then Game():BombExplosionEffects(pos,dmg * 0.5,tearflags,tearcolor,player,impact_scale_mul,false,false) end
	if tearflags & BitSet128(1<<61,0) == BitSet128(1<<61,0) then Flat_Stone_holder.attack_wave(pos,{scale = Vector(1,1) * impact_scale_mul,dmg = dmg * 0.1,}) end		--!!
	if tearflags & BitSet128(1<<55,0) == BitSet128(1<<55,0) then Jacob_ladder_holder.fire_laser(pos,{player = player,dmg = dmg * 0.1,range = range * 2,}) end
	if tearflags & BitSet128(1<<39,0) == BitSet128(1<<39,0) then
		local q = Isaac.Spawn(1000,EffectVariant.CRACK_THE_SKY,0,pos,Vector(0,0),player):ToEffect()
		q.CollisionDamage = dmg * 0.75
	end
	if auxi.has_have_coll(player,enums.Items.Assassin_s_Eye) then local q = Item_Assassin_s_Eye.fire_Assassin_tear(player,pos,Vector(0,0),{counter = 3,}) q.Visible = false end
	if auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_DEAD_EYE) then
		if cnt > 0 then	player:AddDeadEyeCharge()
		else for i = 1,3 do player:ClearDeadEyeCharge() end end
	end
	if auxi.has_have_coll(player,enums.Items.Wavering_Eyes) then 
		if cnt > 0 then	Wavering_Eyes.add_waver_eye_charge(player) 
		else Wavering_Eyes.clear_waver_eye_charge(player) end
	end
	if cnt > 0 and tearflags & BitSet128(1<<52,0) == BitSet128(1<<52,0) and params.main then
		local q = item.fire_anna_phantom(player,ent.Position,Vector(0,0),{})
		local d2 = q:GetData()
		d2[item.own_key.."Attack"] = {target = q,counter = 0,step = 0,forms = {[0] = {id = 0.1,},},extra_info = {},}
		attach_round_attack(d2[item.own_key.."Attack"], player, { reason = "anna2_belial", position = ent.Position, emitter = q })
		local ret = item.anna_plan(player,nil,d2[item.own_key.."Attack"],1,{pos = (auxi.get_nearest_enemy(nil,ent.Position) or ent).Position,})
		local tcnt = 0
		for u,v in pairs(ret.forms) do
			tcnt = tcnt + 1
			table.insert(d2[item.own_key.."Attack"].forms,auxi.deepCopy(v))
		end
		d2[item.own_key.."Attack"].total = tcnt + 1
		d2[item.own_key.."Attack"].extra_info[1] = d2[item.own_key.."Attack"].extra_info[1] or {}
		d2[item.own_key.."Attack"].extra_info[1].Belial = true
		d2[item.own_key.."Attack"].extra_info[1].tearflags = BitSet128(1<<2,0)
		d2[item.own_key.."Base"] = {color = Color(1,0,0,0.5,0.5,0,0),}
	end
	if auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_MAW_OF_THE_VOID) or (auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_ATHAME) and auxi.check_rand(player.Luck,30,10,8)) then
		local q = player:SpawnMawOfVoid(35)
		local both = (auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_MAW_OF_THE_VOID) and auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_ATHAME))
		q:GetData()[item.own_key.."MawLaser"] = {}
		if both then q.CollisionDamage = dmg * 0.4 q:GetData()[item.own_key.."MawLaser"].Radius = 150 * impact_scale_mul
		else q.CollisionDamage = dmg * 0.2 q:GetData()[item.own_key.."MawLaser"].Radius = 80 * impact_scale_mul end
		q.Radius = 0
		local t = auxi.fire_nil(pos,Vector(0,0),{cooldown = 35,})
		q.Parent = t
		q.Variant = 1 --t:SetTimeout(-1)
	end
	if weap == 9 or auxi.has_have_coll(player,395) then
		local both = (weap == 9 and auxi.has_have_coll(player,395))
		local techx_opts = attack_holder.CopyFireContext("anna2_attack_techx") or { mode = "untracked", reason = "anna2_attack_techx_orphan" }
		techx_opts.damage_multiplier = both and 1 or 0.5
		local rad = both and (40 * weapon_range_mul + 10) or (20 * weapon_range_mul + 20)
		local t = attack_holder.FireTechXLaser(player, pos, Vector(0,0), rad, techx_opts)
		t.SubType = 2 t.Parent = ent
		t:GetData()[item.own_key.."Reffect"] = {radius = t.Radius,counter = 0,color = auxi.color2table(t:GetSprite().Color),}
		--t.Radius = 0
		t:GetSprite().Color = Color(1,1,1,0)
		t:SetTimeout(45)
	end
	if weap == 3 or auxi.has_have_coll(player,68) then
		local both = (weap == 3 and auxi.has_have_coll(player,68))
		if auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_MONSTROS_LUNG) then 
			auxi.fire_lung_Laser(player,pos,function() return auxi.random_r() end,{angle = 360,dmg = dmg * 0.4,})
		else
			local q2 = auxi.fire_nil(pos,Vector(0,0),{cooldown = 10,})
			local cnt = math.random(2) + 3
			local rnd = math.random(36000)/100
			local tech_opts = attack_holder.CopyFireContext("anna2_attack_tech") or { mode = "untracked", reason = "anna2_attack_tech_orphan" }
			tech_opts.offset_id = 1
			tech_opts.one_hit = true
			for i = 1,cnt do
				local q1 = attack_holder.FireTechLaser(player, pos, auxi.MakeVector(360/cnt * i + rnd), tech_opts) q1.Parent = q2 q1.PositionOffset = Vector(0,0)
			end
		end
	end
	if weap == 14 or auxi.has_have_coll(player,678) then
		local both = (weap == 14 and auxi.has_have_coll(player,678))
		local attack_ctx = attack_holder.CopyFireContext("anna2_fetus") or { mode = "untracked", reason = "anna2_fetus_orphan" }
		local q = auxi.fire_fetus(nil,player,pos,Vector(0,0),true,true,{dmg = dmg * 0.3,tearflags = tearflags, attack_ctx = attack_ctx,})
		local s = q:GetSprite()
		local d = q:GetData()
		s:Load("gfx/mimics/Evil_Intervention/Evil_I_Tear.anm2",true) s:Play("Idle",true)
		--s:Load("gfx/player/anna/_anna_tear.anm2",true) local anim = "Rotate" if dmg < 10 then anim = anim .. "1" elseif dmg < 35 then anim = anim .. "2" else anim = anim .. "3" end s:Play(anim,true)
		q.TearFlags = q.TearFlags | BitSet128(1<<0,0) | BitSet128(1<<1,0)
		d[item.own_key.."effect"] = {Replay = true,name = anim,}
	end
	if weap == 4 or auxi.has_have_coll(player,114) then 
		local both = (weap == 4 and auxi.has_have_coll(player,114))
		if false then --params.Sword then		--einfo.Knife or 
		else
			local Brimmode = item.check_brim_mode(weap,player,tearflags)
			local knifeparams = {
				cooldown = 30,
				Accerate = 1.3,
				player = player,
				Color = tearcolor,
				Explosive = player:GetCollectibleNum(149) + player:GetCollectibleNum(52),
			}
			local cnt = math.random(2) + 2
			if both and params.Knife ~= true then cnt = cnt + math.random(2) + 2
			else knifeparams.remove_color = true knifeparams.cooldown = 15 end
			local rnd = math.random(36000)/100
			for i = 1,cnt do 
				local dir = auxi.MakeVector(360/cnt * i + rnd) * 10
				local q = auxi.fire_knife(pos,dir,dmg * 0.3,nil,knifeparams) 
				if Brimmode > 0 then
					local q3 = item.cast_brim(player,q.Position,-dir,{mode = Brimmode,charge = (einfo.dmgmul or 1),})
					sound_tracker.PlayStackedSound(SoundEffect.SOUND_BLOOD_LASER_LARGE,1,1,false,0,2)
					q3:SetTimeout(knifeparams.cooldown)
					q3.PositionOffset = Vector(0,0)
					--q3.Parent = q
					--q3.DisableFollowParent = false
					q3.Position = q.Position
					q3.TearFlags = q3.TearFlags & (~TearFlags.TEAR_WAIT)
					q3.MaxDistance = 30
					q3.Angle = -dir:GetAngleDegrees()
					q3:GetData()[item.own_key.."LinkBrimstone"] = {pos = pos - dir * 0.2,linker = q,wait = 2,}
					q3.Visible = false
					--q:GetData()["Knife_link_brimstone"] = q3
				end
			end
		end
	end
	if weap == 13 or auxi.has_have_coll(player,579) then 
		local both = (weap == 13 and auxi.has_have_coll(player,579))
		if einfo.Sword or params.Sword then
		else
			local q = Isaac.Spawn(1000,enums.Entities.AnnaHelper,0,ent.Position,Vector(0,0),player)
			local d2 = q:GetData()
			local mul = 1
			if both then mul = 3 end
			d2[item.own_key.."Sword"] = {mul = mul,}
			auxi.copy_sprite(player:GetSprite(),q:GetSprite())
			q.Visible = false
		end
	end
	if (tearflags & BitSet128(1<<62,0) == BitSet128(1<<62,0)) or auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_HAEMOLACRIA) then
		local maxcnt = math.random(math.ceil((player:GetCollectibleNum(CollectibleType.COLLECTIBLE_HAEMOLACRIA) + 1) * math.max(1,(einfo.dmgmul or 1))))
		local tear_opts = attack_holder.CopyFireContext("anna2_haemo") or { mode = "untracked", reason = "anna2_haemo_orphan" }
		tear_opts.no_tracer = true
		for i = 1, maxcnt do 
			local q = attack_holder.FireTear(player, pos, Vector(0,0), tear_opts)
			q.Visible = false
			q.TearFlags = q.TearFlags | BitSet128(1<<62,0)
			q.TearFlags = q.TearFlags & (~(BitSet128(1<<60,0)))
			q.FallingSpeed = 10
			q.FallingAcceleration = 2.6
			q.PositionOffset = Vector(0,0)
			q.Scale = q.Scale * (auxi.random_1() * 1.5 + 0.8)
		end
	end
	if auxi.has_have_coll(player,495) or auxi.has_have_coll(player,616) then
		local both = auxi.has_have_coll(player,495) and auxi.has_have_coll(player,616)
		if auxi.has_have_coll(player,495) and auxi.check_rand(player.Luck,50,10,10) then
			local q = Isaac.Spawn(1000,EffectVariant.BLUE_FLAME,0,pos,Vector(0,0),player):ToEffect()
			q:SetTimeout(60)
			q.LifeSpan = 60
			q.CollisionDamage = dmg * 4 * 0.2
		elseif auxi.has_have_coll(player,616) and ((both and auxi.check_rand(player.Luck,100,10,10)) or auxi.check_rand(player.Luck,50,10,10)) then
			local q = Isaac.Spawn(1000,EffectVariant.RED_CANDLE_FLAME,0,pos,Vector(0,0),player):ToEffect()
			q.GridCollisionClass = EntityGridCollisionClass.GRIDCOLL_NONE
			q.CollisionDamage = dmg * 3 * 0.2
		end
	end
	local grids = auxi.get_near_grid_info(pos,range)
	for u,v in pairs(grids) do
		local grid = grid_entity.get_grid_entity(v.grid,v.idx):get_grid()
		if params.no_grid ~= true then grid:Hurt(1) end
		if tearflags & BitSet128(1<<50,0) == BitSet128(1<<50,0) then
			if auxi.check_rand(player.Luck,50,20,6) then auxi.try_destroy_grid(grid,1) end
		end
		if tearflags & BitSet128(0,1<<(70 - 64)) == BitSet128(0,1<<(70 - 64)) and auxi.check_rand(player.Luck,80,40,4) then
			local succ = auxi.try_destroy_grid(grid,2)
			if succ then delay_buffer.addeffe(function(params) sound_tracker.PlayStackedSound(SoundEffect.SOUND_STONE_IMPACT,math.random(1000)/1000 * 0.2 + 0.9,math.random(1000)/1000 * 0.1 + 0.95,false,0,2) end,{},1) end
		end
	end
	local q = Isaac.Spawn(1000,enums.Entities.AnnaHelper,0,pos,Vector(0,0),player)
	local s2 = q:GetSprite()
	s2:Load("gfx/player/anna/_anna_effect.anm2",true)
	s2:Play("Fade",true)
	s2.Scale = Vector(1.2, 0.8) * ring_scale_mul
	s2.Rotation = params.Rotation or 0
	if tearflags & BitSet128(1<<6,0) == BitSet128(1<<6,0) or tearflags & BitSet128(1<<18,0) == BitSet128(1<<18,0) then
		local dir = auxi.random_r()
		local tab = {dir,-dir,}
		if tearflags & BitSet128(1<<18,0) == BitSet128(1<<18,0) then tab = {dir,-dir,auxi.get_by_rotate(dir,90),auxi.get_by_rotate(dir,-90)} end
		for u,v in pairs(tab) do
			local pos_ = v * range * 0.3 + pos
			local q = Isaac.Spawn(1000,enums.Entities.AnnaHelper,0,pos_,Vector(0,0),player)
			local s2 = q:GetSprite()
			s2:Load("gfx/player/anna/_anna_effect.anm2",true)
			s2:Play("Fade",true)
			s2.Scale = Vector(1.2, 0.8) * ring_scale_mul * 0.5
			s2.Color = tearcolor
		end
	end
	if params.nosound ~= true then sound_tracker.PlayStackedSound(SoundEffect.SOUND_DEMON_HIT,1,1,false,0,2) end
	end)
end

function item.anna_plan(player,dinfo,tab,i,params)
	dinfo = dinfo or {}
	local ret = {forms = {},}
	params = params or {}
	local weap = params.weap or auxi.get_weapon(player)
	
	local dir = params.dir
	local stpos = params.stpos or player.Position
	local pos = params.pos or (stpos + auxi.get_by_rotate(dir,dinfo.dir) * (dinfo.legmul or 1) + (dinfo.leg or Vector(0,0)))
	tab.extra_info[i] = {
		weap = weap,
		tearparams = params.tearparams or player:GetTearHitParams(WeaponType.WEAPON_TEARS,1,auxi.choose(0,1)),
		pos = pos,
	}
	tab.extra_info[i].tearflags = tab.extra_info[i].tearparams.TearFlags | (dinfo.tearflags or BitSet128(0,0)) | (params.tearflags or BitSet128(0,0))
	if tab.extra_info[i].tearflags & BitSet128(1<<7,0) == BitSet128(1<<7,0) then	
		local delta = (pos - stpos):Length()
		local cinfo = auxi.check_lerp(delta,item.coal_info)
		tab.extra_info[i].dmgmul = (tab.extra_info[i].dmgmul or 1) * (1 + cinfo.val)
		tab.extra_info[i].scale = auxi.mul_t(tab.extra_info[i].scale or Vector(1,1),cinfo.scale)
		tab.extra_info[i].range_mul = (tab.extra_info[i].range_mul or 1) * cinfo.scale.X
	end
	if tab.extra_info[i].tearflags & BitSet128(1<<21,0) == BitSet128(1<<21,0) then	
		local delta = (pos - stpos):Length()
		local pinfo = auxi.check_lerp(delta,item.prop_info)
		tab.extra_info[i].dmgmul = (tab.extra_info[i].dmgmul or 1) * (1 + pinfo.val)
		tab.extra_info[i].scale = auxi.mul_t(tab.extra_info[i].scale or Vector(1,1),pinfo.scale)
		tab.extra_info[i].range_mul = (tab.extra_info[i].range_mul or 1) * pinfo.scale.X
	end
	if params.charge and auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_CHOCOLATE_MILK) then
		local chocolate_charge = math.min(2, math.max(params.charge, 0))
		local chocolate_scale = auxi.check_lerp(chocolate_charge, item.choco_info).scale
		tab.extra_info[i].dmgmul = (tab.extra_info[i].dmgmul or 1) * (1 + chocolate_charge * 0.5)
		tab.extra_info[i].range_mul = (tab.extra_info[i].range_mul or 1) * chocolate_scale.X
		tab.extra_info[i].scale = auxi.mul_t(tab.extra_info[i].scale or Vector(1,1), chocolate_scale)
	end
	if weap == 6 then table.insert(ret.forms,{id = 4,iid = i,})
	elseif weap == 5 then table.insert(ret.forms,{id = 6,iid = i,})
	elseif weap == 2 then table.insert(ret.forms,{id = 8,iid = i,})
	elseif weap == 14 then table.insert(ret.forms,{id = 8.1,iid = i,})
	elseif weap == 4 then 
		tab.extra_info[i].mul = 3
		table.insert(ret.forms,{id = 10.1,iid = i,})
		table.insert(ret.forms,{id = 10,iid = i,})
	elseif weap == 13 then table.insert(ret.forms,{id = 12,iid = i,}) table.insert(ret.forms,{id = 1,iid = i,})
	else table.insert(ret.forms,{id = 2,iid = i,}) end
	return ret
end

local SIZE_CACHE_SIGNATURE_KEY = item.own_key.."size_cache_signature"
local SIZE_CACHE_FRAME_KEY = item.own_key.."size_cache_frame"

local function quantize_scale_value(value)
	return math.floor((tonumber(value) or 0) * 32 + 0.5)
end

local function size_cache_signature(player)
	local d = player:GetData()
	local attack = d[item.own_key.."Attack"]
	local info = attack and attack.info
	local extra = attack and attack.einfo
	local scale = info and info.scale or Vector(1, 1)
	local extra_scale = extra and extra.scale or Vector(1, 1)
	local charge = 0
	if auxi.has_have_coll(player, CollectibleType.COLLECTIBLE_CHOCOLATE_MILK) then
		local maximum = auxi.getshotinfo(player, {Extra = true}).mx
		charge = math.min((d[item.own_key.."charge"] or 0) * item.mxdelay2cnt
			/ math.max(1, player.MaxFireDelay) / 100, maximum, 2)
	end
	return table.concat({
		charge,
		quantize_scale_value(scale.X), quantize_scale_value(scale.Y),
		quantize_scale_value(extra_scale.X), quantize_scale_value(extra_scale.Y),
		attack and attack.birth and 1 or 0,
	}, ":")
end

local function request_size_cache(player, force)
	local d = player:GetData()
	local frame = Game():GetFrameCount()
	local signature = size_cache_signature(player)
	if not force and d[SIZE_CACHE_SIGNATURE_KEY] == signature then return end
	-- 玩家更新每游戏帧会运行两次；同帧合并，蓄力变化仍逐帧刷新。
	if not force and d[SIZE_CACHE_FRAME_KEY] == frame then return end
	d[SIZE_CACHE_SIGNATURE_KEY] = signature
	d[SIZE_CACHE_FRAME_KEY] = frame
	unique_holder.request_evaluate_items(player, CacheFlag.CACHE_SIZE)
end

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_PLAYER_UPDATE, params = nil,
Function = function(_,player)
	local room_data = player:GetData()
	if room_data[item.own_key.."room_epoch"] ~= (item._room_epoch or 0) then
		room_data[item.own_key.."room_epoch"] = item._room_epoch or 0
		if item.has_attack_state(player) then item.force_break(player) end
	end
	-- 死亡 / 换角残留：先安全退出攻击，再走正常逻辑
	if item.should_abort_attack(player) then
		item.force_break(player)
	end
	if player:GetPlayerType() == item.entity then
		local d = player:GetData()
		local s = player:GetSprite()
		local gdir = auxi.ggdir(player,true,true,nil,nil,{ignore_canwork = true,real = true,})
		if Game():IsPaused() or not auxi.g_dir_can_work(player) then
		elseif player:IsDead() or (player.IsCoopGhost and player:IsCoopGhost()) then
			-- 死亡中不再开新攻击 / 充能
		elseif gdir:Length() > 0.05 then
			if auxi.check_all_exists(d[item.own_key.."Focus_target"]) ~= true then
				local q = Isaac.Spawn(1000,enums.Entities.AnnaMarks,0,player.Position,Vector(0,0),player)
				q.GridCollisionClass = 3
				local s2 = q:GetSprite()
				s2.Color = Color(1,1,1,0)
				d[item.own_key.."Focus_target"] = q
			end
			d[item.own_key.."charge"] = (d[item.own_key.."charge"] or 0) + 1
			request_size_cache(player, false)
			if auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_ANTI_GRAVITY) then
				d[item.own_key.."anti_counter_Charge_Bar_buff"] = (d[item.own_key.."anti_counter_Charge_Bar_buff"] or 0) + 1
				if d[item.own_key.."anti_counter_Charge_Bar_buff"] >= 100 * player.MaxFireDelay / item.mxdelay2cnt * item.wait_mul then
					if d[item.own_key.."Focus_target"] then
						local fpos = d[item.own_key.."Focus_target"].Position
						local q = item.fire_anna_phantom(player,fpos,Vector(0,0),{color = Color(0,0.85,0.85,0.5,0,0.85,0.85),})
						local d2 = q:GetData() 
						d2[item.own_key.."Attack"] = {target = d[item.own_key.."Focus_target"],counter = 0,step = 0,forms = {[0] = {id = 0.1,},},extra_info = {},wait = true,}
						attach_round_attack(d2[item.own_key.."Attack"], player, { reason = "anna2_antigrav", position = fpos, emitter = q })
						local ret = item.anna_plan(player,nil,d2[item.own_key.."Attack"],1,{pos = fpos,})
						for u,v in pairs(ret.forms) do
							table.insert(d2[item.own_key.."Attack"].forms,auxi.deepCopy(v))
						end
						d2[item.own_key.."Attack"].total = #d2[item.own_key.."Attack"].forms + 1
					end
					d[item.own_key.."anti_counter_Charge_Bar_buff"] = 0
				end
			elseif d[item.own_key.."anti_counter_Charge_Bar_buff"] then d[item.own_key.."anti_counter_Charge_Bar_buff"] = nil end
			if auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_TECH_5) and d[item.own_key.."charge"] % 10 == 5 then Tech_5_holder.work_on_tech_5(player) end
			if auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_TECHNOLOGY_2) then
				local dir = d[item.own_key.."Focus_target"].Position - player.Position
				if dir:Length() > 10 then
					if auxi.check_all_exists(d[item.own_key.."Tech2"]) then
						local q = d[item.own_key.."Tech2"]
						--dir = d[item.own_key.."Focus_target"].Position - q.Position - q.PositionOffset
						q.Position = player.Position q.Velocity = player.Velocity
						q.Angle = dir:GetAngleDegrees()
						--q.PositionOffset = player_offset_holder.GetPlayerOffset(player)
						q.Visible = true
					else
						CharRound.with_untracked("anna2_tech2", function()
							local q = attack_holder.FireTechLaser(player, player.Position, dir, {
								mode = "untracked",
								reason = "anna2_tech2",
								offset_id = 0,
								left_eye = true,
								damage_multiplier = 0.2,
							})
							q.TearFlags = q.TearFlags & (~TearFlags.TEAR_WAIT)
							q.Parent = ent q:SetTimeout(-1)
							--q.PositionOffset = Vector(0,0)
							d[item.own_key.."Tech2"] = q
							q.Visible = false
						end)
					end
				elseif auxi.check_all_exists(d[item.own_key.."Tech2"]) then d[item.own_key.."Tech2"]:Remove() d[item.own_key.."Tech2"] = nil end
			end
		elseif auxi.check_all_exists(d[item.own_key.."Focus_target"]) then	--if auxi.g_dir_can_work(player) then
			local cnt = (d[item.own_key.."charge"] or 0) * item.mxdelay2cnt / player.MaxFireDelay
			local shotinfo = auxi.getshotinfo(player,{Extra = true,})
			local charge = math.min(cnt/100,shotinfo.mx)
			local ctrlid = player.ControllerIndex
			if charge >= shotinfo.lw and not (Input.IsActionTriggered(11,ctrlid) or Input.IsActionPressed(11,ctrlid)) then
				local weapon = auxi.get_weapon(player)
				local multishot_of_player = auxi.get_Anna2_multishots(player,nil,{charge = charge,weapon = weapon,})
				local tcnt = 0
				d[item.own_key.."Attack"] = {
					target = d[item.own_key.."Focus_target"],
					counter = 0,
					step = 0,
					forms = {
						[0] = {id = 0,},
					},
					extra_info = {},
					startpos = player.Position,
					basedata = multishot_of_player,
					total = 1 + #(multishot_of_player.main),
				}
				attach_round_attack(d[item.own_key.."Attack"], player, {
					reason = "anna2_release",
					position = player.Position,
					direction = d[item.own_key.."Focus_target"].Position - player.Position,
					emitter = player,
				})
				local fpos = d[item.own_key.."Focus_target"].Position
				local stpos = d[item.own_key.."Attack"].startpos
				for i = 1,#multishot_of_player.main do
					local weap = weapon
					if player:HasCollectible(258) or (player:HasCollectible(191) and auxi.random_1() > 0.75) then weap = auxi.choose(1,2,3,4,5,6,7,9,13,14,15) end
					local dinfo = multishot_of_player.main[i]
					local ret = item.anna_plan(player,dinfo,d[item.own_key.."Attack"],i,{dir = fpos - stpos,weap = weap,charge = charge,})
					for u,v in pairs(ret.forms) do
						tcnt = tcnt + 1
						d[item.own_key.."Attack"].forms[tcnt] = auxi.deepCopy(v)
					end
				end
				if auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_SOY_MILK) or auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_ALMOND_MILK) then d[item.own_key.."Attack"].counter = 999 end		--跳过前摇
				--d[item.own_key.."Attack"].forms[tcnt].id = auxi.check_if_any(item.shift_id[d[item.own_key.."Attack"].forms[tcnt].id],player) or d[item.own_key.."Attack"].forms[tcnt].id		--最后一击变形
				for u,v in pairs(d[item.own_key.."Attack"].forms) do if v.iid == d[item.own_key.."Attack"].forms[tcnt].iid then v.id = (auxi.check_if_any(item.shift_id[v.id],player) or v.id) end end
				d[item.own_key.."Attack"].total = tcnt + 1
				player_offset_holder.LoadPlayer(player,true)
				d[item.own_key.."gridcollision_succ"] = Attribute_holder.try_hold_attribute(player,"GridCollisionClass",EntityGridCollisionClass.GRIDCOLL_NONE)
				d[item.own_key.."entitycollision_succ"] = Attribute_holder.try_hold_attribute(player,"EntityCollisionClass",EntityCollisionClass.ENTCOLL_NONE)
				if weapon == 8 then
					local q = item.fire_anna_phantom(player,fpos,Vector(0,0))
					local d2 = q:GetData()
					local shared_round = d[item.own_key.."Attack"].round_attack
					d2[item.own_key.."Attack"] = auxi.deepCopy(d[item.own_key.."Attack"])
					restore_round_after_deepcopy(d2[item.own_key.."Attack"], shared_round)
					d[item.own_key.."Attack"] = nil
				end
				for i = 1,#multishot_of_player.phantom do
					local weap = weapon
					local tcnt = 0
					if player:HasCollectible(258) or (player:HasCollectible(191) and auxi.random_1() > 0.75) then weap = auxi.choose(1,2,3,4,5,6,7,9,13,14) end
					local dinfo = multishot_of_player.phantom[i]
					local q = item.fire_anna_phantom(player,player.Position,auxi.get_by_rotate(fpos - stpos,dinfo.dir,((dinfo.legmul or 1) * 30 + 10) * player.ShotSpeed),{})
					local d2 = q:GetData()
					d2[item.own_key.."Attack"] = {target = q,counter = 0,step = 0,forms = {[0] = {id = 0,Slowdown = true,},},extra_info = {},}
					attach_round_attack(d2[item.own_key.."Attack"], player, { reason = "anna2_phantom", position = q.Position, emitter = q })
					d2[item.own_key.."Base"] = {color = dinfo.color,}
					auxi.check_if_any(dinfo,player)
					local ret = item.anna_plan(player,dinfo,d2[item.own_key.."Attack"],i,{dir = fpos - stpos,weap = weap,charge = charge,})
					for u,v in pairs(ret.forms) do
						tcnt = tcnt + 1
						d2[item.own_key.."Attack"].forms[tcnt] = auxi.deepCopy(v)
					end
					d2[item.own_key.."Attack"].total = tcnt + 1
				end
				if auxi.has_have_coll(player,619) then
					for i = 1,3 do if auxi.check_rand(player.Luck,50,25,4) then
						local tcnt = 0
						local weap = auxi.choose(1,2,3,4,5,6,9,13,14)
						local dinfo = {dir = auxi.random_1() * 360,legmul = auxi.random_1(),tearflags = BitSet128(1<<2,0),}
						local q = item.fire_anna_phantom(player,player.Position,auxi.get_by_rotate(fpos - stpos,dinfo.dir,((dinfo.legmul or 1) * 30 + 10) * player.ShotSpeed),{})
						local d2 = q:GetData()
						d2[item.own_key.."Attack"] = {target = q,counter = 0,step = 0,forms = {[0] = {id = 0,},},extra_info = {},ForceWise = true,}
						attach_round_attack(d2[item.own_key.."Attack"], player, { reason = "anna2_eye_of_belial", position = q.Position, emitter = q })
						d2[item.own_key.."Base"] = {color = dinfo.color,}
						auxi.check_if_any(dinfo,player)
						local ret = item.anna_plan(player,dinfo,d2[item.own_key.."Attack"],i,{dir = fpos - stpos,weap = weap,charge = charge,})
						for u,v in pairs(ret.forms) do
							tcnt = tcnt + 1
							d2[item.own_key.."Attack"].forms[tcnt] = auxi.deepCopy(v)
						end
						d2[item.own_key.."Attack"].total = tcnt + 1
					end end
				end
			end
			if auxi.check_all_exists(d[item.own_key.."Focus_target"]) then
				if d[item.own_key.."Focus_target"].Variant == enums.Entities.AnnaMarks then
					if not auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_LUDOVICO_TECHNIQUE) then
						d[item.own_key.."Focus_target"]:GetSprite():Play("Fade",true)
						d[item.own_key.."Focus_target"] = nil
					end
				end
			end
			d[item.own_key.."charge"] = 0
			request_size_cache(player, true)
			if d[item.own_key.."anti_counter_Charge_Bar_buff"] then d[item.own_key.."anti_counter_Charge_Bar_buff"] = nil end
			if auxi.check_all_exists(d[item.own_key.."Tech2"]) then d[item.own_key.."Tech2"]:Remove() d[item.own_key.."Tech2"] = nil end
		end
		for _ = 1,1 do if d[item.own_key.."Attack"] then
			local fminfo = d[item.own_key.."Attack"].forms[d[item.own_key.."Attack"].step or 0] or {}
			local einfo = d[item.own_key.."Attack"].extra_info[fminfo.iid or 1] or {}
			local finfo = item.attack_info[fminfo.id or 0]
			local info = auxi.check_lerp(d[item.own_key.."Attack"].counter or 0,finfo)
			d[item.own_key.."Attack"].info = info
			d[item.own_key.."Attack"].einfo = einfo
			local birth_succ = false
			if auxi.has_have_coll(player,572) then 
				local val = finfo.specialcast or finfo.cast
				local mov = auxi.getmov(player)
				if val and (d[item.own_key.."Attack"].counter or 0) <= 0 and mov:Length() > 0.05 then
					d[item.own_key.."Attack"].birth = d[item.own_key.."Attack"].birth or {}
					if (fminfo.wait or 0) <= 0 then 
						d[item.own_key.."Attack"].birth.counter = (d[item.own_key.."Attack"].birth.counter or 0) + 1
						if d[item.own_key.."Attack"].birth.counter <= item.birth_info.total then fminfo.wait = (fminfo.wait or 0) + 1 end
					end
					birth_succ = true
				end
			end
			if not birth_succ then d[item.own_key.."Attack"].birth = nil player:AddControlsCooldown(math.max(0,3 - player.ControlsCooldown)) end
			--player:AddControlsCooldown(math.max(0,3 - player.ControlsCooldown))
			player:SetMinDamageCooldown(math.max(0,3 - player:GetDamageCooldown()))
			request_size_cache(player, false)
			if d[item.own_key.."Attack"].birth then s.Color = Color(1,1,1,1)
			else s.Color = auxi.MulColor(auxi.table2color(info),d[item.own_key.."Attack"].extra_color or Color(1,1,1,1,1,1,1)) end
			local tgpos = player.Position + player_offset_holder.GetPlayerOffset(player)
			if fminfo.wait then fminfo.wait = fminfo.wait - 1 if fminfo.wait <= 0 then fminfo.wait = nil end item.control_linkers(player,player,{pos = tgpos,}) break end
			if item.hold_knife_impact(d[item.own_key.."Attack"], finfo, 1) then break end
			d[item.own_key.."Attack"].counter = (d[item.own_key.."Attack"].counter or 0) + 1
			if finfo.rport and finfo.rport == d[item.own_key.."Attack"].counter and auxi.check_all_exists(d[item.own_key.."Attack"].port) then
				d[item.own_key.."Attack"].port:GetData()[item.own_key.."AnnaPort"].Fade = true
				d[item.own_key.."Attack"].port = nil
			end
			if finfo.port and finfo.port == d[item.own_key.."Attack"].counter then
				local q = Isaac.Spawn(1000,enums.Entities.AnnaHelper,0,player.Position,Vector(0,0),player)
				local s2 = q:GetSprite()
				s2:Load("gfx/player/anna/_anna_port2.anm2")
				s2:Play("Appear",true)
				q:GetData()[item.own_key.."AnnaPort"] = {
					counter = 0,
					linker = player,
				}
				q.DepthOffset = -20
				s2.Color = Color(1,0,0,1,0.3,0,0)
				d[item.own_key.."Attack"].port = q
			end
			--print(fminfo.id.." "..d[item.own_key.."Attack"].counter)
			item.trigger_finfo(player,player,finfo,einfo,{counter = d[item.own_key.."Attack"].counter,pos = tgpos,main = true,})
			if d[item.own_key.."ENTITY_FLAG_NO_DAMAGE_BLINK"] == nil then d[item.own_key.."ENTITY_FLAG_NO_DAMAGE_BLINK"] = Attribute_holder.try_hold_attribute(player,"ENTITY_FLAG_NO_DAMAGE_BLINK",true,Attribute_holder.descriptors.entity_flag(EntityFlag.FLAG_NO_DAMAGE_BLINK)) end
			if d[item.own_key.."Attack"].counter > finfo.total then
				d[item.own_key.."Attack"].extra_color = nil
				if einfo.tearflags & BitSet128(1<<38,0) == BitSet128(1<<38,0) and finfo.init ~= true then
					d[item.own_key.."Attack"].continue_counter = (d[item.own_key.."Attack"].continue_counter or math.max(1,player:GetCollectibleNum(CollectibleType.COLLECTIBLE_CONTINUUM)))
					if d[item.own_key.."Attack"].continue_counter > 0 then
						local gdir = auxi.ggdir(player,true,true,nil,nil,{ignore_canwork = true,ignore_firedirection = true,})
						if gdir:Length() > 0.05 then 
							d[item.own_key.."Attack"].step = (d[item.own_key.."Attack"].step or 0) - 1
							d[item.own_key.."Attack"].continue_counter = d[item.own_key.."Attack"].continue_counter - 1
							d[item.own_key.."Attack"].extra_color = Color(0.5,0.35,0.4,1,0.5,0.35,0.4)
							local q = Isaac.Spawn(1000,enums.Entities.AnnaHelper,0,player.Position,Vector(0,0),player)
							local s2 = q:GetSprite()
							s2:Load("gfx/effects/anna/anna_continum.anm2",true)
							s2:Play("Fade",true)
							s2.Scale = Vector(0.5,1)
							local q = Isaac.Spawn(1000,enums.Entities.AnnaHelper,0,player.Position,Vector(0,0),player)
							local s2 = q:GetSprite()
							s2:Load("gfx/effects/anna/anna_continum.anm2",true)
							s2:Play("Fade",true)
							s2.Scale = Vector(0.5,-1)
							s2.Color = Color(1,1,1,0.3)
							fminfo.wait = 30		--!!
						end
					end
				end
				local nxfminfo = d[item.own_key.."Attack"].forms[(d[item.own_key.."Attack"].step or 0) + 1]
				while(nxfminfo and item.attack_info[nxfminfo.id or 0].Step_forward) do
					d[item.own_key.."Attack"].step = (d[item.own_key.."Attack"].step or 0) + 1
					nxfminfo = d[item.own_key.."Attack"].forms[(d[item.own_key.."Attack"].step or 0) + 1]
				end
				if nxfminfo then
					if nxfminfo.iid ~= fminfo.iid then
						local nxeinfo = d[item.own_key.."Attack"].extra_info[nxfminfo.iid or -1]
						if nxeinfo and nxeinfo.pos then
							Game():MakeShockwave(player.Position + player_offset_holder.GetPlayerOffset(player),0.035,0.025,10) 
							local delta = nxeinfo.pos - player.Position
							player.Position = nxeinfo.pos
							--l local n_entity = Isaac.GetRoomEntities() for u,v in pairs(n_entity) do if v.Type == 3 then print(v.Variant.." "..v:ToFamiliar().OrbitLayer) end end
							-- 只携带本玩家且仍由原版管理的环绕宝宝。蓝图、My Emblem、国王宝宝等
							-- 已由 Familiar_Control_Selector 接管的实体拥有自己的空间语义，禁止一起平移。
							for _, ent in pairs(Isaac.GetRoomEntities()) do
								local fam = ent:ToFamiliar()
								if fam and fam.OrbitLayer >= 0 then
									local owner = fam.Player or auxi.check_spawner_player(fam)
									if owner and auxi.check_for_the_same(owner, player)
									and Familiar_Control_Selector.get_owner(fam) == Familiar_Control_Selector.VANILLA then
										fam.Position = fam.Position + delta
									end
								end
							end
						end
					end
				end
				player.Velocity = Vector(0,0)
				d[item.own_key.."Attack"].counter = 0
				d[item.own_key.."Attack"].step = (d[item.own_key.."Attack"].step or 0) + 1
				if auxi.check_all_exists(d[item.own_key.."Attack"].port) then
					d[item.own_key.."Attack"].port:GetData()[item.own_key.."AnnaPort"].Fade = true
					d[item.own_key.."Attack"].port = nil
				end
				if d[item.own_key.."Attack"].basedata.phantom.mult and d[item.own_key.."Attack"].Phantom_mult == nil then
					d[item.own_key.."Attack"].Phantom_mult = {}
					local mcnt = d[item.own_key.."Attack"].basedata.phantom.mult
					for i = 1,mcnt do
						local tgpos = (mcnt - i + 0.5)/mcnt * (player.Position - d[item.own_key.."Attack"].startpos) + d[item.own_key.."Attack"].startpos
						local q = item.fire_anna_phantom(player,tgpos,Vector(0,0),{})		--!!
						local d2 = q:GetData()
						local shared_round = d[item.own_key.."Attack"].round_attack
						d2[item.own_key.."Attack"] = auxi.deepCopy(d[item.own_key.."Attack"])
						restore_round_after_deepcopy(d2[item.own_key.."Attack"], shared_round, true)
						--d2[item.own_key.."Attack"].OneStep = 1
						d2[item.own_key.."Attack"].Hide = i * 2
						d2[item.own_key.."Attack"].NoPos = true
						q.Visible = false
					end
				end
				if (d[item.own_key.."Attack"].step >= d[item.own_key.."Attack"].total) then 
					release_dive_round(d[item.own_key.."Attack"], player)
					d[item.own_key.."Attack"] = nil 
					local desc = Game():GetLevel():GetCurrentRoomDesc() if desc.Data.Type == 16 then player.Position = Game():GetRoom():FindFreeTilePosition(player.Position,20) end
					request_size_cache(player, true)
					player:SetMinDamageCooldown(math.max(0,15 - player:GetDamageCooldown()))
					if d[item.own_key.."ENTITY_FLAG_NO_DAMAGE_BLINK"] then Attribute_holder.try_rewind_attribute(player,"ENTITY_FLAG_NO_DAMAGE_BLINK",d[item.own_key.."ENTITY_FLAG_NO_DAMAGE_BLINK"],Attribute_holder.descriptors.entity_flag(EntityFlag.FLAG_NO_DAMAGE_BLINK)) d[item.own_key.."ENTITY_FLAG_NO_DAMAGE_BLINK"] = nil end
				end
			end
		else
			if d[item.own_key.."gridcollision_succ"] then Attribute_holder.try_rewind_attribute(player,"GridCollisionClass",d[item.own_key.."gridcollision_succ"]) d[item.own_key.."gridcollision_succ"] = nil end
			if d[item.own_key.."entitycollision_succ"] then Attribute_holder.try_rewind_attribute(player,"EntityCollisionClass",d[item.own_key.."entitycollision_succ"]) d[item.own_key.."entitycollision_succ"] = nil end
			if d[item.own_key.."ENTITY_FLAG_NO_DAMAGE_BLINK"] then Attribute_holder.try_rewind_attribute(player,"ENTITY_FLAG_NO_DAMAGE_BLINK",d[item.own_key.."ENTITY_FLAG_NO_DAMAGE_BLINK"],Attribute_holder.descriptors.entity_flag(EntityFlag.FLAG_NO_DAMAGE_BLINK)) d[item.own_key.."ENTITY_FLAG_NO_DAMAGE_BLINK"] = nil end
			player_offset_holder.LoadPlayer(player, nil)
			s.Color = Color(1,1,1,1)
			item.release_launch(player,player)
		end end
	end
end,
})

function item.force_break(player)
	if not player then return end
	local d = player:GetData()
	local s = player:GetSprite()
	local attack = d[item.own_key.."Attack"]
	if attack and auxi.check_all_exists(attack.port) then
		local port_data = attack.port:GetData()
		port_data[item.own_key.."AnnaPort"] = port_data[item.own_key.."AnnaPort"] or {}
		port_data[item.own_key.."AnnaPort"].Fade = true
	end
	release_dive_round(attack, player)
	d[item.own_key.."Attack"] = nil
	if d[item.own_key.."gridcollision_succ"] then
		Attribute_holder.try_rewind_attribute(player, "GridCollisionClass", d[item.own_key.."gridcollision_succ"])
		d[item.own_key.."gridcollision_succ"] = nil
	end
	if d[item.own_key.."entitycollision_succ"] then
		Attribute_holder.try_rewind_attribute(player, "EntityCollisionClass", d[item.own_key.."entitycollision_succ"])
		d[item.own_key.."entitycollision_succ"] = nil
	end
	if d[item.own_key.."ENTITY_FLAG_NO_DAMAGE_BLINK"] then
		Attribute_holder.try_rewind_attribute(player, "ENTITY_FLAG_NO_DAMAGE_BLINK", d[item.own_key.."ENTITY_FLAG_NO_DAMAGE_BLINK"], {
			toget = function(ent) return ent:HasEntityFlags(EntityFlag.FLAG_NO_DAMAGE_BLINK) end,
			tochange = function(ent, value)
				if value ~= true then ent:ClearEntityFlags(EntityFlag.FLAG_NO_DAMAGE_BLINK)
				else ent:AddEntityFlags(EntityFlag.FLAG_NO_DAMAGE_BLINK) end
			end,
		})
		d[item.own_key.."ENTITY_FLAG_NO_DAMAGE_BLINK"] = nil
	end
	-- 关掉攻击用的贴图代理，恢复可见皮肤
	player_offset_holder.LoadPlayer(player, nil)
	if auxi.check_all_exists(d[item.own_key.."Tech2"]) then
		d[item.own_key.."Tech2"]:Remove()
		d[item.own_key.."Tech2"] = nil
	end
	s.Color = Color(1, 1, 1, 1)
	player.SpriteScale = Vector(1, 1)
	request_size_cache(player, true)
	item.release_launch(player, player)
end

function item.has_attack_state(player)
	local d = player:GetData()
	return d[item.own_key.."Attack"]
		or d[item.own_key.."gridcollision_succ"]
		or d[item.own_key.."entitycollision_succ"]
		or d[item.own_key.."ENTITY_FLAG_NO_DAMAGE_BLINK"]
end

function item.should_abort_attack(player)
	if not item.has_attack_state(player) then return false end
	if player:GetPlayerType() ~= item.entity then return true end
	if player:IsDead() then return true end
	if player.IsCoopGhost and player:IsCoopGhost() then return true end
	return false
end

table.insert(item.myToCall, #item.myToCall + 1, {CallBack = enums.Callbacks.POST_PLAYER_SHIFT, params = nil,
Function = function(_, player, old_tp)
	-- 从里 Anna 切走，或残留攻击态时强制收束（皮肤/碰撞）
	if old_tp == item.entity or item.has_attack_state(player) then
		item.force_break(player)
	end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_NEW_ROOM, params = nil,
Function = function(_)
	item._room_epoch = (item._room_epoch or 0) + 1
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_EFFECT_INIT, params = nil,
Function = function(_,ent)
	if ent.Variant == 30 or ent.Variant == 153 then
		local player = CharacterAttackCompat.resolve_entity_player(ent, auxi.check_spawner_player(ent))
		if not player then return end
		if player:GetPlayerType() == item.entity and auxi.check_for_the_same(ent.SpawnerEntity,player) then
			local d2 = player:GetData()
			d2[item.own_key.."Focus_target"] = ent
		end
	end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_EFFECT_UPDATE, params = enums.Entities.AnnaHelper,
Function = function(_,ent)
	local s = ent:GetSprite()
	local d = ent:GetData()
	if s:IsPlaying("Fade") or s:IsFinished("Fade") then 
		ent.Velocity = ent.Velocity * 0.5
		if s:IsFinished("Fade") then ent:Remove() return end
	else
		local player = auxi.check_spawner_player(ent)
		if d[item.own_key.."AnnaPort"] then
			local tg = d[item.own_key.."AnnaPort"].linker
			if player then s.Offset = player_offset_holder.GetPlayerOffset(player) + Vector(0,5) * player.SpriteScale.Y end
			s.Scale = auxi.mul_t(player.SpriteScale,Vector(1.2,1.2))
			ent.Position = player.Position
			ent.Velocity = player.Velocity
			ent.DepthOffset = -20
			if ent.FrameCount > 30 or auxi.check_all_exists(tg) ~= true or d[item.own_key.."AnnaPort"].Fade then s:Play("Fade",true) end
		end
		for _ = 1,1 do if d[item.own_key.."AnnaKnife"] then
			local tg = d[item.own_key.."AnnaKnife"].linker
			ent.DepthOffset = 5
			if d[item.own_key.."Cast"] then
				local cast = d[item.own_key.."Cast"]
				if cast.locked then
					local target = cast.target
					if target and auxi.check_all_exists(target) and auxi.isenemies(target) and not target:IsDead() then
						cast.last_target_pos = target.Position + target.Velocity * 2
					end
					cast.tgpos = cast.last_target_pos or cast.tgpos
				end
				local dposoffset = (ent.PositionOffset - Vector(0,-16)) * 0.2 * math.min(1.5,player.ShotSpeed)
				local rvel = ent.Velocity - dposoffset
				d[item.own_key.."Cast"].posoffset = d[item.own_key.."Cast"].posoffset or ent.PositionOffset.Y
				if math.abs(d[item.own_key.."Cast"].posoffset) < 0.0001 then d[item.own_key.."Cast"].posoffset = 0.001 end
				local prate = auxi.sigmod(ent.PositionOffset.Y/d[item.own_key.."Cast"].posoffset)
				ent.PositionOffset = ent.PositionOffset - dposoffset
				d[item.own_key.."Cast"].tgpos = d[item.own_key.."Cast"].tgpos or auxi.find_target_on_dir(ent.Position,d[item.own_key.."Cast"].dir,nil,{leg = player.TearRange * 0.5,leg2 = 0.1 * player.TearRange,}).pos
				d[item.own_key.."Cast"].counter = (d[item.own_key.."Cast"].counter or 0) + 1
				local dir = d[item.own_key.."Cast"].tgpos - ent.Position
				local checkrange = 100
				if not cast.locked and dir:Length() < checkrange then
					local tg = auxi.get_nearest_enemy(nil,d[item.own_key.."Cast"].tgpos) 
					if auxi.check_all_exists(tg) and (tg.Position - ent.Position):Length() < checkrange then 
						local tgpos = tg.Position + tg.Velocity * 2
						if (d[item.own_key.."Cast"].tgpos - tgpos):Length() < checkrange then d[item.own_key.."Cast"].tgpos = tgpos end
					end
					dir = d[item.own_key.."Cast"].tgpos - ent.Position
				end
				ent.Velocity = dir * 0.2 * math.min(1.5,player.ShotSpeed) * auxi.check_lerp(ent.FrameCount,item.knife_speed_rate).val
				if dir:Length() < 20 and math.abs(ent.PositionOffset.Y + 16) < 5 then 
					ent.PositionOffset = Vector(0,-16)
					ent.Velocity = Vector(0,0)
					ent.Position = d[item.own_key.."Cast"].tgpos
					d[item.own_key.."Cast"] = nil 
					d[item.own_key.."Trigger"] = {} 
					s:Play("Cut",true)
					--local q = auxi.fire_knife(ent.Position - ent.Velocity:Normalized() * 10 * player.ShotSpeed,Vector(0,0),player.Damage * 0.5,nil,{player = player,}) 
					--local s = q:GetSprite() s:Load("gfx/effects/nil_effect.anm2",true) s:Play("Idle",true) 
					break 
				end
				if d[item.own_key.."Cast"].counter > 60 then d[item.own_key.."AnnaKnife"].Fade = true end
				s.Rotation = rvel:GetAngleDegrees() - 90
				s.Rotation = auxi.checkrounded(rvel:GetAngleDegrees() - 90,0,prate,1 - prate,360)
			end
			if auxi.check_all_exists(tg) ~= true or d[item.own_key.."AnnaKnife"].Fade then s:Play("Fade",true) end
		end end
		if d[item.own_key.."Trigger"] then
			ent.Velocity = Vector(0,0)
			d[item.own_key.."Trigger"].counter = (d[item.own_key.."Trigger"].counter or 0) + 1
			s.Rotation = 0
			if s:IsFinished("Cut") then 
				s:Play("Fade",true) 
				item.anna_attack(player,ent,ent.Position,nil,{noshock = true,dmgrate = 0.5,rangerate = 0.5,Knife = true,})
			end
			if d[item.own_key.."Trigger"].counter > 20 then s:Play("Fade",true) end
		end
		for i = 1,1 do if d[item.own_key.."Sword"] then
			d[item.own_key.."Sword"].counter = (d[item.own_key.."Sword"].counter or 0) + 1
			if d[item.own_key.."Sword"].counter == 1 then 
				ent.Visible = true
				d[item.own_key.."Sword"].mul = (d[item.own_key.."Sword"].mul or 3)
				if d[item.own_key.."Sword"].mul <= 0 then ent:Remove() return end
				if auxi.check_all_exists(d[item.own_key.."Sword"].tg) then 
				else d[item.own_key.."Sword"].tg = auxi.get_nearest_enemy(nil,ent.Position + ent.PositionOffset) end
				local tgpos = ent.Position
				local sz = 20
				if auxi.check_all_exists(d[item.own_key.."Sword"].tg) then 
					tgpos = d[item.own_key.."Sword"].tg.Position
					sz = d[item.own_key.."Sword"].tg.Size
				end
				tgpos = d[item.own_key.."Sword"].rdpos or tgpos
				local Vrnd = auxi.random_r() * auxi.random_1() * sz
				local dir = auxi.random_r()
				if d[item.own_key.."Sword"].recorddir then dir = d[item.own_key.."Sword"].recorddir[d[item.own_key.."Sword"].mul] or dir end
				d[item.own_key.."Sword"].stpos = tgpos + Vrnd - dir * sz * player.ShotSpeed * 10
				d[item.own_key.."Sword"].tgpos = tgpos
				d[item.own_key.."Sword"].leg = sz * player.ShotSpeed * 10
				d[item.own_key.."Sword"].edpos = d[item.own_key.."Sword"].stpos + dir * sz * player.ShotSpeed * 10
				d[item.own_key.."Sword"].dir = dir
			end
			local info = auxi.check_lerp(d[item.own_key.."Sword"].counter,item.Sword_info)
			s.Color = auxi.MulColor(auxi.table2color(info),d[item.own_key.."Sword"].basecolor or Color(1,1,1,0.5,-1,-1,-1))
			local realpos = d[item.own_key.."Sword"].stpos * (1 - info.val) + d[item.own_key.."Sword"].edpos * info.val
			if d[item.own_key.."Sword"].Scythe then realpos = (d[item.own_key.."Sword"].stpos * (1 - info.val) + d[item.own_key.."Sword"].edpos * info.val) * 0.5 + (d[item.own_key.."Sword"].tgpos - d[item.own_key.."Sword"].dir * d[item.own_key.."Sword"].leg * 0.2) * 0.5 end
			ent.PositionOffset = realpos - ent.Position
			s.Rotation = d[item.own_key.."Sword"].dir:GetAngleDegrees() + 90
			if d[item.own_key.."Sword"].Scythe then 
				if auxi.check_all_exists(d[item.own_key.."Sword"].Scythe_linker) then else 
					local q = Isaac.Spawn(1000,enums.Entities.AnnaHelper,0,Vector(200,200),Vector(0,0),nil) local s = q:GetSprite() s:Load("gfx/effects/anna/anna_scythe.anm2",true) s:Play("Rotate6",true)
					q:GetData()[item.own_key.."Scythe"] = {linker = ent,}
					d[item.own_key.."Sword"].Scythe_linker = q
				end
				local q = d[item.own_key.."Sword"].Scythe_linker local s2 = q:GetSprite()
				local sinfo = auxi.check_lerp(info.val,item.Scythe_info)
				s2.Rotation = s.Rotation + sinfo.val
				s2.Color = auxi.MulColor(s.Color,Color(1,1,1,0.75,1,1,1)) s2.Scale = s.Scale q.Position = ent.Position q.DepthOffset = ent.DepthOffset - 5
				q.PositionOffset = ent.PositionOffset + auxi.get_by_rotate(d[item.own_key.."Sword"].dir,sinfo.val,60 * s2.Scale.X)
			end
			if (d[item.own_key.."Sword"].brimmode or 0) > 0 then
				if d[item.own_key.."Sword"].counter == 1 and auxi.check_all_exists(d[item.own_key.."Sword"].link_brim) then 
					d[item.own_key.."Sword"].link_brim:SetTimeout(1)
					d[item.own_key.."Sword"].link_brim = nil 
				end
				if auxi.check_all_exists(d[item.own_key.."Sword"].link_brim) ~= true then
					CharRound.with_untracked("anna2_sword_brim", function()
						local q = item.cast_brim(player,ent.Position + ent.PositionOffset,-d[item.own_key.."Sword"].dir,{mode = d[item.own_key.."Sword"].brimmode,charge = 1,})
						sound_tracker.PlayStackedSound(SoundEffect.SOUND_BLOOD_LASER_LARGE,1,1,false,0,2)
						q:SetTimeout(10)
						d[item.own_key.."Sword"].link_brim = q
					end)
				end
				local q = d[item.own_key.."Sword"].link_brim
				q.PositionOffset = Vector(0,0)
				q.Position = ent.Position + ent.PositionOffset
			end
			if d[item.own_key.."Sword"].counter == item.Sword_info.cut then
				if auxi.check_all_exists(d[item.own_key.."Sword"].tg) then 
					local tg = d[item.own_key.."Sword"].tg
					item.anna_attack(player,ent,tg.Position,nil,{noshock = true,dmgrate = 0.3,rangerate = 0.5,nosound = true,Rotation = d[item.own_key.."Sword"].dir:GetAngleDegrees() + 90,Sword = true,})
					sound_tracker.PlayStackedSound(SoundEffect.SOUND_TOOTH_AND_NAIL,1,1,false,0,2)
				end
			end
			do
				local dbg = save.ModConfigSettings and save.ModConfigSettings.QingRemasterOptions and save.ModConfigSettings.QingRemasterOptions.Debug
				local trigger = (dbg and tonumber(dbg.AnnaTorsionFrame)) or item.Sword_info.torsion or item.Sword_info.total
				if d[item.own_key.."Sword"].counter == trigger then
				local peak = (dbg and tonumber(dbg.AnnaTorsionPeak)) or 0.1
				local stretch_ratio = (dbg and tonumber(dbg.AnnaTorsionStretchRatio)) or 0.7
				local slide_ang = (dbg and tonumber(dbg.AnnaTorsionSlideAng)) or 28
				local gap = (dbg and tonumber(dbg.AnnaTorsionGap)) or 0.0002
				local soft = (dbg and tonumber(dbg.AnnaTorsionSoft)) or 0.045
				local band_px = (dbg and tonumber(dbg.AnnaTorsionBandPx)) or 52
				local total = (dbg and tonumber(dbg.AnnaTorsionTotal)) or 14
				local hold = (dbg and tonumber(dbg.AnnaTorsionHold)) or 2
				if d[item.own_key.."Sword"].Scythe then
					-- 镰刀暂用经典横扫线段；参数与普通斩共用 Debug
					local pos = d[item.own_key.."Sword"].tgpos
					local dir = auxi.get_by_rotate(d[item.own_key.."Sword"].dir,90)
					local leg = d[item.own_key.."Sword"].leg
					local from = pos - dir * leg
					local to = pos + dir * leg
					Shader_holder.Add_torsion({
						from = from,
						to = to,
						world_space = true,
						peak = peak,
						stretch_ratio = stretch_ratio,
						gap = gap,
						soft = soft,
						band_px = band_px,
						slide_ang_deg = slide_ang,
						total = total,
						hold = hold,
						P3A = -1,
						force = true,
					})
					local c1 = Color(1,1,1,1)
					Seeker_s_Eye.Seeker_link(player,from,to,nil,nil,{NoS2 = true,c1 = c1,})
				else
					Shader_holder.Add_torsion({
						from = d[item.own_key.."Sword"].stpos,
						to = d[item.own_key.."Sword"].edpos,
						world_space = true,
						peak = peak,
						stretch_ratio = stretch_ratio,
						gap = gap,
						soft = soft,
						band_px = band_px,
						slide_ang_deg = slide_ang,
						total = total,
						hold = hold,
						P3A = -1,
						force = true,
					})
					local c1 = Color(1,1,1,1,1,1,1)
					Seeker_s_Eye.Seeker_link(player,d[item.own_key.."Sword"].stpos,d[item.own_key.."Sword"].edpos,nil,nil,{NoS2 = true,c1 = c1,})
				end
				end
			end
			if d[item.own_key.."Sword"].counter >= item.Sword_info.total then 
				d[item.own_key.."Sword"].counter = 0 d[item.own_key.."Sword"].mul = (d[item.own_key.."Sword"].mul or 0) - 1 
			end
		end end
		if d[item.own_key.."Scythe"] then if auxi.check_all_exists(d[item.own_key.."Scythe"].linker) then else ent:Remove() return end end
		if d[item.own_key.."Godhead"] then
			d[item.own_key.."Godhead"].Update = (d[item.own_key.."Godhead"].Update or 0) - 1
			if d[item.own_key.."Godhead"].Update < 0 then s:Play("Fade",true) end
		end
	end
end,
})

table.insert(item.ToCall,#item.ToCall + 1,{CallBack = ModCallbacks.MC_POST_EFFECT_UPDATE, params = enums.Entities.AnnaMarks,
Function = function(_,ent)
	local s = ent:GetSprite()
	local d = ent:GetData()
	local player = CharacterAttackCompat.resolve_entity_player(ent, auxi.check_spawner_player(ent))
	if not player then return end
	if s:IsPlaying("Fade") or s:IsFinished("Fade") then 
		ent.Velocity = ent.Velocity * 0.5
		if s:IsFinished("Fade") then ent:Remove() return end
	else
		s.Color = auxi.AddColor(s.Color,Color(1,1,1,1),0.8,0.2)
		local tgscale = Vector(1,1)
		local tearHitParams = player:GetTearHitParams(WeaponType.WEAPON_TEARS,1,auxi.choose(0,1))
		if tearHitParams.TearFlags & BitSet128(1<<7,0) == BitSet128(1<<7,0) then
			local delta = (player.Position - ent.Position):Length()
			local cinfo = auxi.check_lerp(delta,item.coal_info)
			tgscale = auxi.mul_t(tgscale,cinfo.scale)
		end
		if tearHitParams.TearFlags & BitSet128(1<<21,0) == BitSet128(1<<21,0) then 
			local delta = (player.Position - ent.Position):Length()
			local pinfo = auxi.check_lerp(delta,item.prop_info)
			tgscale = auxi.mul_t(tgscale,pinfo.scale)
		end
		ent.SpriteScale = ent.SpriteScale * 0.8 + tgscale * 0.2
		if player:GetPlayerType() == item.entity then
			local d2 = player:GetData()
			if auxi.check_for_the_same(d2[item.own_key.."Focus_target"],ent) ~= true then s:Play("Fade") return end
			local gdir = auxi.ggdir(player,true,ModConfig.ModConfigSettings.mouseSupport1,ModConfig.ModConfigSettings.mouseSupport2,ent.Position) * player.ShotSpeed * 15
			local ondir = gdir
			local otherdir = Vector(0,0)
			local ctrlidx = player.ControllerIndex
			if auxi.check_bottom_down(341,ctrlidx) then
				d2[item.own_key.."Focus_target"] = nil
				s:Play("Fade")
				return
			end
			if tearHitParams.TearFlags & BitSet128(1<<16,0) == BitSet128(1<<16,0) then 
				local dir = ent.Position - player.Position
				local range = math.sqrt(player.TearRange) * 5 + 40
				local rate = dir:Length()/range
				local info = auxi.check_lerp(rate,item.planet_info)
				ondir = ondir * (1 - info.val)
				otherdir = otherdir + auxi.get_by_rotate(dir,90,gdir:Length()) * info.val
				if rate > 1 then otherdir = otherdir + dir * (1 - rate) * 0.2 end
			end
			if tearHitParams.TearFlags & BitSet128(1<<8,0) == BitSet128(1<<8,0) then 
				local dir = ent.Position - player.Position
				local range = math.sqrt(player.TearRange) * 5 + 40
				local rate = dir:Length()/range
				local info = auxi.check_lerp(ent.FrameCount,item.mirror_info)
				ondir = ondir * info.val
			end
			ent.Velocity = ondir + otherdir
		end
	end
end,
})

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_EVALUATE_CACHE, params = nil,
Function = function(_,player,cacheFlag)
	if player:GetPlayerType() == item.entity or player:GetSprite():GetFilename() == "gfx/characters/reloader/Anna2.anm2" then
		if cacheFlag == CacheFlag.CACHE_FLYING then player.CanFly = true end
	end
	if player:GetPlayerType() == item.entity then
		if cacheFlag == CacheFlag.CACHE_SPEED then
			player.MoveSpeed = player.MoveSpeed + 0.05
		end
		if cacheFlag == CacheFlag.CACHE_DAMAGE then
			player.Damage = player.Damage + 0.35 * auxi.get_damage_multiplier(player)
		end
		if cacheFlag == CacheFlag.CACHE_RANGE then
			player.TearRange = player.TearRange + 2 * 40
		end
		local d = player:GetData()
		if cacheFlag == CacheFlag.CACHE_SIZE then
			if auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_CHOCOLATE_MILK) then
				local charge_ticks = d[item.own_key.."charge"] or 0
				local cnt = charge_ticks * item.mxdelay2cnt / player.MaxFireDelay
				local shotinfo = auxi.getshotinfo(player,{Extra = true,})
				local charge = math.min(cnt/100,shotinfo.mx)
				if cnt > 0 then
					-- 前 5 个游戏帧从正常体型接入蓄力尺寸，之后继续逐帧增长。
					local progress = math.min(1, charge_ticks / 10)
					local eased = progress * progress * (3 - 2 * progress)
					local target = auxi.check_lerp(charge,item.choco_info).scale
					local size = 1 + (target.X - 1) * eased
					player.SpriteScale = auxi.mul_t(player.SpriteScale,Vector(size,size))
				end
			end
			d[item.own_key.."Record"] = d[item.own_key.."Record"] or {}
			d[item.own_key.."Record"].BaseScale = auxi.ProtectVector(player.SpriteScale)
			if d[item.own_key.."Attack"] and d[item.own_key.."Attack"].info then
				local s = player:GetSprite()
				local info = d[item.own_key.."Attack"].info
				local einfo = d[item.own_key.."Attack"].einfo or {}
				local iscale = info.scale
				if d[item.own_key.."Attack"].birth then iscale = Vector(1,1) end
				player.SpriteScale = auxi.mul_t(auxi.mul_t(player.SpriteScale,iscale),einfo.scale or Vector(1,1))
			end
		end
	end
end,
})

table.insert(item.pre_ToCall,#item.pre_ToCall + 1,{CallBack = ModCallbacks.MC_ENTITY_TAKE_DMG, params = EntityType.ENTITY_PLAYER,
Function = function(_,ent, amt, flag, source, cooldown)
	local player = ent:ToPlayer()
	if player and player:GetPlayerType() == item.entity then
		if source and source.Entity then
			local d = source.Entity:GetData()
			if d[item.own_key.."safe"] then return false end
		end
	end
end,
})

table.insert(item.post_ToCall,#item.post_ToCall + 1,{CallBack = ModCallbacks.MC_ENTITY_TAKE_DMG, params = EntityType.ENTITY_PLAYER,
Function = function(_,ent, amt, flag, source, cooldown)
	local player = ent:ToPlayer()
	if player and player:GetPlayerType() == item.entity then
		local d = player:GetData()
		if auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_CURSED_EYE) and not auxi.has_have_coll(player,CollectibleType.COLLECTIBLE_BLACK_CANDLE) then
			local cnt = (d[item.own_key.."charge"] or 0)
			local shotinfo = auxi.getshotinfo(player,{Extra = true,})
			local charge = math.min(cnt/100,shotinfo.mx)
			if cnt > 2 and charge >= shotinfo.lw then
				player:AnimateTeleport(true)
				player:UseActiveItem(CollectibleType.COLLECTIBLE_TELEPORT,false,true,false,false)
			end
		end
	end
end,
})

table.insert(item.myToCall,#item.myToCall + 1,{CallBack = enums.Callbacks.PRE_DESCRIPT_ITEM, params = nil,
Function = function(_,player,tp,id,value)
	if player:GetPlayerType() == item.entity then
		local ret = nil
		local language = Options.Language
		local infos = (item.Special_Des[language] or {})[tp]
		if infos == nil then return end
		local info = infos[id]
		if info == nil then return end
		ret = {Name = info.Name or value.Name,Description = info.Description or value.Description,}
		return ret
	end
end,
})

--- Gello 等宝宝：从 familiar 原点执行 anna_attack；advanced_familiar_copy 跳过 Incubus 二次复制。
--- Aeon：传 frozen snapshot，从 Ghost origin 再打一次 impact。
function item.build_aeon_impact_snapshot(player, dir, einfo, params, weap)
	einfo = einfo or {}
	params = params or {}
	local dir_tbl = {x = 0, y = 1}
	if dir then
		if type(dir) == "table" then
			dir_tbl = {x = tonumber(dir.x or dir.X) or 0, y = tonumber(dir.y or dir.Y) or 0}
		elseif dir.X ~= nil then
			dir_tbl = {x = tonumber(dir.X) or 0, y = tonumber(dir.Y) or 0}
		end
	end
	local flags_tbl = nil
	if einfo.tearflags ~= nil then
		local ok, tbl = pcall(function() return auxi.bit2table(einfo.tearflags) end)
		if ok then flags_tbl = tbl end
	end
	return {
		kind = "anna2_impact",
		direction = dir_tbl,
		dmgmul = tonumber(einfo.dmgmul) or 1,
		range_mul = tonumber(einfo.range_mul) or 1,
		dmgrate = tonumber(params.dmgrate) or 1,
		rangerate = tonumber(params.rangerate) or 1,
		weap = tonumber(weap) or tonumber(einfo.weap) or auxi.get_weapon(player),
		tearflags = flags_tbl,
		main = params.main == true,
	}
end

function item.fire_attack_copy(player, request)
	request = request or {}
	if not player then return {fired = false} end
	local CharacterFamiliars = require("Qing_Remaster_scripts.mimics.Character_Advanced_Familiars_holder")
	local source = request.source
	local origin = request.origin or (source and source.Position) or player.Position
	local aim = request.aim_dir or Vector(0, 1)
	local mul = tonumber(request.damage_mul) or 0.75
	local snap = request.snapshot
	local weap, dmgrate, rangerate, range_mul, flags, main
	if type(snap) == "table" and snap.kind == "anna2_impact" then
		mul = tonumber(snap.dmgmul) or mul
		dmgrate = tonumber(snap.dmgrate) or 1
		rangerate = tonumber(snap.rangerate) or 1
		range_mul = tonumber(snap.range_mul) or 1
		weap = tonumber(snap.weap)
		main = snap.main == true
		if type(snap.tearflags) == "table" then
			local ok, bits = pcall(function() return auxi.table2bit(snap.tearflags) end)
			if ok then flags = bits end
		end
		if type(snap.direction) == "table" and not request.aim_dir then
			local dx = tonumber(snap.direction.x) or 0
			local dy = tonumber(snap.direction.y) or 0
			if dx * dx + dy * dy > 0.0001 then
				aim = Vector(dx, dy):Normalized()
			end
		end
	end
	local einfo = {
		dmgmul = mul,
		range_mul = range_mul,
		dir = aim,
		weap = weap,
		tearflags = flags or CharacterFamiliars.apply_familiar_tear_flags(player, BitSet128(0, 0)),
	}
	local params = {
		advanced_familiar_copy = true,
		dir = aim,
		dmgrate = dmgrate,
		rangerate = rangerate,
		main = main,
		suppress_player_cost = request.suppress_player_cost ~= false,
		noshock = request.noshock,
	}
	local attack_holder = require("Qing_Remaster_scripts.callbacks.attack_trigger_holder")
	local fire_token = nil
	if request.fire_context and request.fire_context.mode == "untracked" then
		local pushed = attack_holder.PushFireContext(request.fire_context)
		fire_token = pushed and pushed.token
	end
	item.anna_attack(player, source or player, origin, einfo, params)
	if fire_token then
		attack_holder.PopFireContext(fire_token)
	end
	return {fired = true, delay = player.MaxFireDelay}
end

function item.snapshot_attack(player, context)
	context = context or {}
	local snap = CharacterAttackCompat.read_attack_snapshot(context.attack)
	if type(snap) == "table" and snap.kind == "anna2_impact" then
		return snap
	end
	return nil
end

function item.replay_attack(player, request)
	request = request or {}
	request.damage_mul = tonumber(request.damage_mul) or 1
	request.suppress_player_cost = true
	request.suppress_state_advance = true
	return item.fire_attack_copy(player, request)
end

function item.fire_familiar_attack(player, request)
	request = request or {}
	request.damage_mul = tonumber(request.damage_mul) or 0.75
	request.snapshot = nil
	return item.fire_attack_copy(player, request)
end

CharacterAttackCompat.register(item.entity, {
	key = "tainted_anna",
	module = "Qing_Remaster_scripts.player.player_Anna2",
	advanced_familiars = true,
	familiar_attack = item.fire_familiar_attack,
	snapshot_attack = item.snapshot_attack,
	replay_attack = item.replay_attack,
	capabilities = {projectile = true, volley = true, charge = true, weapon_morph = true, aeon_replay = true},
	audit = "Aeon replays anna_attack impact from Ghost origin with frozen dmgmul/weap/dir",
})

Charging_Bar_holder.register_bar({id = item.own_key, owner = {type = "player_type", player_type = item.entity}})
Charging_Bar_holder.register_bar({id = item.own_key .. "chocolate_counter", owner = {type = "custom", valid = function(player)
	return player:ToPlayer() and player:GetPlayerType() == item.entity
		and player:GetCollectibleNum(CollectibleType.COLLECTIBLE_CHOCOLATE_MILK) > 0
end}})
Charging_Bar_holder.register_bar({id = item.own_key .. "anti_counter", owner = {type = "custom", valid = function(player)
	return player:ToPlayer() and player:GetPlayerType() == item.entity
		and player:GetCollectibleNum(CollectibleType.COLLECTIBLE_ANTI_GRAVITY) > 0
end}})
Charging_Bar_holder.register_bar({id = item.own_key .. "birth_counter", owner = {type = "custom", valid = function(player)
	local state = player:GetData()[item.own_key .. "Attack"]
	return player:ToPlayer() and player:GetPlayerType() == item.entity and state and state.birth ~= nil
end}})
return item
