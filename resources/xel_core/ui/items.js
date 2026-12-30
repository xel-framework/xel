/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Painted pictures of items, all on one sheet (items.webp, 13 in a row). An item has the one of its own name, or one below.
// Where they come from: README.md, Licence and credits. An item without one keeps its drawing of icons.js.
'use strict';

const SHOTS = {
  across: 13,
  down: 12,
  names: `ammo_launcher ammo_mg ammo_pistol ammo_revolver ammo_rifle ammo_rocket ammo_shotgun ammo_smallgame ammo_smg ammo_sniper
    ammo_spear ammo_tactical apple bandage bass bat beer binoculars bracelet bread bulletproof_vest burger cash casino_chip
    chem_base chem_binder chem_catalyst chem_solvent chili chips chocolate coal_ore coca_paste coffee coke cola copper_ore
    copperbar crowbar defib diamondring donut duffelbag earrings ecstasy empanada energydrink evidencebag fish fishingrod
    flashbang flashlight flyer gemstone ginger glasses gloves gold_ore goldbar goldchain goldwatch golfclub grenade grouper
    grow_fertiliser grow_pot grow_rack grow_water handcuffs hat helmet holosight honey hotdog idcard iron_ore ironbar jerrycan
    key knife koi lab_bench lab_mixer lab_stove launcher_boomer launcher_hat lighter lockpick machete markedbills mask medkit
    meth mint_leaves molotov oldboot orange outfit parcel phone phone_blue phone_classic phone_edge phone_pro phone_slim pickaxe
    piercing pistol pistol_old pistol_small proteinbar radio reddot repairkit revolver rifle_ak rifle_m4 rifle_wood ring
    robbery_jewels rope sandwich sardine scrap sea_salt seaweed shotgun sledgehammer smg snapper sniper soda stickybomb stone
    stungun_shocker sugar_cubes suppressor tarpon tuna vanilla watch water weed weed_bud weed_seed`.split(/\s+/),
  long: [1, 1.6, 1.6, 1.4, 1, 2, 1.7, 1.3, 1.4, 1, 2.3, 1, 1.1, 1.4, 2.1, 1.7, 1, 1, 1.7, 2, 1, 1.6, 1.8, 1.5, 1, 1, 1, 1, 1, 1, 2,
    1.2, 1.6, 1, 1, 1, 1.2, 1.6, 2.6, 1, 1, 1, 1.6, 1, 1, 2.5, 1, 1, 2.2, 2.3, 1, 1.6, 1, 1.5, 2.3, 3.2, 1, 1.2, 1.6, 1, 1,
    2.3, 1, 1.8, 1, 1.1, 1, 1, 2.3, 1.9, 1, 1.1, 1, 1.9, 1.5, 1.2, 1.6, 1, 1, 1.6, 2.3, 1, 1, 1, 2.7, 2.1, 1.2, 1.4, 1.8, 1.4,
    1.3, 1.2, 1, 1, 1, 1, 1, 1.1, 1, 1, 1, 1, 1, 1, 1, 1.4, 1.2, 1.7, 1.6, 1.3, 1.9, 1, 1.9, 1, 1.9, 3.2, 3, 5.3, 1, 1, 1,
    1.6, 3, 1, 1, 1, 4.6, 1.6, 1.8, 1.9, 2.7, 1, 1.6, 1.2, 1.3, 1, 1.9, 2.4, 2.2, 1, 1, 1, 1, 1, 1],
  same: {
    bass: 'fish_largemouth fish_rockbass fish_striped fish_bluegill fish_sunfish fish_pickerel',
    bracelet: 'wear_bracelet',
    coal_ore: 'charcoal',
    fish: 'fish_drum fish_grunt fish_permit fish_porgy fish_spadefish fish_damselfish fish_snook fish_yellowtail fish_chubsucker',
    flashlight: 'gunlight',
    glasses: 'wear_glasses',
    gloves: 'wear_gloves',
    goldbar: 'robbery_goldbar',
    goldchain: 'wear_neck',
    grouper: 'fish_goliath fish_catfish fish_snakehead',
    grow_water: 'watersample',
    hat: 'wear_hat',
    koi: 'fish_koi',
    launcher_boomer: 'launcher_glr40',
    mask: 'wear_mask',
    piercing: 'wear_piercing',
    pistol: 'pistol_es18 pistol_k17 pistol_k17auto pistol_drx pistol_kalinga',
    pistol_old: 'pistol_1922',
    pistol_small: 'pistol_nipper',
    revolver: 'revolver_38 revolver_wcr1 revolver_mustang revolver_morgan revolver_akulus',
    rifle_ak: 'rifle_kz59 rifle_hind rifle_heathen rifle_vfg1',
    rifle_m4: 'rifle_556 rifle_fra rifle_w22 rifle_m306 rifle_m306tmr',
    rifle_wood: 'rifle_w14 rifle_mediator',
    ring: 'wear_ring',
    sardine: 'fish_herring fish_mackerel',
    shotgun: 'shotgun_moreland shotgun_gorse shotgun_longshot shotgun_shortstraw shotgun_drifter shotgun_hobo shotgun_az1200 shotgun_verro shotgun_super400 shotgun_comshot shotgun_kvga12',
    smg: 'smg_w10 smg_type9 smg_vf5 smg_vf5c smg_dw9 smg_dsg smg_vatra smg_pd90',
    snapper: 'fish_hogfish fish_parrotfish',
    sniper: 'rifle sniper_sm69 sniper_sms01 sniper_ffsr sniper_ff50',
    tarpon: 'fish_barracuda fish_cobia',
    tuna: 'fish_amberjack fish_bluefin fish_yellowfin fish_mahimahi',
    watch: 'wear_watch',
  },
};
const SHOT_OF = new Map(SHOTS.names.map((name, i) => [name, i]));
for (const [name, items] of Object.entries(SHOTS.same)) for (const item of items.split(' ')) SHOT_OF.set(item, SHOT_OF.get(name));

// Its picture, or nothing.
function itemShot(name) {
  const i = SHOT_OF.get(String(name ?? ''));
  if (i === undefined) return null;
  const span = document.createElement('span');
  span.className = 'icon shot';
  span.setAttribute('aria-hidden', 'true');
  span.style.setProperty('--long', SHOTS.long[i]); // how much wider than high
  span.style.backgroundPosition = `${((i % SHOTS.across) / (SHOTS.across - 1)) * 100}% ${(Math.floor(i / SHOTS.across) / (SHOTS.down - 1)) * 100}%`;
  return span;
}
