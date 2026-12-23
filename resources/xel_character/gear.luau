-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Teeth, vests, belts, badges and bags. Written by tools/gear.mjs: change that, not this.
-- Each was put on somebody in the game. The teeth were not seen, behind closed lips.

Gear = {
	m = {
		parts = {
			teeth = { "00d6f2f3", "103f110a", "1206e4ae", "16991e77", "2295b5b7", "2d741b98", "3cc7ea1b", "43779dc5", "4fde31a8", "5da04d2c", "6879209b", "6c9b9707", "7a543278", "7cacc789", "80f6c29c", "8a2c059b", "8c6680be", "94dcfbe3", "97f1a126", "9af3fb2e", "9c0aaf47", "9e1a2425", "a50c87dc", "b135f940", "c2f0d410", "c9286479", "d4b57916", "eb9ba6e2", "ebf3bfdf", "eddea102", "ef7d363a", "fe5b73e7", "ffca4035" },
			grillz = { "052bb0d0 11e6c54d 27daf62e 3fc7a60f 9cb0eab2 ad01c06a b29f0bb8", "0fa41322 ead5f724" },
			vest = { "32e13df1", "6a2f99fe", "55361623 cd651598", "5432de98 81b5e051 a49208a6", "03fc7fc1 2a434c52 3cb0712c 45be4a85 63eebfa8 82c4094b 858eaa22 92501c6a a51741f8 cf6b169f e11d3a03 fc1a65c3", "39a91d80 42ff1758 67f39f31 8c81e84d", "3754f40b 5eeafd66 e3b5bbc2", "0ee1c578 376eb31c 5599fb5b 7e14276e 89c2df2b 95abba1e c4132fdc" },
			belt = { "82e277db bb95c020", "0240779a 24844eac 90db9e48", "d7c598c2", "918a3c27", "03b49e0f e15b1709", "54c397b0", "997b6a37" },
			badge = {},
			bag = { "23a7d962 d28a15ab" },
		},
		states = {},
		street = { -- only one of the street people has these: the setting `street`
			grillz = [[
@1 389be102
@2 647ce23e
@1 ce708cad
@2 e0a2b111
@3 e7f6f249 @4 24f6e337 @2 d1ed592e @1 191f88b9
@5 02cf98f2 0cb5baeb @2 510e8451 c9c7686d ddceccad @6 93275639
@3 197cce57 8bd687e8 @7 f7b9c418 @2 59e2279d @6 2b41bb25
]],
			vest = [[
@8 63e05668
@9 9a99d035
]],
			belt = [[
@10 1a41afc3 3c498c2d 41a9d17b 52d5da50 83a35ae5 @11 3edede75 f3b8a459 @12 fe47417c
@13 30d44776 @14 ce15c612
@15 c734f786 @16 29a24049 @17 744ada69 @13 e5f933dd @18 0b285448 @19 4d969da3 7296107c
@20 e5e048a3 @6 56516175 89648f6c a346f846
@21 26c7df6d 3e5592e2 46828169 49cb1f9c 49d71775 5fdf1f4f 6f9324cb a8243ea4 b8463f2b e2827e36 @22 142c98e2 @23 dd21780c
@22 03fd6c1a 0b099dbe 4d37f5e4 67d4c6ed c5499d8d e918956a f5297aad
@24 92a95c79 @25 5c4f945a @26 9ef2750b c2510628 dfc0da01 f6b7d65f
@27 7627cf26 @28 06a85376
@19 ab0d5a6c e1ddc47b e96031c0
@29 c46c85fa
@30 e116b50c
@24 edbe13ee
]],
			badge = [[
@31 9a7c4618
@32 17b575d5 554f9cd0
@33 0d7cb202 @34 53c85e5f @35 2ee324b7
@36 67cf530e @37 8d2b1dc5 @38 9d84be78
@39 341c223b 3dd3e5f9 f922673b
@39 3a50b78d e17ba561
@40 2f808daf
@41 4c3dadd3
@42 676a642c
@43 c20b4f33
@44 c2b4dda2
@45 c3b1f79f
@46 ca781b2a
@47 d50a1a4f
@48 d514e60a
@47 e6fabe30
]],
			bag = [[
@49 3202c3e8
@49 3f06a5af
@49 4dae84cd
@49 846ee34e e1cddb95
]],
			donors = [[
d224e0da84676162
724abb11bf7f968f
28a737e2064ed4dc
5811c7659f82fbab
1535286548f31f9b
bc9ff63ece77db3c
3276f5c8fe1c1571
0c97856545cc05f1
3282ac605a54387e
562f1c8b273bbe42
939e9a80fe0701d5
f4efa315032d7c0a
68db25f75050b20c
932b9be7de2f92f8
259b29e87849afee
2dc8b5a4bd0c556b
4f7f22ed2a21d0a6
9bf5447492aeefe2
c6781efa67d2dae7
575ab5e9b00466e4
638a89a1f420648d
7a6604249727b63f
b26401e5d74a3eaf
052c28dd4e645be0
344fa2b9a6aea164
4fa07d230e619966
3e66882a045e8fc4
bad2d44a1c5b52fb
f409f72cee49ede6
604bdcad272422b4
19bb042a267e2a4f
24fdb1d481f8d0ee
0e08d3b4e1d1bd35
6d7137fe5ba42a8b
96146f1ca3588219
350eec4e368cd615
48fa43a3052a9f80
e91a0b195db4537f
38f72c4759165f35
bc5f27fd146c4dc7
14d45c85ef35f23e
0919d05fdcaf3819
083aaead01243a3c
d958ff6a147a4dfc
6dbea7e6647e3173
805b0bb8d215893f
228c23c0ed1ed974
fb38739e1536b27f
ac3482c95bd9c551
]],
		},
	},
	f = {
		parts = {
			teeth = { "00d6f2f3", "103f110a", "1206e4ae", "16991e77", "2295b5b7", "2d741b98", "3cc7ea1b", "43779dc5", "4fde31a8", "5da04d2c", "6879209b", "6c9b9707", "7a543278", "7cacc789", "80f6c29c", "8a2c059b", "8c6680be", "94dcfbe3", "97f1a126", "9af3fb2e", "9c0aaf47", "9e1a2425", "a50c87dc", "b135f940", "c2f0d410", "c9286479", "d4b57916", "eb9ba6e2", "ebf3bfdf", "eddea102", "ef7d363a", "fe5b73e7", "ffca4035" },
			grillz = { "2d949f89" },
			vest = { "05a365a9 24fa27f3 a722a573 cba8f54a ed65b1f8 f6b59a13", "156cf7e4 39fc8baa 47ac5d37 4f08b5c2 5c535057 aa9decef df546b39", "1b3f8f56 3d0cd781", "4336720c fcf85606" },
			belt = { "b4b62931", "bad36614 ccffceef" },
			badge = {},
			bag = { "1f0413a1 a31df94a" },
		},
		states = {},
		street = { -- only one of the street people has these: the setting `street`
			belt = [[
@1 b6c3c920
@2 17088c72 f985bb3f
@3 1b069848 5011112b 60d0c836 724c33d6 74307ddd f50ee0e8 @4 9cfcb00e acb84e77 d55a8ad6 @5 a73a2055 a810af53 @6 46b20ee1 533ca1d4 6f6d8315 994ec140 @7 6cb787f1 77936551 b98e0b78 @8 1318099f 99c73556
@9 d50249fd @10 06d14b15 818b88a5 @11 1daab031 b3722a58 efefe0cd @12 cc18a7c8 @13 0769974b 2b571c01 94b0f9cf bf781927 @5 d83ffcb6
@14 f51add9f @15 0934fec2 2bc75848 a52e2212 bfc8679d d6a0bae9 ef5fe514 @16 a43ceada @7 423bcc6c 6f1f9fdd @17 860ebcec a9a3612c
@18 60dc107a 7563e648 d464147a
@19 2069fb93
@19 1cd3b40f
]],
			badge = [[
@20 cdce5a3e
@21 b5cbfcc0
@22 42f8f0de @23 6efb7834
@24 4d64dcd4
@25 016fbb99
@26 11a95c0c
@27 35b4aff7
@28 48fe568a
@29 58c1c070
@30 68125c25
@31 77916505
@32 7ef34273
@33 a3982608
@34 aad61a44
@35 b6954bfe
@36 e5f784a9
@37 eab03433
]],
			bag = [[
@38 2d717649
@38 99de687d
@38 be75df73
@38 54e36b26
]],
			donors = [[
2150be95d2792715
1fbf3726a9b86031
34ac974d6ddd663e
3e2b31c15c7bd04d
97b7f23250c42101
9a3a5aaaee35d3e4
c6ed32e34fa2199e
ef9bb1ae64c02bea
1b54c97181c1bdd8
4f33141a79ca42d0
6f1eb9300a003ecc
787f728a096f4223
91334e6cfc9140cf
6d5cf699af0cdd65
a2ba3ccb97f41210
bd770653856867a6
fbc6586561543e14
2565ff1b35c166f7
12cd96ff8452592a
8b7c3775d51ad4d4
1a9f44711fcc6bce
212d3bab98251ffb
9b6f23983acbef8a
1790f600f07b321b
cd43f95909c75ebe
51e85dcde2e476a1
9fe46b49f4d9a5ea
36cb5213a45139f9
6b3726ae056e0a24
41333c635034c573
1d37423fbf83f041
72ead83e260c5ace
21ada89b44b3b02c
e0d227a44387b3e9
1dbef8dde258d670
027e03fe868f7130
cd6de0990eee91c2
385281377a844a28
]],
		},
	},
	-- Jackets of the street people that the game counts as vests: one or the other.
	vests = "0a366b46 20bd8eb6 22887958 363c369b 36f93df2 4012f4be 4c10e248 6d7e4ab4 7bd81ed9 7be93d71 888e416d 8996ba56 8b1e35e0 9ec9cd82 a63b3c2d ab4aad24 afd8aa88 b6190f0c b9845101 c361c738 c6c3585d d543e190 e4e69d15 e5eb1363 e6dbb01b ea59d65e f15df5ea fafc9dae",
	-- What the police wear: the setting `police`.
	police = "016fbb99 03b49e0f 05a365a9 0a366b46 0d7cb202 0ee1c578 11a95c0c 17b575d5 1cd3b40f 2069fb93 20bd8eb6 22887958 24fa27f3 2ee324b7 2f808daf 32e13df1 341c223b 35b4aff7 363c369b 36f93df2 3754f40b 376eb31c 3a50b78d 3dd3e5f9 4012f4be 42f8f0de 4336720c 48fe568a 4c10e248 4c3dadd3 4d64dcd4 53c85e5f 5432de98 554f9cd0 5599fb5b 58c1c070 5eeafd66 676a642c 67cf530e 68125c25 6efb7834 77916505 7bd81ed9 7e14276e 7ef34273 81b5e051 888e416d 8996ba56 89c2df2b 8b1e35e0 8d2b1dc5 95abba1e 9a7c4618 9d84be78 9ec9cd82 a3982608 a49208a6 a722a573 aad61a44 ab4aad24 afd8aa88 b5cbfcc0 b6190f0c b6954bfe b9845101 c20b4f33 c2b4dda2 c361c738 c3b1f79f c4132fdc c6c3585d ca781b2a cba8f54a cdce5a3e d50a1a4f d514e60a d543e190 e15b1709 e17ba561 e3b5bbc2 e4e69d15 e5eb1363 e5f784a9 e6dbb01b e6fabe30 ea59d65e eab03433 ed65b1f8 f15df5ea f6b59a13 f922673b fafc9dae fcf85606",
}
