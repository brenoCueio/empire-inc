--!strict
--[[
	CatalogTags: onde cada peça do Construir aparece. Só organiza: preço,
	tamanho, regras e modelo continuam no Catalog, e o id da peça não muda,
	então construções salvas não são afetadas.

	PLACES   caminho "categoria.subcategoria.divisão" -> ids. Uma peça pode
	         estar em vários caminhos; o primeiro na ordem abaixo é o principal.
	SEGMENTS negócio ou ambiente -> ids (Funcionalidades por segmento e
	         Decoração por ambiente).
	STYLES   estilo -> ids (Decoração por estilo).
	FAMILIES peças de mesmo preço, tamanho e função que dividem um cartão só.

	Peça nova pode trazer as etiquetas no próprio item, no campo `tags`
	({ at, seg, style, words, family }), sem mexer aqui. Um teste recusa peça sem
	lugar, caminho sem nome e família com preços diferentes. Só existem
	caminhos com peças: categoria vazia não aparece. Módulo PURO.
]]

export type Tags = {
	at: { string },
	seg: { string }?,
	style: { string }?,
	words: string?, -- sinônimos só desta peça, pt e en
	family: string?,
}

local CatalogTags = {}

-- Ordem do menu. Favoritos e recentes são listas do jogador (ver CatalogIndex).
CatalogTags.MAIN = {
	"structure",
	"openings",
	"circulation",
	"roads",
	"functional",
	"furniture",
	"decor",
	"lighting",
	"landscape",
	"logistics",
	"signs",
	"vehicles",
	"fun",
	"seasonal",
}

CatalogTags.PLACES = {
	-- Estrutura
	{ "structure.floors.wood", "floor_wood floor_wood_big floor_deck" },
	{ "structure.floors.ceramic", "floor_tile floor_porcelain" },
	{ "structure.floors.stone", "floor_marble_big floor_granite floor_cobble" },
	{ "structure.floors.concrete", "floor_concrete floor_slab" },
	{ "structure.floors.soft", "floor_carpet floor_rubber" },
	{ "structure.floors.industrial", "floor_epoxy" },
	{ "structure.floors.outdoor", "floor_grass floor_sidewalk floor_cobble floor_deck" },
	{ "structure.walls.basic", "wall wall_plaster wall_concrete" },
	{ "structure.walls.finished", "wall_brick wall_wood wall_tile wall_stone" },
	{ "structure.walls.glass", "wall_glass wall_half_glass" },
	{ "structure.walls.half", "half_wall wall_low wall_half_glass parking_parapet" },
	{ "structure.walls.dividers", "room_divider bamboo_screen office_divider privacy_screen_lux" },
	{ "structure.aux.columns", "column_square column_round column_steel facade_columns" },
	{ "structure.aux.guards", "railing_steel railing_glass parking_parapet" },
	{ "structure.aux.fences", "fence_wood fence_metal" },
	{
		"structure.aux.covers",
		"awning striped_awning_wide canopy_glass shade_sail pergola gazebo",
	},
	{
		"structure.aux.trims",
		"baseboard_wood crown_molding floor_divider_brass wainscot_panel facade_fins",
	},

	-- Portas e janelas
	{ "openings.doors.single", "wall_door wall_door_brick" },
	{ "openings.doors.wide", "wall_door_double wall_door_triple" },
	{ "openings.doors.arches", "wall_arch wall_arch_wide" },
	{ "openings.doors.special", "dock_door vault_door" },
	{
		"openings.windows.small",
		"wall_window wall_window_tall wall_window_strip wall_brick_window wall_wood_window",
	},
	{ "openings.windows.large", "wall_window_double wall_window_triple" },
	{ "openings.shopfronts.all", "wall_shopfront wall_shopfront_wide wall_glass" },

	-- Andares e circulação
	{ "circulation.stairs.all", "stairs stairs_wood stairs_open" },
	{ "circulation.elevators.all", "elevator" },
	{ "circulation.escalators.all", "escalator" },
	{ "circulation.safety.all", "railing_steel railing_glass" },

	-- Ruas e estacionamento
	{
		"roads.paving.asphalt",
		"road_1 road_3 road_6 road_lot asphalt_dark_1 asphalt_dark_3 asphalt_dark_6 asphalt_dark_lot asphalt_light_1 asphalt_light_3 asphalt_light_6 asphalt_light_lot asphalt_new_1 asphalt_new_3 asphalt_new_6 asphalt_new_lot asphalt_worn_1 asphalt_worn_3 asphalt_worn_6 asphalt_worn_lot asphalt_cracked_1 asphalt_cracked_3 asphalt_cracked_6 asphalt_cracked_lot",
	},
	{
		"roads.paving.concrete",
		"concrete_road_1 concrete_road_3 concrete_road_6 concrete_road_lot",
	},
	{ "roads.paving.pavers", "paver_road_1 paver_road_3 paver_road_6 paver_road_lot" },
	{
		"roads.paving.garage",
		"garage_floor_1 garage_floor_3 garage_floor_6 garage_floor_lot industrial_floor_1 industrial_floor_3 industrial_floor_6 industrial_floor_lot",
	},
	{ "roads.paving.sidewalk", "floor_sidewalk floor_cobble" },
	{ "roads.spots.all", "parking_spot" },
	{
		"roads.ramps.all",
		"ramp_straight ramp_up ramp_down ramp_wide ramp_truck ramp_curve_90 ramp_curve_180 ramp_helix",
	},
	{ "roads.marking.ground", "crosswalk road_arrow road_arrow_turn speed_bump floor_arrows_pack" },
	{ "roads.marking.signs", "parking_sign exit_sign convex_mirror corner_mirror height_bar" },
	{ "roads.gear.access", "parking_gate guard_booth security_gate parking_meter parking_kiosk" },
	{
		"roads.gear.barriers",
		"parking_parapet bollard light_bollard traffic_cone road_barrier wheel_stop column_guard",
	},
	{
		"roads.gear.fuel",
		"gas_pump fuel_bay fuel_tank ethanol_tank diesel_tank ev_charger air_pump car_vacuum wash_bay fuel_canopy price_totem convenience_sign drive_menu drive_pay drive_window",
	},
	{
		"roads.gear.service",
		"garage_light cart_corral",
	},
	{ "roads.gear.bikes", "bike_rack bike_hoops bike_shelter bike_share_dock bike_repair" },

	-- Funcionalidades, por tipo de equipamento
	{ "functional.checkout.tills", "checkout" },
	{ "functional.checkout.bank", "atm bank_teller" },
	{ "functional.checkout.desks", "counter reception_desk_small ticket_booth valet_stand" },
	{ "functional.checkout.queues", "queue_stanchion queue_stanchions velvet_rope_gold" },
	{ "functional.counters.all", "counter marble_counter_lux espresso_bar" },
	{ "functional.displays.shelves", "shelf shelf_store shelf_grocery shelf_wide shoe_shelf" },
	{ "functional.displays.tables", "display_table demo_table jewel_case" },
	{ "functional.displays.fashion", "clothes_rack shoe_shelf fitting_room" },
	{ "functional.displays.food", "pastry_case fridge fridge_drinks fridge_dairy" },
	{ "functional.cooling.all", "fridge fridge_drinks fridge_dairy icecream_freezer" },
	{
		"functional.production.food",
		"stove griddle kitchen_line acai_station icecream_freezer coffee_machine",
	},
	{ "functional.storage.all", "pallet_rack pallet" },
	{ "functional.leisure.cinema", "cinema_screen cinema_seats" },
	{ "functional.leisure.gym", "treadmill exercise_bike weight_bench locker_bank" },
	{ "functional.hotel.all", "hotel_room_single hotel_room_double hotel_suite" },
	{ "functional.automotive.all", "car_showcase service_bay" },
	{ "functional.selfservice.all", "self_kiosk atm" },
	{ "functional.logistics.all", "dock_door loading_dock" },
	{ "functional.mall.all", "mall_store mall_kiosk directory_totem restroom" },

	-- Mobiliário
	{ "furniture.seats.chairs", "chair office_chair rocking_chair bar_stool massage_chair" },
	{
		"furniture.seats.sofas",
		"sofa sofa_three modular_sofa armchair lounge_armchair booth_seat pallet_sofa",
	},
	{ "furniture.seats.poufs", "ottoman pouf_set bean_bag cushion_pile" },
	{
		"furniture.seats.benches",
		"bench garden_seat curved_bench minimal_bench_concrete shoe_bench tree_bench planter_bench swing_bench pergola_bench",
	},
	{ "furniture.tables.dining", "table communal_table table_setting barrel_table" },
	{ "furniture.tables.work", "desk l_desk_top" },
	{
		"furniture.tables.small",
		"coffee_table coffee_table_set side_table bonsai_table chess_table",
	},
	{
		"furniture.tables.outdoor",
		"parasol_table picnic_table bistro_set bistro_pair barrel_table",
	},
	{
		"furniture.cabinets.shelves",
		"bookshelf bookcase_tall wall_shelf cubby_shelf industrial_pipe_shelf wine_rack trophy_case spice_jars_shelf",
	},
	{
		"furniture.cabinets.files",
		"filing_cabinet file_cabinet staff_lockers parcel_lockers key_cabinet",
	},
	{ "furniture.cabinets.racks", "coat_rack umbrella_stand magazine_rack" },
	{
		"furniture.office.gear",
		"printer_station whiteboard projector_screen podium water_cooler",
	},
	{ "furniture.office.waiting", "drinking_fountain phone_charger tv_stand" },

	-- Decoração, por tipo
	{
		"decor.monuments.statues",
		"bust_statue lion_statue robot_statue penguin_family flamingo_pair garden_gnome",
	},
	{
		"decor.monuments.sculptures",
		"abstract_sculpture ring_sculpture heart_sculpture obelisk pedestal stone_lantern sundial",
	},
	{
		"decor.monuments.giants",
		"giant_cone giant_dice giant_pencil giant_teacup giant_guitar giant_bowling giant_chair giant_hourglass snow_globe_giant hot_air_balloon futurist_kiosk_orb",
	},
	{
		"decor.monuments.landmarks",
		"clock_tower_mini mini_lighthouse observatory_dome garden_arch entrance_arch street_clock wishing_well treasure_chest anchor_display cannon_display",
	},
	{
		"decor.water.fountains",
		"fountain wall_fountain stone_fountain_small volcano_fountain water_jets bird_bath pet_fountain",
	},
	{ "decor.water.pools", "pond small_pool aquarium water_wheel" },
	{
		"decor.wall.art",
		"easel mural_panel gallery_frames poster_frame_stand mural_wall flower_wall neon_wings",
	},
	{ "decor.wall.mirrors", "mirror_stand floor_clock wall_clock_big curtain_pair stage_curtain" },
	{
		"decor.objects.shop",
		"candy_jars cake_showcase juice_dispenser ice_chest bulk_bins fruit_stand",
	},
	{
		"decor.objects.fashion",
		"mannequin mannequin_pair handbag_display shoe_podium display_window_set",
	},
	{
		"decor.objects.curios",
		"globe_stand telescope suitcase_stack crate_stack crate_pile barrel wine_rack log_pile",
	},
	{
		"decor.objects.music",
		"piano drum_kit guitar_stand jukebox mic_stand speaker_tower dj_booth",
	},
	{ "decor.objects.vases", "stone_vase lobby_plant_urn balloon_bunch gift_pile" },
	{ "decor.floor.rugs", "rug_small rug_large runner_rug round_rug red_carpet picnic_blanket" },
	{ "decor.ceiling.all", "disco_ball bunting_flags hanging_banners hanging_plant string_lights" },
	{
		"decor.moving.all",
		"ferris_wheel mini_carousel mini_windmill pinwheel_garden weather_vane windsock_pole water_wheel car_podium_turn",
	},
	{
		"decor.outdoor.camping",
		"fire_pit bbq_grill camp_tent hammock_stand hay_bales hay_wagon scarecrow bee_hives igloo dog_house birdhouse_post tropical_parrot_perch",
	},
	{
		"decor.outdoor.beach",
		"sun_lounger pool_lounger beach_cabana lifeguard_tower sand_castle sailboat_display fishing_pier outdoor_shower coin_binoculars",
	},
	{
		"decor.outdoor.street",
		"flag_pole mailbox fire_hydrant phone_booth bus_shelter bus_shelter_mini news_stand newspaper_stand parklet little_library utility_pole electric_box solar_tree patio_heater step_ladder wheelbarrow",
	},
	{
		"decor.outdoor.stalls",
		"food_truck coffee_cart hot_dog_cart popcorn_cart corn_cart ice_cream_bike flower_cart market_stall food_tent drinks_kiosk lemonade_stand beach_bar pizza_oven vending_machine gumball_machine",
	},
	{ "decor.outdoor.buildings", "garden_shed greenhouse tree_house playhouse garden_bridge" },

	-- Funcionalidades de apoio (peças que hoje só enfeitam ficam por último)
	{ "functional.vending.food", "vending_machine popcorn_cart" },
	{ "functional.vending.convenience", "gumball_machine" },
	{
		"functional.food.carts",
		"popcorn_cart hot_dog_cart corn_cart coffee_cart ice_cream_bike food_truck",
	},
	{
		"functional.food.stalls",
		"drinks_kiosk lemonade_stand beach_bar food_tent market_stall pizza_oven juice_dispenser",
	},
	{
		"functional.automotive.all",
		"car_podium_turn car_lift tool_cart tire_stack tire_tower wheel_display gas_pump",
	},
	{ "functional.hotel.all", "reception_desk_small luggage_cart hotel_bag_cart" },
	{
		"functional.fun.games",
		"arcade_cabinet claw_machine foosball strength_tester ping_pong jukebox basketball_hoop",
	},
	{ "functional.fun.kids", "coin_ride rocket_rider fire_truck_ride mini_locomotive" },
	{ "functional.fun.comfort", "massage_chair coin_binoculars" },
	{ "functional.services.photo", "photo_booth" },
	{ "functional.tech.all", "projector_screen video_wall printer_station phone_charger" },
	{ "functional.admin.all", "desk filing_cabinet file_cabinet whiteboard key_cabinet podium" },
	{ "functional.logistics.all", "pallet_jack parcel_lockers" },
	{ "functional.ads.all", "billboard brand_pylon led_totem led_media_wall" },
	{
		"functional.utilities.all",
		"water_cooler drinking_fountain water_tank ac_unit patio_heater",
	},
	{ "functional.energy.all", "ev_charger electric_box solar_tree" },
	{
		"functional.cleaning.all",
		"trash_bin recycling_bins trash_sorter trash_recycle_trio dumpster wet_floor_sign sanitizer_stand",
	},
	{
		"functional.security.all",
		"security_gate cash_safe safe_deposit_wall vault_door guard_booth fire_extinguisher first_aid_station",
	},
	{
		"functional.maintenance.all",
		"step_ladder tool_cart ac_unit electric_box water_tank",
	},
	{
		"functional.carts.all",
		"cart_corral basket_stack luggage_cart hotel_bag_cart cardboard_display",
	},

	-- Iluminação
	{ "lighting.lamps.floor", "lamp floor_lamp art_deco_lamp" },
	{ "lighting.lamps.wall", "wall_lamp wall_sconce_pair" },
	{
		"lighting.ceiling.pendants",
		"pendant_industrial pendant_globe_trio pendant_copper_pair chandelier_crystal linear_suspended",
	},
	{
		"lighting.ceiling.panels",
		"ceiling_light ceiling_light_linear ceiling_grid_light track_spots garage_light",
	},
	{
		"lighting.outdoor.posts",
		"garden_post lantern_post double_lamp lamp_post_classic lamp_banner solar_tree",
	},
	{ "lighting.outdoor.ground", "ground_spot light_bollard bollard_path_set stone_lantern" },
	{ "lighting.mood.led", "neon_sign neon_arrow neon_wings led_strip_arch string_lights" },
	{ "lighting.mood.party", "disco_ball fairy_light_tree lantern_tree" },

	-- Paisagismo
	{
		"landscape.trees.all",
		"garden_tree garden_pine palm_tree fruit_tree potted_tree olive_tree_pot tree_grate",
	},
	{
		"landscape.plants.pots",
		"plant plant_big cactus_pot fern_stand plant_stand hanging_plant lobby_plant_urn bonsai_display bonsai_table",
	},
	{
		"landscape.plants.planters",
		"planter planter_box tiered_planter planter_divider street_planter_round planter_bench rowboat_planter",
	},
	{ "landscape.plants.shrubs", "garden_shrub hedge hedge_maze" },
	{ "landscape.plants.walls", "vertical_garden green_wall_panel flower_wall" },
	{ "landscape.flowers.all", "flower_bed flower_tower flower_clock flower_cart" },
	{
		"landscape.garden.rocks",
		"garden_stone rock_garden stepping_stones zen_garden cactus_garden mushroom_cluster",
	},
	{ "landscape.garden.water", "pond fountain stone_fountain_small bird_bath" },
	{ "landscape.garden.structures", "pergola gazebo garden_arch garden_bridge greenhouse" },

	-- Logística
	{ "logistics.docks.all", "dock_door loading_dock" },
	{ "logistics.racks.all", "pallet_rack pallet" },
	{
		"logistics.handling.all",
		"pallet_jack shipping_container_mini crate_stack crate_pile floor_tape_square parcel_lockers wheelbarrow",
	},

	-- Placas e comunicação
	{ "signs.brand.all", "brand_fascia brand_pylon billboard" },
	{
		"signs.store.all",
		"store_sign_market store_sign_fashion store_sign_jewelry store_sign_electronics store_sign_cafe store_sign_restaurant store_sign_bank store_sign_cinema store_sign_gym store_sign_icecream store_sign_acai store_sign_food",
	},
	{ "signs.neon.all", "neon_sign neon_arrow letter_sign" },
	{ "signs.screens.all", "video_wall led_media_wall led_totem directory_totem" },
	{ "signs.menus.all", "menu_board menu_lightbox menu_easel chalkboard_sign" },
	{
		"signs.guide.all",
		"info_board sign_post hanging_sign wayfinding_pylon exit_sign_box parking_sign exit_sign wet_floor_sign floor_arrows_pack",
	},

	-- Veículos
	{
		"vehicles.parked.all",
		"parked_bike scooter parked_motorcycle camping_trailer tractor_display swan_boat sailboat_display hay_wagon food_truck",
	},
	{ "vehicles.workshop.all", "car_lift tire_stack tire_tower wheel_display tool_cart gas_pump" },

	-- Entretenimento
	{
		"fun.arcade.all",
		"arcade_cabinet claw_machine coin_ride photo_booth rocket_rider strength_tester foosball gumball_machine fire_truck_ride mini_locomotive",
	},
	{
		"fun.playground.all",
		"kids_slide swing_set sandbox seesaw monkey_bars climbing_dome trampoline tire_swing rocking_horse playhouse hopscotch mini_carousel ferris_wheel",
	},
	{
		"fun.games.all",
		"ping_pong basketball_hoop giant_chess chess_table tic_tac_toe outdoor_gym skate_ramp ice_rink dog_agility giant_bowling",
	},
	{ "fun.photo.all", "selfie_frame photo_cutout photo_booth balloon_display neon_wings" },

	-- Sazonais
	{
		"seasonal.winter.all",
		"christmas_tree snowman ice_rink igloo snow_globe_giant gift_boxes gift_pile",
	},
	{ "seasonal.autumn.all", "pumpkin_patch scarecrow hay_bales" },
	{
		"seasonal.party.all",
		"festive_arch lollipop_trees balloon_bunch balloon_display bunting_flags fairy_light_tree",
	},
}

-- Negócios primeiro, ambientes depois; `false` = só na Decoração.
CatalogTags.SEGMENT_ORDER = {
	{ "supermarket", true },
	{ "bank", true },
	{ "restaurant", true },
	{ "icecream", true },
	{ "cafe", true },
	{ "bakery", true },
	{ "mall", true },
	{ "electronics", true },
	{ "fashion", true },
	{ "jewelry", true },
	{ "dealership", true },
	{ "workshop", true },
	{ "cinema", true },
	{ "hotel", true },
	{ "gym", true },
	{ "office", true },
	{ "kids", false },
	{ "outdoor", false },
	{ "home", false },
	{ "industrial", false },
}

CatalogTags.SEGMENTS = {
	supermarket = "checkout counter shelf shelf_store shelf_grocery shelf_wide fridge fridge_drinks fridge_dairy display_table pastry_case pallet_rack pallet loading_dock dock_door cart_corral basket_stack bulk_bins fruit_stand ice_chest cardboard_display crate_stack crate_pile self_kiosk store_sign_market trash_bin security_gate parcel_lockers market_stall vending_machine",
	bank = "atm bank_teller cash_safe safe_deposit_wall vault_door queue_stanchion queue_stanchions velvet_rope_gold desk office_chair security_gate guard_booth store_sign_bank lion_statue facade_columns bust_statue marble_counter_lux water_cooler",
	restaurant = "counter stove griddle kitchen_line table chair fridge fridge_drinks booth_seat communal_table table_setting wine_rack menu_board menu_lightbox menu_easel pizza_oven food_tent store_sign_restaurant store_sign_food bar_stool barrel_table spice_jars_shelf parasol_table pendant_copper_pair juice_dispenser",
	icecream = "acai_station icecream_freezer counter table chair candy_jars giant_cone ice_cream_bike store_sign_icecream store_sign_acai menu_board bistro_set juice_dispenser bar_stool",
	cafe = "coffee_machine pastry_case counter table chair espresso_bar cake_showcase coffee_cart bistro_set bistro_pair store_sign_cafe menu_board menu_easel chalkboard_sign bar_stool giant_teacup bookshelf",
	bakery = "oven_industrial pizza_oven bread_rack pastry_case cake_showcase prep_table_steel sink_industrial counter checkout pallet_rack dock_door menu_board chalkboard_sign",
	mall = "mall_store mall_kiosk directory_totem restroom escalator elevator bench info_board wayfinding_pylon photo_booth coin_ride massage_chair phone_charger fountain planter_bench store_sign_market video_wall led_media_wall futurist_kiosk_orb curved_bench claw_machine arcade_cabinet drinking_fountain trash_recycle_trio",
	electronics = "demo_table shelf shelf_wide counter checkout tv_stand phone_charger video_wall led_totem store_sign_electronics speaker_tower futurist_kiosk_orb linear_suspended",
	fashion = "clothes_rack shoe_shelf fitting_room counter mannequin mannequin_pair mirror_stand shoe_bench handbag_display shoe_podium display_window_set store_sign_fashion rug_small curtain_pair coat_rack pouf_set",
	jewelry = "jewel_case counter cash_safe safe_deposit_wall marble_counter_lux velvet_rope_gold pedestal chandelier_crystal store_sign_jewelry privacy_screen_lux security_gate",
	dealership = "car_showcase car_podium_turn desk office_chair key_cabinet wheel_display parking_spot ev_charger parked_motorcycle sofa",
	workshop = "service_bay car_lift tool_cart tire_stack tire_tower wheel_display pallet_rack floor_epoxy industrial_floor_1 industrial_floor_3 industrial_floor_6 step_ladder floor_tape_square gas_pump",
	cinema = "cinema_screen cinema_seats popcorn_cart ticket_booth queue_stanchion red_carpet stage_curtain store_sign_cinema vending_machine poster_frame_stand candy_jars velvet_rope_gold",
	hotel = "hotel_room_single hotel_room_double hotel_suite reception_desk_small counter luggage_cart hotel_bag_cart lobby_plant_urn sofa sofa_three modular_sofa pool_lounger valet_stand elevator chandelier_crystal suitcase_stack floor_clock",
	gym = "treadmill exercise_bike weight_bench locker_bank counter floor_rubber mirror_stand water_cooler drinking_fountain store_sign_gym outdoor_gym staff_lockers sanitizer_stand",
	office = "desk office_chair filing_cabinet file_cabinet printer_station whiteboard projector_screen podium water_cooler l_desk_top office_divider bookcase_tall wall_clock_big staff_lockers coat_rack globe_stand",
	kids = "kids_slide swing_set sandbox seesaw monkey_bars climbing_dome trampoline tire_swing rocking_horse playhouse hopscotch mini_carousel coin_ride rocket_rider fire_truck_ride mini_locomotive giant_dice giant_pencil pinwheel_garden lollipop_trees balloon_bunch bean_bag tree_house tic_tac_toe",
	outdoor = "bench picnic_table parasol_table fountain pond gazebo pergola fire_pit bbq_grill camp_tent hammock_stand flag_pole bird_bath sun_lounger garden_gnome wishing_well mini_windmill sundial weather_vane street_clock patio_heater obelisk garden_arch picnic_blanket shade_sail parklet",
	home = "sofa armchair rocking_chair bookshelf aquarium piano rug_small rug_large round_rug floor_lamp coffee_table side_table ottoman tv_stand curtain_pair cushion_pile gallery_frames mailbox dog_house",
	industrial = "barrel crate_stack crate_pile shipping_container_mini pallet_jack water_tank ac_unit electric_box dumpster traffic_cone road_barrier industrial_pipe_shelf pendant_industrial tool_cart",
}

CatalogTags.STYLE_ORDER = {
	"modern",
	"minimal",
	"industrial",
	"classic",
	"rustic",
	"luxury",
	"futuristic",
	"tropical",
	"kids",
	"retro",
	"zen",
}

CatalogTags.STYLES = {
	modern = "modular_sofa lounge_armchair abstract_sculpture ring_sculpture linear_suspended track_spots led_totem video_wall led_media_wall curved_bench facade_fins canopy_glass pendant_globe_trio",
	minimal = "minimal_bench_concrete side_table wall_shelf office_divider bollard_path_set street_planter_round floor_lamp",
	industrial = "industrial_pipe_shelf pendant_industrial pallet_sofa barrel_table shipping_container_mini barrel wall_brick column_steel stairs_open",
	classic = "bust_statue lion_statue facade_columns lamp_post_classic lantern_post fountain obelisk floor_clock crown_molding wainscot_panel piano garden_arch street_clock stone_vase",
	rustic = "log_pile hay_bales hay_wagon barrel barrel_table wishing_well fence_wood picnic_table wine_rack fire_pit rocking_chair market_stall mini_windmill water_wheel pergola_bench",
	luxury = "chandelier_crystal marble_counter_lux privacy_screen_lux velvet_rope_gold red_carpet jewel_case hotel_suite floor_marble_big handbag_display art_deco_lamp lobby_plant_urn floor_divider_brass massage_chair piano",
	futuristic = "futurist_kiosk_orb robot_statue neon_arrow neon_wings led_strip_arch solar_tree rocket_rider observatory_dome self_kiosk ev_charger",
	tropical = "palm_tree tropical_parrot_perch beach_bar beach_cabana flamingo_pair parasol_table hammock_stand sun_lounger bamboo_screen cactus_garden swan_boat small_pool",
	kids = "kids_slide sandbox playhouse giant_dice giant_pencil lollipop_trees rocking_horse mini_carousel balloon_display coin_ride pinwheel_garden giant_teacup candy_jars",
	retro = "jukebox arcade_cabinet phone_booth gumball_machine art_deco_lamp gas_pump popcorn_cart photo_booth neon_sign strength_tester mini_locomotive",
	zen = "zen_garden stone_lantern bonsai_table bonsai_display bamboo_screen rock_garden stepping_stones garden_bridge pond",
}

-- O primeiro id é o que aparece no cartão ao abrir.
CatalogTags.FAMILIES = {
	"road_1 asphalt_dark_1 asphalt_light_1",
	"road_3 asphalt_dark_3 asphalt_light_3",
	"road_6 asphalt_dark_6 asphalt_light_6",
	"road_lot asphalt_dark_lot asphalt_light_lot",
	"road_arrow road_arrow_turn",
	"parking_sign exit_sign",
	"wall_window_tall wall_wood_window",
	"wall_glass wall_half_glass wall_brick_window",
	"fridge_drinks fridge_dairy",
	-- Variações vêm do campo `family` em Config/SegmentKits.
	"counter",
	"bank_teller",
	"pastry_case",
	"coffee_machine",
	"vending_machine",
	"acai_station",
	"icecream_freezer",
	"clothes_rack",
	"shoe_shelf",
	"fitting_room",
	"jewel_case",
	"demo_table",
	"car_showcase",
	"service_bay",
	"hotel_room_single",
	"hotel_room_double",
	"hotel_suite",
	"news_stand newspaper_stand",
	"store_sign_market store_sign_fashion store_sign_jewelry store_sign_electronics store_sign_cafe store_sign_restaurant store_sign_bank store_sign_cinema store_sign_gym store_sign_icecream store_sign_acai store_sign_food",
}

-- Desenhos prontos dentro do cartão: peças -> acabamentos de Build.FINISHES.
-- Só muda cor e material, então o preço é o mesmo e nada novo é salvo.
CatalogTags.DESIGNS = {
	{ "floor_wood floor_wood_big floor_deck wall_wood table desk", "oak walnut deck" },
	{ "floor_tile floor_porcelain wall_tile", "ceramic porcelain terracotta" },
	{ "floor_marble_big floor_granite", "marbleWhite graniteBlack stone" },
	{ "floor_concrete floor_slab wall_concrete", "concreteExposed concretePolished" },
	{ "wall wall_plaster half_wall", "plasterWhite concreteExposed stone" },
	{ "floor_carpet", "carpetNavy" },
	{ "column_steel", "brushedSteel inox blackSteel" },
}

return CatalogTags
