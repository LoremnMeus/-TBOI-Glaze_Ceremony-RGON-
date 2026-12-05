-- Minimal Mushroom V0.7 test config (not final balance).
local M = {}

M.OWN_KEY = "Item_Minimal_Mushroom_"
M.DATA_KEY = "MinimalMushroom"
M.ZOOM_SHADER = "Qing_Minimal_Zoom"

-- 0 = normal world (no micros). 1..5 = micro tiers after each use.
M.MAX_SCALE = 5
M.MIN_SIZE_MULT = 0.33

M.FOG = {
	pedestal_radius = 80,
	holder_radius = 60,
	emit_interval_frames = 5,
	puff_life_min = 45,
	puff_life_max = 75,
	scale_min = 0.4,
	scale_max = 0.7,
	scale_end_min = 1.2,
	scale_end_max = 1.8,
	alpha_peak_min = 0.08,
	alpha_peak_max = 0.15,
	drift_min = 0.3,
	drift_max = 0.8,
}

-- Active-use scale FX (144 game frames @ 30Hz ≈ 4.8s).
-- burst → shrink → hold → camera pull → player restore
M.SCALE_FX = {
	total_frames = 144,
	burst_end = 12,
	shrink_end = 48,
	hold_end = 66,
	exit_end = 60,
	pull_end = 108,
	restore_end = 144,
	min_zoom = 0.15,
	exit_screen_from = 1.0,
	exit_screen_to = 4.0,
	burst_waves = 3,
	burst_per_dir = 12,
	burst_spread_deg = 25,
	burst_speed_min = 12,
	burst_speed_max = 22,
	burst_life_min = 24,
	burst_life_max = 48,
	burst_alpha_min = 0.2,
	burst_alpha_max = 0.4,
	burst_scale_min = 0.35,
	burst_scale_max = 0.65,
	burst_scale_end_min = 0.9,
	burst_scale_end_max = 1.4,
	-- Shader edge feather in screen pixels.
	edge_feather_in_px = 8,
	edge_feather_out_px = 16,
	edge_dark_dist_px = 60,
}

-- Temporary player shrink (independent of world_scale).
M.PLAYER_SHRINK = {
	shrink_frames = 90, -- 0→1 exposure while in fog
	min_size_mult = 0.33,
	linger_frames = 15, -- after leaving fog
	restore_frames = 45, -- exposure 1→0 out of fog
	use_restore_frames = 30, -- legacy active-use restore (FX owns size now)
}

M.CONTACT = {
	normal_mul = 0.25,
	special_mul = 0.5,
	cooldown = 0.5,
	base_radius = 12,
	combat_scale_min = 0.35,
}

M.POPULATION = {
	current_min = 4,
	current_max = 6,
	hp_min = 8,
	hp_max = 15,
	colony_max = 8,
}

M.TRANSITION = {
	frames = 30,
	exit_mul = 2.2,
	spawn_from = 0.02,
	exit_frames = 48, -- SCALE_FX burst_end → exit_end (12→60)
	grow_frames = 42, -- hold_end → pull_end (66→108)
}

M.SPECIES = {
	SPORE_CLUSTER = 1,
	MYCELIUM = 2,
	AMOEBA = 3,
	PARAMECIUM = 4,
	COLONY = 5,
	SPIKED_VIRUS = 6,
	CHAIN_VIRUS = 7,
	PHAGE = 8,
	MOLECULE = 9,
	ATOM = 10,
}

M.SPECIES_ANIM = {
	[1] = "spore_cluster",
	[2] = "mycelium",
	[3] = "amoeba",
	[4] = "paramecium",
	[5] = "colony",
	[6] = "spiked_virus",
	[7] = "chain_virus",
	[8] = "phage",
	[9] = "molecule",
	[10] = "atom",
}

-- world_scale → species pool (no entry for 0).
M.SCALE_SPECIES = {
	[1] = { M.SPECIES.SPORE_CLUSTER, M.SPECIES.MYCELIUM },
	[2] = { M.SPECIES.AMOEBA, M.SPECIES.PARAMECIUM, M.SPECIES.COLONY },
	[3] = { M.SPECIES.SPIKED_VIRUS, M.SPECIES.CHAIN_VIRUS, M.SPECIES.PHAGE },
	[4] = { M.SPECIES.MOLECULE },
	[5] = { M.SPECIES.ATOM },
}

M.MICROBE_SPECIES = {
	[M.SPECIES.AMOEBA] = true,
	[M.SPECIES.PARAMECIUM] = true,
	[M.SPECIES.COLONY] = true,
}

M.GROUND_SPECIES = {
	[M.SPECIES.MYCELIUM] = true,
}

M.VISUAL = {
	normal = 1.0,
	spawn_from = 0.05,
	exit_mul = 2.2,
	base_collision_radius = 10,
	base_shadow = 0.08,
}

-- Species → world scale band (for cross-room reconcile).
M.SPECIES_SCALE = {
	[M.SPECIES.SPORE_CLUSTER] = 1,
	[M.SPECIES.MYCELIUM] = 1,
	[M.SPECIES.AMOEBA] = 2,
	[M.SPECIES.PARAMECIUM] = 2,
	[M.SPECIES.COLONY] = 2,
	[M.SPECIES.SPIKED_VIRUS] = 3,
	[M.SPECIES.CHAIN_VIRUS] = 3,
	[M.SPECIES.PHAGE] = 3,
	[M.SPECIES.MOLECULE] = 4,
	[M.SPECIES.ATOM] = 5,
}

M.AI = {
	float_accel = 0.08,
	float_max_speed = 2.2,
	ground_speed = 2.4,
	amoeba_speed = 1.4,
	paramecium_speed = 4.2,
	colony_speed = 1.1,
	virus_speed = 1.6,
	molecule_speed = 1.3,
	atom_speed = 1.0,
	attach_duration = 90,
	attach_tick = 15,
	split_interval = 180,
	split_max_depth = 1,
	grow_frames = 45,
	chain_nodes = 4,
	chain_spacing = 14,
	orbit_radius = 22,
	orbit_speed = 0.12,
	seek_range = 220,
	detach_kick = 3.5,
	bounce_radius = 14,
}

M.CONSISTANCE = {
	room_restore_persistent = true,
	consistance = true,
}

M.FOG_ANM2 = "gfx/mimics/Minimal_Mushroom/minimal_fog.anm2"
M.MICRO_ANM2 = "gfx/mimics/Minimal_Mushroom/minimal_micro.anm2"

return M
