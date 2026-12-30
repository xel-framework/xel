-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Backpacks, more vests and grillz, and how a top is worn under a belt: what tools/gear.mjs doesn't know of. Written by hand.
-- Its choices come first, in this order, which their pictures go by; what gear.luau has besides follows (pieces.luau).
-- Each was seen on somebody in the game.
--
-- Angles are the same in degrees and in radians, give or take three degrees (6.39, 12.74, 19.2, 89.5, 179): the platform says
-- degrees and hands them to the game as they are when it hangs something on somebody, and the game takes radians (builds 198 and
-- 199). Objects of the world are turned in degrees. With any other number the badge of the screen and the one in the city differ.

Kit = {
	m = {
		parts = {
			vest = { "63eebfa8 e11d3a03 cf6b169f 3cb0712c 2a434c52 a51741f8 92501c6a 03fc7fc1", "a49208a6", "3754f40b", "7e14276e 376eb31c 5599fb5b", "ad72fb7e", "cd651598", "8c81e84d 67f39f31 39a91d80", "cca1dbf9", "590d2dca 43420234" },
			belt = { "03b49e0f", "54c397b0", "997b6a37" },
			badge = { "c20b4f33" },
			bag = { "fb3bd114", "b8574b4c 9e3016fe 569207c3 7448c450 58a80d0f", "8298dfc4 905b7b49 bd245606 cbd5f369 80fddc9a", "8ee47867", "6712a9e4 82a060ff", "645fa35e", "d28a15ab" },
			grillz = { "3fc7a60f", "27daf62e", "b29f0bb8", "052bb0d0", "ad01c06a", "0fa41322" },
		},
		straps = "fb3bd114 b8574b4c 8298dfc4 8ee47867 6712a9e4 645fa35e 9e3016fe 569207c3 7448c450 58a80d0f 905b7b49 bd245606 cbd5f369 80fddc9a 82a060ff", -- bags that are only straps, worn wider over a jacket: the bag itself is in config.luau
		near = { ["c20b4f33"] = "083aaead01243a3c" }, -- pieces the game only has while somebody who wears them is there, and the model of that person
		tucked = { -- how these tops are worn under a belt, all their colours: only those seen to go in well
			["8b3a54bc"] = "30916980 9f2b55c2 4f95b54c 421b1450", -- oc_tucked_short_tshirt
			["cf0f312f"] = "dd1de611 285679db 432f8d36 df9adbfc 9f6fbf97 fea0aa44 1aeee642 10164bfd 526f8cf4 07a56dba 06148e6d", -- tucked_short_tshirt
			["7374b376"] = "8ea89215", -- tucked_long_tshirt
			["2b21d9eb"] = "82ec9129 043f3284 48b0f925 54b3d61e f5f04db8 d8191051 1d947f43 348066a9 702b135e 4bdeec4c a618ec33 ff6bfe06 9dbac6b8 6325be7b 1ec2d85a 32410fb3 ca6faf27", -- oc_tucked_short_shirt
			["88b2d58c"] = "8da048b5 8a8c020b fc8122ee 4f96eaf5 5f48c201", -- oc_tucked_long_shirt
			["cef342b1"] = "2f8d08d4 eafb350f", -- oc_tucked_rolled_shirt
			["5c65b9f9"] = "a247d872 0051bc8c fbe2f3de 2f3c502c 7ff48646 46e66a8a 00eaf759 a03cdd7f", -- tucked_tanktop
		},
		pin = { -- where our own badge is, on the left breast: metres from the chest bone (up, forward, to the left) and angles, see above
			jacket = { offset = { x = 0.093, y = 0.225, z = 0.085 }, rotation = { x = 12.74, y = 0, z = -12.74 } },
			top = { offset = { x = 0.093, y = 0.217, z = 0.085 }, rotation = { x = 12.74, y = 0, z = -12.74 } },
			vest = { offset = { x = 0.073, y = 0.231, z = 0.075 }, rotation = { x = 12.74, y = 0, z = -12.74 } }, -- one that isn't below
			vests = { -- each at a place of its own, clear of its patch, its letters and its straps
				["63eebfa8"] = { offset = { x = 0.075, y = 0.227, z = 0.068 }, rotation = { x = 12.74, y = 0, z = -12.74 } },
				["a49208a6"] = { offset = { x = 0.093, y = 0.224, z = 0.085 }, rotation = { x = 12.74, y = 0, z = -12.74 } },
				["3754f40b"] = { offset = { x = 0.063, y = 0.237, z = 0.08 }, rotation = { x = 12.74, y = 0, z = -12.74 } },
				["7e14276e"] = { offset = { x = 0.063, y = 0.227, z = 0.105 }, rotation = { x = 12.74, y = 0, z = -12.74 } },
				["ad72fb7e"] = { offset = { x = 0.053, y = 0.227, z = 0.048 }, rotation = { x = 12.74, y = 0, z = -12.74 } },
				["cd651598"] = { offset = { x = 0.086, y = 0.222, z = 0.085 }, rotation = { x = 12.74, y = 0, z = -12.74 } },
				["8c81e84d"] = { offset = { x = 0.063, y = 0.245, z = 0.08 }, rotation = { x = 12.74, y = 0, z = -12.74 } },
				["cca1dbf9"] = { offset = { x = 0.078, y = 0.226, z = 0.088 }, rotation = { x = 12.74, y = 0, z = -12.74 } },
				["590d2dca"] = { offset = { x = 0.057, y = 0.227, z = 0.088 }, rotation = { x = 12.74, y = 0, z = -12.74 } },
				["32e13df1"] = { offset = { x = 0.003, y = 0.246, z = 0.088 }, rotation = { x = 12.74, y = 0, z = -12.74 } },
				["6a2f99fe"] = { offset = { x = 0.075, y = 0.228, z = 0.068 }, rotation = { x = 12.74, y = 0, z = -12.74 } },
			},
		},
		calm = { x = -0.015, y = -0.072, z = 0.005 }, -- from where a bag is put on the one who stands in to their bone, for the badge
		push = { -- how far the body pushes a vest out, measured, in metres: by its weight and muscle, or by the chest where it is chosen
			weight = { ["db2f3af2"] = 0.031, ["c0177e17"] = 0.023, ["5fa94a74"] = 0.047 },
			muscle = { ["75d96b01"] = -0.015, ["b49b8869"] = 0.013, ["c9e0b64b"] = 0.021, ["dbae3055"] = 0.025 },
			chest = { ["7961f455"] = 0, ["11c8cc14"] = 0.011, ["917f47d3"] = 0.015, ["1d7862a3"] = 0.021, ["d101d677"] = 0.04, ["e0621b4c"] = 0 },
		},
		thick = "1818b66f 20836c15 8c27d156 56606cef 68012ed4 23cc5454 dab21d5b 8f771e19 48ae90f4", -- tops the game's own badge sinks into, all their colours
		hips = "03b49e0f e15b1709 54c397b0 0240779a 24844eac 90db9e48 d7c598c2 997b6a37", -- belts with things on the hips, which come through a jacket
		long = "cca1dbf9 590d2dca 43420234", -- vests long enough to be over the hips
		bulky = "", -- tops the straps of a bag sink into unless they are as wide as over a jacket
		loose = "8a74326f 5ae85358 6d2ef7e5 4365979b 68412b90 7a7e3e68 20393279 71417185 538d39bd 3d388d10 9737b7d5 f4228f39 959c4f8e c45435f8 391f9743 67b9be8b", -- colours of these that don't tuck in
	},
	f = {
		parts = {
			vest = { "aa9decef 39fc8baa 4f08b5c2 5c535057", "ed65b1f8 a722a573 24fa27f3 cba8f54a", "4336720c", "115b0a2f", "1b3f8f56", "6cd6bc55" },
			belt = { "a73a2055" },
			badge = { "68125c25" },
			bag = { "6e684b48", "80a5efc3 50fe9075 634134fa c4bef6d4 c323f3a2", "47977d9f fff96e64 ce1c898f 98ed9f36 47ac7dcd", "3577d960", "93051361 6b58c409", "3574d95e", "1f0413a1" },
			grillz = { "e267091f", "14a3ed98", "492b56b6", "f33aaac6", "2d949f89" },
		},
		straps = "6e684b48 80a5efc3 47977d9f 3577d960 93051361 3574d95e 50fe9075 634134fa c4bef6d4 c323f3a2 fff96e64 ce1c898f 98ed9f36 47ac7dcd 6b58c409", -- bags that are only straps, worn wider over a jacket: the bag itself is in config.luau
		near = { ["a73a2055"] = "97b7f23250c42101", ["68125c25"] = "41333c635034c573" }, -- pieces the game only has while somebody who wears them is there, and the model of that person
		tucked = { -- how these tops are worn under a belt, all their colours: only those seen to go in well
			["cf0f312f"] = "20616232 b74a17a3 03dad378 011d5983 31c8df10 db8d8308 748bbe8d 2f5f026e 5e991fc4", -- tucked_short_tshirt
			["7374b376"] = "86094201 bf7e9978", -- tucked_long_tshirt
			["8b3a54bc"] = "f4e74838 af69a6c3 38ef23b8", -- oc_tucked_short_tshirt
			["5442744c"] = "d6dcac25", -- tucked_short_shirt
			["88b2d58c"] = "249d1f28 e62d5228 af0a0cf2", -- oc_tucked_long_shirt
			["bf4df72f"] = "6e5c622c", -- oc_tucked_mid_shirt
			["5c65b9f9"] = "56d431cb 1502a7a3 d3b71c60 2a3584e7", -- tucked_tanktop
		},
		pin = { -- where our own badge is, on the left breast: metres from the chest bone (up, forward, to the left) and angles, see above
			jacket = { offset = { x = 0.055, y = 0.135, z = 0.085 }, rotation = { x = 12.74, y = 0, z = -19.16 } },
			top = { offset = { x = 0.055, y = 0.125, z = 0.08 }, rotation = { x = 12.74, y = 0, z = -19.16 } },
			vest = { offset = { x = 0.04, y = 0.169, z = 0.07 }, rotation = { x = 12.74, y = 0, z = -19.16 } }, -- one that isn't below
			vests = { -- each at a place of its own, clear of its patch, its letters and its straps
				["aa9decef"] = { offset = { x = 0.028, y = 0.164, z = 0.083 }, rotation = { x = 12.74, y = 0, z = -19.16 } },
				["ed65b1f8"] = { offset = { x = -0.032, y = 0.184, z = 0.085 }, rotation = { x = 12.74, y = 0, z = -19.16 } },
				["4336720c"] = { offset = { x = 0.04, y = 0.149, z = 0.07 }, rotation = { x = 12.74, y = 0, z = -19.16 } },
				["115b0a2f"] = { offset = { x = 0.02, y = 0.16, z = 0.045 }, rotation = { x = 12.74, y = 0, z = -19.16 } },
				["1b3f8f56"] = { offset = { x = 0.015, y = 0.165, z = 0.075 }, rotation = { x = 12.74, y = 0, z = -19.16 } },
				["6cd6bc55"] = { offset = { x = 0.02, y = 0.165, z = 0.07 }, rotation = { x = 12.74, y = 0, z = -19.16 } },
			},
		},
		calm = { x = -0.003, y = -0.047, z = 0 }, -- from where a bag is put on the one who stands in to their bone, for the badge
		push = { -- how far the body pushes a vest out, measured, in metres: by its weight and muscle, or by the chest where it is chosen
			weight = { ["c8679107"] = 0.004, ["c0177e17"] = 0.004, ["db2f3af2"] = 0.019 },
			muscle = {},
			chest = { ["e1a19f27"] = 0, ["11c8cc14"] = 0.003, ["c441e20c"] = 0.003, ["917f47d3"] = 0.004, ["a968f6c6"] = 0.007, ["b0b8830d"] = 0.003, ["1d7862a3"] = 0.007, ["d101d677"] = 0.021 },
		},
		thick = "b96f5915 2f393d64 2f617c6d 7ed8f429 c3b33db2 1be2fd88 011ebbef e6e13a7a 6f8593b6 ee497234 bf7e9978", -- tops the game's own badge sinks into, all their colours
		hips = "bad36614 ccffceef", -- belts with things on the hips, which come through a jacket
		long = "6cd6bc55", -- vests long enough to be over the hips
		bulky = "bf7e9978", -- tops the straps of a bag sink into unless they are as wide as over a jacket
		loose = "", -- colours of these that don't tuck in
	},
}
