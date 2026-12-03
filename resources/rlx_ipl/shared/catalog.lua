-- RLX IPL: the catalogue of map pieces (IPLs) and interior decorations
-- (entity sets) of GTA V, GTA Online and its DLCs.
--
-- An entry:
--   id       identifier (for /ipl and the API)
--   group    family (enabled or not in config.lua)
--   label    displayed name (a text, or { en = "...", fr = "..." })
--   ipls     IPLs to load; remove: IPLs to remove (the "before" version)
--   interior { x, y, z }: a point inside the interior, for its sets
--   sets     sets to enable in this interior
--   off      true: disabled by default (even if its group is enabled)
--
-- The names come from the game files. A name unknown to the game version
-- does nothing.

IplCatalog = {
  ---------------------------------------------------------------------------
  -- GTA V: the base map
  ---------------------------------------------------------------------------
  { id = "simeon", group = "base", label = { en = "Simeon's dealership (Premium Deluxe Motorsport)", fr = "Concession de Simeon (Premium Deluxe Motorsport)" },
    ipls = { "shr_int" }, remove = { "fakeint" },
    interior = { x = -47.16, y = -1115.33, z = 26.5 }, sets = { "csr_beforeMission", "shutter_closed" } },
  { id = "fib_lobby", group = "base", label = { en = "FIB lobby", fr = "Hall du FIB" }, ipls = { "FIBlobby" }, remove = { "FIBlobbyfake" } },
  { id = "lifeinvader", group = "base", label = { en = "Lifeinvader lobby", fr = "Hall de Lifeinvader" }, ipls = { "facelobby" }, remove = { "facelobbyfake" } },
  { id = "morgue", group = "base", label = "Morgue", ipls = { "Coroner_Int_on" } },
  { id = "bahama", group = "base", label = "Bahama Mamas", ipls = { "hei_sm_16_interior_v_bahama_milo_" } },
  { id = "pillbox_old", group = "base", label = { en = "Pillbox hospital (original interior)", fr = "Hôpital de Pillbox (intérieur d'origine)" }, ipls = { "RC12B_Default" }, remove = { "RC12B_Destroyed", "RC12B_HospitalInterior" } },
  { id = "oneil_farm", group = "base", label = { en = "O'Neil farm (intact)", fr = "Ferme O'Neil (intacte)" }, ipls = { "farm", "farm_props", "farmint" }, remove = { "farm_burnt", "farm_burnt_props", "farmint_cap", "des_farmhs_endimap", "des_farmhs_end_occl" } },
  { id = "trevor_trailer", group = "base", label = { en = "Trevor's trailer (tidy)", fr = "Caravane de Trevor (rangée)" }, ipls = { "TrevorsTrailerTidy" }, remove = { "TrevorsTrailer", "TrevorsTrailerTrash" } },
  { id = "maze_arena", group = "base", label = { en = "Maze Bank Arena interior", fr = "Intérieur de la Maze Bank Arena" }, ipls = { "SP1_10_real_interior", "SP1_10_real_interior_lod" } },
  { id = "cargoship", group = "base", label = { en = "Port cargo ship", fr = "Cargo du port" }, ipls = { "cargoship" }, remove = { "sunkcargoship" } },
  { id = "train_bridge", group = "base", label = { en = "Railway bridge (intact)", fr = "Pont ferroviaire (intact)" }, ipls = { "canyonriver01", "railing_start" }, remove = { "canyonriver01_traincrash", "railing_end" } },
  { id = "zancudo_gates", group = "base", label = { en = "Fort Zancudo gates", fr = "Portails de Fort Zancudo" }, ipls = { "CS3_07_MPGates" } },
  { id = "jewelry", group = "base", label = { en = "Vangelico jewelry (display cases)", fr = "Bijouterie Vangelico (vitrines)" }, ipls = { "post_hiest_unload" }, remove = { "jewel2fake", "bh1_16_refurb" } },
  { id = "north_yankton", group = "base", label = "North Yankton (Ludendorff, prologue)", off = true,
    ipls = { "prologue01", "prologue01c", "prologue01d", "prologue01e", "prologue01f", "prologue01g", "prologue01h", "prologue01i",
      "prologue01j", "prologue01k", "prologue01z", "prologue02", "prologue03", "prologue03b", "prologue03_grv_dug", "prologue_grv_torch",
      "prologue04", "prologue04b", "prologue04_cover", "des_protree_end", "des_protree_start", "prologue05", "prologue05b",
      "prologue06", "prologue06b", "prologue06_int", "prologue06_pannel", "plg_occl_00", "prologue_occl", "prologuerd", "prologuerdb" } },
  { id = "ufo", group = "base", label = { en = "UFO (Fort Zancudo, hippie camp)", fr = "OVNI (Fort Zancudo, camp hippie)" }, off = true, ipls = { "ufo", "ufo_lod", "ufo_eye" } },
  { id = "red_carpet", group = "base", label = { en = "Red carpet (Oriental Theater)", fr = "Tapis rouge (Oriental Theater)" }, off = true, ipls = { "redCarpet" } },
  { id = "plane_crash", group = "base", label = { en = "Plane wreck (trench)", fr = "Épave d'avion (tranchée)" }, off = true, ipls = { "Plane_crash_trench" } },

  ---------------------------------------------------------------------------
  -- GTA Online: fixed places
  ---------------------------------------------------------------------------
  { id = "carrier", group = "online", label = { en = "Aircraft carrier (USS Luxington)", fr = "Porte-avions (USS Luxington)" },
    ipls = { "hei_carrier", "hei_carrier_distantlights", "hei_carrier_int1", "hei_carrier_int1_lod", "hei_carrier_int2", "hei_carrier_int2_lod",
      "hei_carrier_int3", "hei_carrier_int3_lod", "hei_carrier_int4", "hei_carrier_int4_lod", "hei_carrier_int5", "hei_carrier_int5_lod",
      "hei_carrier_int6", "hei_carrier_int6_lod", "hei_carrier_lodlights", "hei_carrier_slod" } },
  { id = "heist_yacht", group = "online", label = { en = "Heist yacht (Chumash)", fr = "Yacht du braquage (Chumash)" },
    ipls = { "hei_yacht_heist", "hei_yacht_heist_Bar", "hei_yacht_heist_Bedrm", "hei_yacht_heist_Bridge", "hei_yacht_heist_DistantLights",
      "hei_yacht_heist_enginrm", "hei_yacht_heist_LODLights", "hei_yacht_heist_Lounge" } },
  { id = "ls_carmeet", group = "online", label = "LS Car Meet (Los Santos Tuners)",
    ipls = { "tr_tuner_meetup", "tr_tuner_race_line" },
    interior = { x = -2000.0, y = 1113.21, z = -25.36 },
    sets = { "entity_set_meet_crew", "entity_set_meet_lights", "entity_set_player", "entity_set_test_crew", "entity_set_test_lights", "entity_set_time_trial" } },
  { id = "tuner_shops", group = "online", label = { en = "Tuners garages (exteriors)", fr = "Garages des Tuners (extérieurs)" },
    ipls = { "tr_tuner_shop_burton", "tr_tuner_shop_mesa", "tr_tuner_shop_mission", "tr_tuner_shop_rancho", "tr_tuner_shop_strawberry" } },

  ---------------------------------------------------------------------------
  -- Executives & Other Criminals: offices
  ---------------------------------------------------------------------------
  { id = "office_arcadius", group = "executive", label = { en = "Office: Arcadius Business Center", fr = "Bureau : Arcadius Business Center" }, ipls = { "ex_dt1_02_office_02b" } },
  { id = "office_mazebank", group = "executive", label = { en = "Office: Maze Bank Tower", fr = "Bureau : Maze Bank Tower" }, ipls = { "ex_dt1_11_office_02b" } },
  { id = "office_lombank", group = "executive", label = { en = "Office: Lombank West", fr = "Bureau : Lombank West" }, ipls = { "ex_sm_13_office_02b" } },
  { id = "office_mazewest", group = "executive", label = { en = "Office: Maze Bank West", fr = "Bureau : Maze Bank West" }, ipls = { "ex_sm_15_office_02b" } },

  ---------------------------------------------------------------------------
  -- Bikers: clubhouses and labs
  ---------------------------------------------------------------------------
  { id = "clubhouse1", group = "bikers", label = "Clubhouse 1", ipls = { "bkr_biker_interior_placement_interior_0_biker_dlc_int_01_milo" },
    interior = { x = 1107.04, y = -3157.40, z = -37.52 },
    sets = { "walls_01", "furnishings_01", "decorative_01", "mural_01", "gun_locker", "mod_booth" } },
  { id = "clubhouse2", group = "bikers", label = "Clubhouse 2", ipls = { "bkr_biker_interior_placement_interior_1_biker_dlc_int_02_milo" },
    interior = { x = 998.48, y = -3164.71, z = -38.91 },
    sets = { "walls_01", "furnishings_01", "decorative_01", "mural_01", "gun_locker", "mod_booth" } },
  { id = "meth_lab", group = "bikers", label = { en = "Meth lab", fr = "Laboratoire de méthamphétamine" }, ipls = { "bkr_biker_interior_placement_interior_2_biker_dlc_int_ware01_milo" },
    interior = { x = 1009.5, y = -3196.6, z = -39.0 }, sets = { "meth_lab_upgrade", "meth_lab_setup", "meth_lab_security_high" } },
  { id = "weed_farm", group = "bikers", label = { en = "Weed farm", fr = "Ferme de cannabis" }, ipls = { "bkr_biker_interior_placement_interior_3_biker_dlc_int_ware02_milo" },
    interior = { x = 1051.49, y = -3196.54, z = -39.15 },
    sets = { "weed_upgrade_equip", "weed_drying", "weed_production", "weed_set_up", "weed_security_upgrade", "weed_chairs",
      "weed_growtha_stage3", "weed_hosea", "weed_growthb_stage3", "weed_hoseb", "weed_growthc_stage3", "weed_hosec" } },
  { id = "coke_lab", group = "bikers", label = { en = "Cocaine lab", fr = "Laboratoire de cocaïne" }, ipls = { "bkr_biker_interior_placement_interior_4_biker_dlc_int_ware03_milo" },
    interior = { x = 1093.6, y = -3196.6, z = -39.0 },
    sets = { "set_up", "equipment_upgrade", "coke_press_upgrade", "production_upgrade", "table_equipment_upgrade", "security_high" } },
  { id = "counterfeit", group = "bikers", label = { en = "Counterfeit cash factory", fr = "Fabrique de faux billets" }, ipls = { "bkr_biker_interior_placement_interior_5_biker_dlc_int_ware04_milo" },
    interior = { x = 1121.90, y = -3195.34, z = -40.4 },
    sets = { "counterfeit_setup", "counterfeit_upgrade_equip", "counterfeit_security", "dryera_on", "dryerb_on", "money_cutter" } },
  { id = "document_forgery", group = "bikers", label = { en = "Document forgery", fr = "Faussaire (documents)" }, ipls = { "bkr_biker_interior_placement_interior_6_biker_dlc_int_ware05_milo" },
    interior = { x = 1165.0, y = -3196.6, z = -39.01 },
    sets = { "interior_upgrade", "equipment_upgrade", "set_up", "security_high", "production", "clutter" } },

  ---------------------------------------------------------------------------
  -- Import / Export, Gunrunning, Smuggler's Run, Doomsday
  ---------------------------------------------------------------------------
  { id = "vehicle_warehouse", group = "importexport", label = { en = "Vehicle warehouse", fr = "Entrepôt de véhicules" }, ipls = { "imp_impexp_interior_placement_interior_1_impexp_intwaremed_milo_" },
    interior = { x = 994.59, y = -3002.59, z = -39.65 }, sets = { "basic_style_set", "car_floor_hatch", "door_blocker" } },
  { id = "bunker", group = "gunrunning", label = "Bunker", ipls = { "gr_grdlc_interior_placement_interior_0_grdlc_int_01_milo_" },
    interior = { x = 899.55, y = -3246.04, z = -98.05 },
    sets = { "Bunker_Style_A", "standard_bunker_set", "security_upgrade", "Office_Upgrade_set", "gun_range_lights", "gun_locker_upgrade", "Gun_schematic_set" } },
  { id = "bunker_doors", group = "gunrunning", label = { en = "Bunker entrances (closed)", fr = "Entrées des bunkers (fermées)" },
    ipls = { "gr_case0_bunkerclosed", "gr_case1_bunkerclosed", "gr_case2_bunkerclosed", "gr_case3_bunkerclosed", "gr_case4_bunkerclosed",
      "gr_case5_bunkerclosed", "gr_case6_bunkerclosed", "gr_case7_bunkerclosed", "gr_case9_bunkerclosed", "gr_case10_bunkerclosed", "gr_case11_bunkerclosed" } },
  { id = "moc", group = "gunrunning", label = { en = "Mobile operations center (trailer)", fr = "Centre d'opérations mobile (remorque)" }, ipls = { "gr_grdlc_interior_placement_interior_1_grdlc_int_02_milo_" } },
  { id = "hangar", group = "smuggler", label = "Hangar", ipls = { "sm_smugdlc_interior_placement_interior_0_smugdlc_int_01_milo_" },
    interior = { x = -1267.0, y = -3013.14, z = -49.5 },
    sets = { "set_tint_shell", "set_floor_1", "set_floor_decal_1", "set_bedroom_tint", "set_crane_tint", "set_modarea", "set_lighting_hangar_a",
      "set_lighting_tint_props", "set_office_basic", "set_bedroom_modern", "set_bedroom_blinds_open" } },
  { id = "facility_hatches", group = "doomsday", label = { en = "Facilities (closed hatches)", fr = "Installations (trappes fermées)" },
    ipls = { "xm_hatch_closed", "xm_siloentranceclosed_x17", "xm_bunkerentrance_door", "xm_hatches_terrain", "xm_hatches_terrain_lod" } },

  ---------------------------------------------------------------------------
  -- After Hours, Diamond Casino, The Contract
  ---------------------------------------------------------------------------
  { id = "nightclub", group = "afterhours", label = { en = "Nightclub", fr = "Boîte de nuit" },
    interior = { x = -1604.66, y = -3012.58, z = -78.0 },
    sets = { "Int01_ba_clubname_01", "Int01_ba_Style01", "Int01_ba_style01_podium", "Int01_ba_equipment_setup", "Int01_ba_equipment_upgrade",
      "Int01_ba_security_upgrade", "Int01_ba_dj01", "DJ_01_Lights_01", "Int01_ba_bar_content", "Int01_ba_booze_01", "Int01_ba_booze_02",
      "Int01_ba_booze_03", "Int01_ba_lightgrid_01", "Int01_ba_Clutter", "Int01_ba_dry_ice" } },
  { id = "casino", group = "casino", label = "Diamond Casino & Resort",
    ipls = { "vw_casino_main", "vw_casino_garage", "vw_casino_carpark", "hei_dlc_windows_casino", "hei_dlc_casino_aircon", "hei_dlc_casino_door" } },
  { id = "casino_penthouse", group = "casino", label = { en = "Casino penthouse", fr = "Penthouse du casino" }, ipls = { "vw_casino_penthouse" },
    interior = { x = 976.64, y = 70.30, z = 115.16 },
    sets = { "Set_Pent_Tint_Shell", "Set_Pent_Pattern_01", "Set_Pent_Spa_Bar_Open", "Set_Pent_Media_Bar_Open", "Set_Pent_Dealer",
      "Set_Pent_Arcade_Retro", "Set_Pent_Bar_Clutter", "Set_Pent_Clutter_01", "set_pent_bar_light_01", "set_pent_bar_party_0" } },
  { id = "agency", group = "contract", label = { en = "Agency (The Contract) and Record A studios", fr = "Agence (The Contract) et studio Record A" },
    ipls = { "sf_musicrooftop", "sf_phones", "sf_franklin", "sf_plaque_kt1_08", "sf_plaque_kt1_05", "sf_plaque_hw1_08", "sf_plaque_bh1_05",
      "sf_fixeroffice_bh1_05", "sf_fixeroffice_hw1_08", "sf_fixeroffice_kt1_05", "sf_fixeroffice_kt1_08" } },
}

-- Labels in the language of IplConfig.locale.
for _, e in ipairs(IplCatalog) do e.label = IplLabel(e.label) end
