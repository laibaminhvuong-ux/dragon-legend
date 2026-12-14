// Winter Festival (0.0.9 Christmas event), Godot only. export_godot_data.mjs applies it after godot_additions.
// Everything event-only carries `event: 'xmas'` and is shown only while godot/rules/season.gd RuleSeason.active('xmas')
// (window below, local date; dev flag `-- --xmas=on|off`). Grandpa Frost, the Frost King (id frost_king, shown as "The Rime King": "Frost" is a canon word the phase-text check rejects), the villagers and the
// frostfawn are original characters; their looks here are placeholders the character pass finishes (Grandpa's and
// the King's follow the approved previews in godot/tools_xmas_preview.gd). The two Frost King phase looks are form_looks
// ids FrostKingStorm / FrostKingCrystal (character pass): until they exist the King fights in his base look and the
// last phase uses the stock Giant look (Fighter.form_look falls back).
// Also here (permanent, not event-gated: it is baked terrain): snow on the hills round Snowpeak Village.

const EVENT = 'xmas';
const ZONE = 'snowpeak_village';
// Snowpeak plaza (town-local m; the main road runs along x 0, the cross road near z 0): from the approved preview
const TREE = {x: -9, z: -9};

// 25 lost gifts spread over Earth: [area, x, z] in that area's local metres. Picked by a probe on the baked planet
// (dry land, gentle slope, not inside a building or collider, not in water); tests/rules/test_xmas_event.gd re-checks.
const GIFT_SPOTS = [
  ['broly_glacier', -203, 194], ['red_ribbon', 10, 112], ['fire_mountain', -44, -314], ['kame_island', 202, 302], ['gero_lab', -34, 147],
  ['gizard_wasteland', 36, 77], ['west_city', 29, -63], ['cell_games', 21, -97], ['babidi_ship', 166, -32], ['pilav_castle', -18, 66],
  ['pepper_village', 5, 135], ['amber_city', 71, -99], ['muscle_tower', -18, 57], ['snowpeak_village', -118, -91], ['fire_mountain', 96, 265],
  ['baaba_palace', 156, 114], ['pepper_village', -124, -545], ['red_ribbon', 108, -424], ['mt_paozu', 81, 152], ['amber_city', -61, 435],
  ['tournament_island', 114, 27], ['gero_lab', 10, -350], ['piccor_castle', -63, -149], ['red_ribbon', -387, -109], ['babidi_ship', -198, -297],
];

// Unlock flags (slot.story.flags) the character pass maps to the five winter outfits + the boss's rare reward.
export const XMAS_FLAGS = {santa_gi: 'xmas_outfit_santa_gi', cozy_sweater: 'xmas_outfit_cozy_sweater', winter_cloak: 'xmas_outfit_winter_cloak',
  ribbon_vest: 'xmas_outfit_ribbon_vest', snowflake_robe: 'xmas_outfit_snowflake_robe', rare: 'xmas_rare_frost_crown'};

function landmarks() {
  const lamps = [];
  for (const z of [-18, -34, -50]) lamps.push({type: 'xmaslamp', x: -4, z, rot: Math.PI / 2}, {type: 'xmaslamp', x: 4, z, rot: -Math.PI / 2});
  const small = (x, z) => [{type: 'xmastree', x, z, scale: 0.5}, {type: 'xmasgifts', x, z, scale: 0.6}];
  return {
    [ZONE]: [{type: 'xmastree', ...TREE}, {type: 'xmasgifts', ...TREE}, {type: 'snowman', x: 5.5, z: -12, rot: -0.5}, ...lamps],
    amber_city: small(-16, 16),          // on the plaza, beside the fountain (the statue is at 18, 18)
    west_city: small(-16, -149),         // West Capital's plaza (its town centre is 0, -165)
    harbor_town: small(7, 24),           // the clearing round the island's centre road
  };
}

const C = (name, look, extra = {}) => ({name, look, style: 'turtle', ...extra});

function characters() {
  return {
    // Placeholder from the preview (tools_xmas_preview.gd grandpa()); the character pass adds hat, coat, sack, staff.
    grandpa_frost: C('Grandpa Frost', {race: 'Human', build: 'Average', face: 'Calm', hair: 'Short', hairRgb: 0xf2f2f0, skin: 0, age: 'elder',
      moustache: 'bushy', beard: 'long', facialHairRgb: 0xf6f6f4, glasses: 'round', glassesRgb: 0xc8a040,
      sculpt: {belly: 0.12, waist: 1.5, back: 1.06, hips: 1.14, height: 0.95, upper_arm: 0.88, forearm: 0.9, calf: 0.92, cheek: 1.08},
      outfit: 'GiantsRobe', outfitRgb: 0xb4161e, outfitParts: {top: 0xb4161e, pants: 0x5a1016, cape: false, collar: 0xf6f4ee, sash: 0x1a1414,
        wrist: 0xf6f4ee, shoes: 0x161212, boot_trim: 0xf6f4ee, skirt: 0xb4161e, skirtLen: 0.52},
      neckwear: 'fur_collar', neckRgb: 0xf6f4ee, hat: 'skullcap', hatRgb: 0xb4161e}),
    // Phase 1 look from the preview (frost_king(1)); phases: FrostKingStorm, then Giant -> FrostKingCrystal.
    frost_king: C('The Rime King', {race: 'Human', build: 'Tall', face: 'Cold', hair: 'ShoulderStraight', hairRgb: 0xe6f6ff, skinHex: 0xa9cfe4,
      eyeRgb: 0x6fe6ff, sculpt: {height: 1.08, shoulders: 1.1, chest: 1.06}, formLooks: {Giant: 'FrostKingCrystal'},
      outfit: 'GiantsRobe', outfitParts: {top: 0x2c4f8e, pants: 0x1c3364, cape: false, collar: 0x9fdcff, sash: 0xbfe8ff, shoes: 0xcfe9f6,
        boot_trim: 0x9fdcff, skirt: 0x1c3364, skirtLen: 0.84}}, {style: 'brawler'}),
    xmas_tamsin: C('Tamsin the Baker', {race: 'Human', female: true, build: 'Average', face: 'Calm', hair: 'Bun', hairRgb: 0x6a3a22, skin: 1,
      outfit: 'CapsuleCorp', outfitRgb: 0xe9dcc3, outfitParts: {pants: 0x5a3a2a, shoes: 0x4a2e1e}, neckwear: 'scarf', neckRgb: 0x2a7a3c}),
    xmas_bram: C('Woodcutter Bram', {race: 'Human', build: 'Muscular', face: 'Smirk', hair: 'Short', hairRgb: 0x8a4a22, skin: 2, moustache: 'bushy',
      facialHairRgb: 0x8a4a22, outfit: 'CraneGi', outfitRgb: 0x8a2a22, outfitParts: {pants: 0x3a3a3e, shoes: 0x2a1e16}, hat: 'skullcap', hatRgb: 0x3a5a3a}),
    xmas_pell: C('Pell the Lamplighter', {race: 'Human', build: 'Slim', face: 'Determined', hair: 'Short', hairRgb: 0x1a1a1e, skin: 0,
      outfit: 'Wayfarer', outfitRgb: 0x2a4a7a, neckwear: 'scarf', neckRgb: 0xe0b040}),
    // A small round winter creature (the cat body with two short pale horns as antlers; character pass may refine it)
    xmas_frostfawn: C('Pip the Frostfawn', {race: 'Human', skin: 0, face: 'Calm', hair: 'None', build: 'Slim', outfit: 'FrostBody',
      skinHex: 0xb07a4a, faceRgb: 0xf4e6cc, eyeRgb: 0x1a1a1a, tail: 'cat', sculpt: {head_w: 1.1, head_h: 1.1}, costume: ['cat_body', 'oni_horns']},
      {scale: 0.55, style: 'speedster'}),
  };
}

function npcs() {
  const at = (x, z, rot = 0) => ({zone: ZONE, x, z, rot, event: EVENT});
  return [
    {id: 'grandpa_frost', who: 'grandpa_frost', ...at(-6, -11.6, 2.5)},
    {id: 'xmas_tamsin', who: 'xmas_tamsin', ...at(9, 20, Math.PI)},
    {id: 'xmas_bram', who: 'xmas_bram', ...at(-20, 6, Math.PI / 2)},
    {id: 'xmas_pell', who: 'xmas_pell', ...at(5, -40, -Math.PI / 2)},
    // lost in the snowy hills during the search, then back in the village beside Grandpa
    {id: 'xmas_frostfawn_lost', who: 'xmas_frostfawn', ...at(-150, 120, 1.2), afterStep: ['xmas_3_fawn', 0], before: 'xmas_3_fawn'},
    {id: 'xmas_frostfawn', who: 'xmas_frostfawn', ...at(-3.8, -13.2, 2.8), after: 'xmas_3_fawn'},
    {id: 'frost_king', who: 'frost_king', ...at(0, 150, Math.PI), boss: true, after: 'xmas_4_gifts', before: 'xmas_5_frost_king',
      // story boss phases (RuleCombat.boss_phase, same row shape as godot_additions storyBossPhases): x1.25 damage at most
      phases: [{at: 1, name: 'Opening', damage: 1, speed: 1},
        {at: 0.66, form: 'FrostKingStorm', damage: 1.12, speed: 1.06, name: 'Storm Armour', text: 'The Rime King calls the blizzard: Storm Armour!'},
        {at: 0.33, form: 'Giant', damage: 1.25, speed: 1.0, name: 'Crystal Colossus', text: 'The Rime King freezes into a crystal colossus!'}]},
  ];
}

function quests(spots) {
  const q = (id, title, after, offer, done, steps, rewards) => ({id, saga: 'Winter Festival', title, giver: 'grandpa_frost', level: 1,
    after: after ? [after] : [], event: EVENT, offer, done, steps, rewards});
  const back = text => ({type: 'talk', npc: 'grandpa_frost', text: text ?? 'Return to Grandpa Frost'});
  const ornaments = [[-30, -20], [24, -28], [-26, 34], [30, 26], [2, 62]].map(([x, z]) => ({x, z}));
  return [
    q('xmas_1_deliveries', 'Gifts for the Village', null,
      'Ho, traveller! My sleigh lost a runner on the pass and the village gifts are late. Would you carry three of them for me?',
      'Every door in Snowpeak has its present. You have quick feet and a kind heart!',
      [{type: 'talk', npc: 'xmas_tamsin', text: 'Bring Tamsin the Baker her gift', reply: 'A new rolling pin, carved from pine! Tell Grandpa the first gingerbread is his.'},
        {type: 'talk', npc: 'xmas_bram', text: 'Bring Woodcutter Bram his gift', reply: 'Mittens! My old pair had more holes than wool. Thank you, friend.'},
        {type: 'talk', npc: 'xmas_pell', text: 'Bring Pell the Lamplighter his gift', reply: 'A tin of lamp oil that smells of cinnamon. The plaza will glow all night.'},
        back()],
      {xp: 'levels:1', zeni: 5000, flags: ['xmas_outfit_cozy_sweater']}),
    q('xmas_2_tree', 'Light the Plaza Tree', 'xmas_1_deliveries',
      'The big fir in the plaza is missing its glass ornaments. The wind scattered five of them round the village. Find them?',
      'There! Every branch shining. Now it really feels like the festival.',
      [{type: 'collect', zone: ZONE, item: 'ornament', counter: 'Ornaments', spots: ornaments, text: 'Find 5 scattered tree ornaments'},
        {type: 'reach', zone: ZONE, x: TREE.x, z: TREE.z + 5, r: 5, text: 'Hang the ornaments on the plaza tree'},
        back()],
      {xp: 'levels:1', zeni: 8000, flags: ['xmas_outfit_ribbon_vest']}),
    q('xmas_3_fawn', 'The Runaway Frostfawn', 'xmas_2_tree',
      'Pip, my little frostfawn, bolted into the hills when the ice storm cracked. He is small and round and very shy. Please bring him home.',
      'Pip! You rascal. Thank you, traveller. He has not left my side since.',
      [{type: 'talk', npc: 'xmas_frostfawn_lost', text: 'Find Pip the Frostfawn in the snowy hills', reply: '(Pip shivers, sniffs your hand and trots after you.)'},
        back('Bring Pip back to Grandpa Frost')],
      {xp: 'levels:1', zeni: 10000, flags: ['xmas_outfit_winter_cloak']}),
    q('xmas_4_gifts', 'The Lost Gifts', 'xmas_3_fawn',
      'Worse news: the storm tore my gift sack open over the whole world. Twenty-five presents, glowing red so you can spot them. Will you find them all?',
      'All twenty-five! The children of the world will have their festival. But that storm was no accident...',
      [{type: 'collect', zone: ZONE, item: 'gift', counter: 'Gifts', spots, text: 'Find the 25 lost gifts across Earth'}, back()],
      {xp: 'levels:2', zeni: 25000, flags: ['xmas_outfit_santa_gi']}),
    q('xmas_5_frost_king', 'The Rime King', 'xmas_4_gifts',
      'The Rime King! He froze the pass and scattered my gifts to put out the festival lights. He waits on the ridge north of the village. Stop him!',
      'The storm is breaking and the lights are back. Snowpeak owes you its festival. Here, a gift from his own crown.',
      [{type: 'defeat', enemy: 'frost_king', zone: ZONE, x: 0, z: 150, r: 12, count: 1, enemyLevel: 'player', text: 'Defeat the Rime King on the north ridge'},
        back()],
      {xp: 'levels:3', zeni: 50000, flags: ['xmas_outfit_snowflake_robe', 'xmas_rare_frost_crown']}),
  ];
}

// Permanent: the hills round Snowpeak are snowy (they were grass outside the village). The planet countryside gets a
// snow field (RulePlanet.surface_at: snow on gentle ground, rock on steep), the village's own ground keeps snow on
// slopes up to snowSlope (RuleZone.surface_at; 0.78 was rock on every hill in the village's blend).
function snowpeakSnow(zones, planets) {
  zones[ZONE].terrain.snowSlope = 0.3;
  planets.earth.base.snow = [{x: -550, z: 1350, r: 700, edge: 160, slope: 0.3}];   // wide: the hills seen from the village rise far to the north
}

export function applyXmasEvent(tables) {
  const out = {...tables, zones: structuredClone(tables.zones), planets: structuredClone(tables.planets), npcs: structuredClone(tables.npcs),
    quests: structuredClone(tables.quests), characters: structuredClone(tables.characters), narrative: structuredClone(tables.narrative)};
  snowpeakSnow(out.zones, out.planets);
  for (const [id, c] of Object.entries(characters())) { c.look.faceSeed = id; out.characters[id] = c; }
  for (const n of npcs()) if (!out.npcs.some(v => v.id === n.id)) out.npcs.push(n);
  const regions = Object.fromEntries(out.planets.earth.regions.map(r => [r.zone, r]));
  const spots = GIFT_SPOTS.map(([zone, x, z]) => {
    if (!regions[zone]) throw new Error(`xmas gift spot in ${zone}: not an Earth area`);
    return {zone, x, z};
  });
  for (const q of quests(spots)) if (!out.quests.some(v => v.id === q.id)) out.quests.push(q);
  // Frost King phase looks from the approved preview (tools_xmas_preview.gd _form_looks): placeholders until the character
  // pass adds its own (an entry it adds earlier in the pipeline wins). Crystal: the Giant path's x3 scale.
  out.form_looks = structuredClone(tables.form_looks);
  out.form_looks.FrostKingStorm ??= {hair: {style: 'same', color: 0xbff8ff, glow: 0.5}, eyes: 0x7ff6ff, skin: 0x86b4d4,
    aura: {color: 0x2ac8ff, core: 0xd8faff, size: 0.9, flicker: 0.9, sparks: 2, sparkColor: 0xc8f6ff, motes: 0xe8fcff}};
  out.form_looks.FrostKingCrystal ??= {scale: 3, hair: {style: 'same', color: 0xf4fdff, glow: 0.4}, eyes: 0xe8ffff, skin: 0xd4eefc,
    aura: {color: 0x8adcff, core: 0xf0fcff, size: 0.62, flicker: 0.25, sparks: 0, motes: 0xffffff, style: 'calm'}};
  Object.assign(out.narrative.item_names, {gift: 'a lost gift', ornament: 'a tree ornament'});
  // guide: what the guild's Event Map (godot/ui/event_map.gd) shows and where its Go button points (Grandpa's spot)
  const guide = {zone: ZONE, x: -6, z: -11.6, npc: 'grandpa_frost', start: 'Talk to Grandpa Yule by the big tree in Snowpeak Village',
    description: "A storm has scattered Grandpa Yule's gifts across Earth and blown the lights out in Snowpeak. Help the village get its festival back, then stop the Rime King on the north ridge.",
    rewards: ['Five winter outfits', 'A rare prize from the Rime King', 'Zeni and XP for every chapter'],
    // route + news: the title screen's Events panel (godot/ui/event_map.gd EventMap.info)
    route: "Snowpeak Village is in Earth's snowy north. Fly there from Amber City, ask a travel pilot, or use Instant Transfer once you've been there.",
    news: ['The festival runs from Dec 15 to Jan 6.', 'Five winter outfits to earn, plus a rare prize from the Rime King.',
      'The Rime King waits on the north ridge for the last fight.', "The festival is pinned on the Adventurers' Guild map in Amber City."]};
  out.events = {[EVENT]: {name: 'Winter Festival', from: [12, 15], to: [1, 6], landmarks: landmarks(), flags: XMAS_FLAGS, guide}};
  return out;
}
