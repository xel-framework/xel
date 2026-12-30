-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Settings of xel_landmarks. `restart xel_landmarks` after a change.
--
-- The game's own shops, petrol stations and the like as blips, for a server that hides the game's icons (server.toml:
-- empty_world = true, or blips.game = false in xel_core's config; with them, its shops would show twice). These come back
-- without its missions, houses and impounds. They only show where something is. What players can use is what stands there by /place.
--
-- Every player chooses for themself, with /blips or the Map tab of /ui: what stands here is how it is until they do.

Config = {
	locale = nil, -- nil: the language of xel_core. Or a table of Config.text below: "en", "fr"

	-- How many of a kind stay at the edge of the small map when they are far away: the nearest ones, as they change while
	-- a player moves. 0 (the default): none, icons show only when close. "all": every one. A kind may have an `always` of its
	-- own. Players can still pick "Always" for a kind in /ui.
	-- These turn pink: it is the only colour the game keeps at the edge. So give no kind pink, or all of it stays there.
	always = 0,

	-- on: whether it shows until a player chooses. Every kind is in their menu.
	-- colour: green, yellow, red, purple, teal, white or black. Blue ones turn into squares on the big map.
	-- at: where they are, east and north, and a name of its own if one has it: { 1200, -350, "Harbour store" }.
	--
	-- The positions are those of the game's own icons, rounded to a metre. It has none for car dealers, hospitals and police
	-- stations: these three come from a map its community fills in (CC BY 4.0), by way of Kerosene, whose file names its authors:
	-- https://github.com/ACDevkit/Kerosene/blob/main/data/locations.txt. Changed: rounded to a metre, without the names, and
	-- some left out. They were put there by hand, so a few are some metres off.
	kinds = {
		fuel = {
			on = true, icon = "blip_store_gas_station", colour = "yellow",
			at = {
				{ -6860, 543 }, { -6548, 3122 }, { -6530, -199 }, { -6394, -6403 }, { -6343, 3517 }, { -6331, 2775 }, { -6230, -761 },
				{ -5765, 6618 }, { -5319, 1114 }, { -5295, 3565 }, { -4827, -3393 }, { -4486, 241 }, { -4085, -2375 }, { -4046, 7156 },
				{ -3987, 2123 }, { -3635, 750 }, { -3558, 819 }, { -3359, 2798 }, { -3310, 8003 }, { -3267, 4252 }, { -3255, -2954 },
				{ -3145, 6981 }, { -2818, 4487 }, { -2807, -3423 }, { -2746, 917 }, { -2672, 4151 }, { -2584, -3038 }, { -2348, -3482 },
				{ -2059, 1134 }, { -2015, -5347 }, { -1998, 176 }, { -1826, 2707 }, { -1703, -1756 }, { -1678, -2191 }, { -1596, -667 },
				{ -1559, -62 }, { -1427, 2497 }, { -1403, 6348 }, { -1306, 996 }, { -1296, 6358 }, { -1090, 721 }, { -1081, -896 },
				{ -1056, 204 }, { -985, 1599 }, { -882, 884 }, { -784, 2831 }, { -779, 2927 }, { -756, 669 }, { -713, 1147 },
				{ -648, 1914 }, { -298, 4209 }, { -93, 1926 }, { -24, 2220 }, { 162, 4025 }, { 936, 2898 }, { 1626, 133 },
				{ 1647, 1745 },
			},
		},
		customs = {
			on = true, icon = "blip_store_mod_car_street", colour = "white",
			at = {
				{ -6622, -128 }, { -6423, 2604 }, { -6406, 2788 }, { -6305, 4226 }, { -5518, 6949 }, { -3089, -6606 }, { -2248, 297 },
				{ -2062, -2107 }, { -1611, 385 }, { -1158, -135 }, { -253, 1948 },
			},
		},
		stores = {
			on = true, icon = "blip_store_convenience", colour = "teal",
			at = {
				{ -6849, 542 }, { -6538, 3603 }, { -6534, -189 }, { -6383, -6400 }, { -6357, 3532 }, { -6333, 2750 }, { -6326, 3306 },
				{ -6228, -780 }, { -5760, 6616 }, { -5308, 1097 }, { -5281, 3580 }, { -5139, -3184 }, { -4926, -3425 }, { -4846, -3381 },
				{ -4485, 229 }, { -4099, -2371 }, { -4042, 7178 }, { -4004, 5715 }, { -3994, 2124 }, { -3757, 2946 }, { -3627, 737 },
				{ -3560, 831 }, { -3371, 2815 }, { -3275, -2962 }, { -3157, 6972 }, { -2818, -3422 }, { -2799, -6295 }, { -2796, 4372 },
				{ -2759, -3348 }, { -2756, 917 }, { -2662, 4156 }, { -2584, -3293 }, { -2584, -3047 }, { -2232, -3186 }, { -2068, 1145 },
				{ -2003, -5354 }, { -1978, 177 }, { -1832, 379 }, { -1798, 2702 }, { -1710, -1772 }, { -1671, -2184 }, { -1571, -89 },
				{ -1427, 6360 }, { -1424, 2518 }, { -1293, 1005 }, { -1287, 806 }, { -1275, 6351 }, { -1271, -1769 }, { -1126, 6470 },
				{ -1108, -887 }, { -1096, 733 }, { -1094, 1206 }, { -1053, 214 }, { -1014, 1537 }, { -897, 102 }, { -884, 891 },
				{ -798, -277 }, { -794, 2938 }, { -777, 992 }, { -763, 663 }, { -705, 1153 }, { -624, 1916 }, { -431, 1629 },
				{ -306, 4237 }, { -74, 1936 }, { 160, 4035 }, { 936, 2907 }, { 1611, 123 }, { 1645, 1731 }, { 1794, 46 }, { 1806, 314 },
				{ 1942, 1311 },
			},
		},
		guns = {
			on = true, icon = "blip_store_gun", colour = "red",
			at = {
				{ -6764, -104 }, { -6746, 4040 }, { -6421, -6346 }, { -6341, 3365 }, { -5564, -1444 }, { -4834, -3371 }, { -3298, 4247 },
				{ -3158, 6957 }, { -2573, -3048 }, { -2568, 1374 }, { -2315, -3403 }, { -2138, -5535 }, { -2016, 2811 },
				{ -1789, -2473 }, { -1712, 420 }, { -1359, -598 }, { -1252, 648 }, { -1212, 132 }, { -1177, -1198 }, { -1125, 1319 },
				{ -756, 655 }, { -660, 217 }, { -266, 1846 }, { 1674, 1379 },
			},
		},
		cars = {
			on = true, icon = "blip_tips_car_premium", colour = "white",
			at = {
				{ -1606, -1873 }, { -1987, -2339 }, { -1632, -1751 }, { -6320, 276 }, { -562, 1467 },
			},
		},
		banks = {
			on = false, icon = "blip_location_bank", colour = "green",
			at = {
				{ -6936, 283 }, { -6412, 3913 }, { -5058, -3281 }, { -2765, 4380 }, { -2695, -6147 }, { -2544, -3642 }, { -2229, -3262 },
				{ -1724, -501 }, { -1658, -2042 }, { -1393, 2800 }, { -1355, 806 }, { -1323, -1795 }, { -1295, 448 }, { -1280, -1688 },
				{ -1160, 1008 }, { -944, -1087 }, { -768, -227 }, { -722, -156 }, { -624, 1639 }, { -602, -302 }, { -358, 1614 },
				{ 1402, 363 }, { 1509, 1826 }, { 1623, 239 }, { 1635, 39 }, { 1702, 56 }, { 1755, 1301 }, { 1772, 1153 }, { 1797, 516 },
			},
		},
		clothes = {
			on = false, icon = "blip_store_clothes", colour = "purple",
			at = {
				{ -6938, 327 }, { -6935, 368 }, { -6892, 273 }, { -6363, 3890 }, { -6356, 2777 }, { -2675, -6114 }, { -2605, -3592 },
				{ -2425, -5887 }, { -1757, -2422 }, { -1736, -2416 }, { -1307, -1635 }, { -1295, -1641 }, { -1184, 58 }, { -1018, 1429 },
				{ -1013, 1492 }, { -913, -998 }, { -891, -1033 }, { -765, -283 }, { -666, -282 }, { -645, 1175 }, { -564, -69 },
				{ -549, -43 }, { -383, 1809 }, { -344, 2096 }, { -318, 117 }, { -318, 244 }, { -280, 3963 }, { -251, 2211 },
				{ -245, 2175 }, { -240, 3953 }, { -234, 2323 }, { -234, 4037 }, { -215, 397 }, { -211, 2240 }, { -180, 4047 },
				{ -168, -100 }, { -154, 3953 }, { -154, 4027 }, { 1438, 1290 }, { 1454, 1292 }, { 1573, 1226 }, { 1580, 218 },
				{ 1585, 1309 }, { 1588, 241 }, { 1619, 213 }, { 1629, 225 }, { 1668, 1319 }, { 1673, 1344 }, { 1703, -149 },
				{ 1720, -148 }, { 1725, 1182 }, { 1733, 434 }, { 1735, 580 }, { 1754, -147 }, { 1765, 634 }, { 1781, 1352 },
				{ 1816, 1314 }, { 1856, 689 }, { 1880, 1370 },
			},
		},
		hospitals = {
			on = false, icon = "blip_marker_heart", colour = "red",
			at = {
				{ -2958, 4498 }, { -6876, -123 }, { -1418, 2873 }, { -1176, 1071 }, { 1037, 2106 },
				{ -1716, -2289 }, { -2004, -5190 },
			},
		},
		police = {
			on = false, icon = "blip_location_police_station", colour = "black",
			at = {
				{ -2839, 4266 }, { -1452, 2861 }, { -7042, 193 }, { -2646, -3531 }, { 144, 4021 },
				{ 1495, 400 }, { 1383, 2579 }, { -1253, -1412 }, { -4989, -3376 },
			},
		},
		barbers = {
			on = false, icon = "blip_store_barber", colour = "white",
			at = {
				{ -6936, 179 }, { -6324, 3285 }, { -4953, -3355 }, { -3334, 4445 }, { -3205, -6682 }, { -2810, 754 }, { -2776, 4335 },
				{ -2577, -3552 }, { -1306, 814 }, { -1236, 2896 }, { -1214, 1130 }, { -1203, -1749 }, { -1058, 151 }, { -631, 1191 },
				{ -298, 1806 }, { -166, 2188 }, { 1844, 600 }, { 1900, 1620 },
			},
		},
		tattoos = {
			on = false, icon = "blip_store_tattoo", colour = "white",
			at = {
				{ -6396, 3628 }, { -2744, 4363 }, { -2556, -3448 }, { -2116, -5481 }, { -1369, 404 }, { -1185, 1128 }, { -1111, 2222 },
				{ -1055, 1394 }, { -799, -297 }, { -747, 939 }, { 1798, 969 },
			},
		},
		pawn = {
			on = false, icon = "blip_store_pawn", colour = "white",
			at = {
				{ -6437, 3060 }, { -6375, 3845 }, { -4874, -3421 }, { -2781, 4566 }, { -2541, -3624 }, { -1764, -2217 },
				{ -1660, -2078 }, { -1450, -585 }, { -1186, 697 }, { -1180, 228 }, { -1170, 1110 }, { -791, 899 }, { -672, 1176 },
				{ -625, 1662 }, { 1779, 1019 },
			},
		},
		liquor = {
			on = false, icon = "blip_store_liquor", colour = "teal",
			at = {
				{ -6363, 3861 }, { -3224, 4260 }, { -3095, -6520 }, { -2479, -5968 }, { -1984, -2158 }, { -1298, -401 }, { -1071, 1270 },
				{ -821, -972 }, { -758, 1785 }, { -654, 1214 }, { -398, 1257 }, { 1685, 391 }, { 1732, 1013 }, { 1776, 1394 },
			},
		},
		jewellers = {
			on = false, icon = "blip_store_jewelry", colour = "white",
			at = {
				{ -6849, 228 }, { -3174, -6666 }, { -2820, 720 }, { -2784, 759 }, { -1224, 2903 }, { -1206, -1713 }, { -918, -1041 },
				{ -695, -100 }, { -622, -164 }, { -334, 2265 }, { -312, 2307 }, { -300, 94 }, { -300, 171 }, { -286, 2220 },
				{ -201, 4075 }, { -132, 3977 }, { 1561, 230 }, { 1660, 1354 }, { 1769, 667 }, { 1958, 1348 },
			},
		},
		food = {
			on = false, icon = "blip_store_food", colour = "yellow",
			at = {
				{ -6960, 468 }, { -6884, 181 }, { -6807, 198 }, { -6795, 377 }, { -6701, -120 }, { -6325, 3295 }, { -5555, -1448 },
				{ -4871, -3431 }, { -4136, 1004 }, { -4102, 2802 }, { -3877, 705 }, { -3294, 1459 }, { -3198, 4273 }, { -2839, 763 },
				{ -2812, -6321 }, { -2792, 731 }, { -2735, 4389 }, { -2667, -4725 }, { -2592, -3179 }, { -2543, -3449 },
				{ -1978, -2001 }, { -1378, 799 }, { -1321, 2896 }, { -1290, 401 }, { -1250, -1621 }, { -1250, 1187 }, { -1229, 218 },
				{ -1219, -1813 }, { -1210, 692 }, { -1162, -1192 }, { -1066, -1241 }, { -1058, 145 }, { -1042, 1592 }, { -941, 1309 },
				{ -937, -989 }, { -911, -1074 }, { -900, -1088 }, { -897, 99 }, { -814, -244 }, { -773, -568 }, { -720, -207 },
				{ -601, 677 }, { -547, 50 }, { -532, -447 }, { -501, -209 }, { -497, 689 }, { -425, 865 }, { -388, 1539 },
				{ -340, 2085 }, { -337, 231 }, { -337, 1728 }, { -332, 2313 }, { -300, 117 }, { -300, 164 }, { -299, 2299 },
				{ -256, 1788 }, { -248, 1801 }, { -224, -73 }, { -206, 3976 }, { -206, 4015 }, { -205, 3999 }, { 1416, 1273 },
				{ 1417, 1259 }, { 1499, 1346 }, { 1593, 1313 }, { 1638, 302 }, { 1649, 1341 }, { 1675, 1320 }, { 1683, 1345 },
				{ 1704, 1246 }, { 1708, 1122 }, { 1730, -146 }, { 1732, 1055 }, { 1739, 549 }, { 1743, -146 }, { 1756, 750 },
				{ 1787, 476 },
			},
		},
		bars = {
			on = false, icon = "blip_store_bar", colour = "purple",
			at = {
				{ -4989, -3596 }, { -3347, 5344 }, { -3312, -6593 }, { -2602, -3889 }, { -2530, -5716 }, { -2453, 4218 },
				{ -1882, 7996 }, { -1273, -1631 }, { -1216, -124 }, { -1106, 6479 }, { -1091, -1385 }, { -680, 471 }, { -578, -594 },
				{ -516, -142 }, { -481, 1790 }, { -475, -209 }, { -363, 1737 }, { -267, -529 }, { -209, 449 }, { -208, 425 },
				{ -169, 615 }, { 111, 576 }, { 402, -1938 }, { 466, 220 }, { 1467, 1339 }, { 1550, -185 }, { 1796, -489 }, { 1932, 832 },
				{ 1940, 490 }, { 1943, 642 }, { 1958, 668 }, { 1965, 1858 }, { 1977, -331 }, { 1979, 807 }, { 2001, 1886 },
				{ 2012, -86 }, { 2089, 1152 },
			},
		},
	},
}

-- What players read: one of a kind, as the map says it, and the kind in the menu.
Config.text = {
	en = {
		title = "Around the city",
		fuel = { "Petrol station", "Petrol stations" },
		customs = { "Car customs", "Car customs" },
		stores = { "Store", "Stores" },
		guns = { "Gun shop", "Gun shops" },
		cars = { "Car dealer", "Car dealers" },
		banks = { "Bank", "Banks" },
		clothes = { "Clothes shop", "Clothes shops" },
		hospitals = { "Hospital", "Hospitals" },
		police = { "Police station", "Police stations" },
		barbers = { "Barber", "Barbers" },
		tattoos = { "Tattoo shop", "Tattoo shops" },
		pawn = { "Pawn shop", "Pawn shops" },
		liquor = { "Liquor store", "Liquor stores" },
		jewellers = { "Jeweller", "Jewellers" },
		food = { "Restaurant", "Restaurants" },
		bars = { "Bar", "Bars" },
	},
	fr = {
		title = "En ville",
		fuel = { "Station-service", "Stations-service" },
		customs = { "Atelier de personnalisation", "Ateliers de personnalisation" },
		stores = { "Supérette", "Supérettes" },
		guns = { "Armurerie", "Armureries" },
		cars = { "Concessionnaire", "Concessionnaires" },
		banks = { "Banque", "Banques" },
		clothes = { "Magasin de vêtements", "Magasins de vêtements" },
		hospitals = { "Hôpital", "Hôpitaux" },
		police = { "Commissariat", "Commissariats" },
		barbers = { "Coiffeur", "Coiffeurs" },
		tattoos = { "Tatoueur", "Tatoueurs" },
		pawn = { "Prêteur sur gages", "Prêteurs sur gages" },
		liquor = { "Magasin d'alcool", "Magasins d'alcool" },
		jewellers = { "Bijouterie", "Bijouteries" },
		food = { "Restaurant", "Restaurants" },
		bars = { "Bar", "Bars" },
	},
}
