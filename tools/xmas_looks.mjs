// Winter Festival character pass (0.0.9, task X2), Godot only. export_godot_data.mjs applies it AFTER xmas_event.mjs
// (X1's world/quest file) so these looks replace its placeholders. Parts: godot/characters/xmas_parts.gd (gear ids),
// characters/skirt.gd (outfitParts coat), fx/aura.gd (aura style "ice"). Every design here is original.
//   - five winter outfits for players (outfits.gd ids), owned through the existing unlock path: each one is added to
//     rewards.outfits of the festival quest that sets its unlock flag (events.xmas.flags), hidden until then
//     (unlock 'event': not a starter, not in the shop);
//   - the festival elder's and the winter king's looks + the king's two phase looks (form_looks);
//   - display names: "Frost" is a canon name in names.json (RuleRuntime.rename_text turns it into "Frosk" in every
//     emitted text and the boss-phase canon check rejects it). X1 shows the king as "The Rime King"; the elder shows
//     as "Grandpa Yule" (swapped here in every festival text; ids stay grandpa_frost / frost_king). The Frost King
//     patterns stay as a fallback.

const NAMES = [[/\bGrandpa Frost\b/g, 'Grandpa Yule'], [/\b[Tt]he Frost King\b/g, 'King Rimehallow'], [/\bFrost King\b/g, 'King Rimehallow']];

// flag key (events.xmas.flags) -> outfit id; display names
const OUTFITS = {
  santa_gi: ['FestiveGi', 'Festive Gi'],
  cozy_sweater: ['CozySweater', 'Cozy Sweater'],
  winter_cloak: ['WinterCloak', 'Winter Cloak'],
  ribbon_vest: ['RibbonVest', 'Gift-Ribbon Vest'],
  snowflake_robe: ['SnowflakeRobe', 'Snowflake Robe'],
};

const WHITE = 0xf6f4ee;

function grandpa() {
  return {race: 'Human', build: 'Average', face: 'Calm', hair: 'Short', hairRgb: 0xf2f2f0, skin: 0, age: 'elder',
    moustache: 'bushy', beard: 'long', facialHairRgb: WHITE, faceMarks: ['cheek_circles'], markRgb: 0xe8908a,
    glasses: 'round', glassesRgb: 0xc8a040,
    sculpt: {neck: 0.95, shoulders: 0.98, belly: 0.12, waist: 1.5, back: 1.06, hips: 1.14, height: 0.95, upper_arm: 0.88, forearm: 0.9, calf: 0.92, cheek: 1.08},
    // straight knee-length coat with a split front and fur trim (Skirt coat), belt + gold buckle, fur collar
    outfit: 'GiantsRobe', outfitRgb: 0xb4161e,
    outfitParts: {top: 0xb4161e, pants: 0x5a1016, cape: false, wrist: WHITE, shoes: 0x161212, boot_trim: WHITE, laces: 0x161212,
      coat: 0xb4161e, coatTrim: WHITE, skirtLen: 0.5, cloth: 1.0},
    neckwear: 'fur_collar', neckRgb: WHITE,
    costume: ['santa_hat', 'coat_belt', 'gift_sack', 'frost_staff']};
}

function frostKing() {
  return {race: 'Human', build: 'Tall', face: 'Cold', hair: 'ShoulderStraight', hairRgb: 0xe6f6ff, skinHex: 0xa9cfe4, eyeRgb: 0x6fe6ff,
    sculpt: {height: 1.08, shoulders: 1.1, chest: 1.06},
    outfit: 'GiantsRobe', outfitParts: {top: 0x2c4f8e, pants: 0x1c3364, cape: false, collar: 0x9fdcff, sash: 0xbfe8ff, shoes: 0xcfe9f6,
      boot_trim: 0x9fdcff, skirt: 0x1c3364, skirtLen: 0.84},
    // phase 1: ice crown, long cape with a fur mantle, ice sceptre (costume pieces = robe: the phase looks hide them)
    costume: ['ice_crown', 'royal_cape', 'ice_sceptre'],
    formLooks: {Giant: 'FrostKingCrystal'}};
}

// Phase 2 (storm armour) and phase 3 (crystal giant, through the Giant size path: scale 3).
const FORM_LOOKS = {
  FrostKingStorm: {hair: {style: 'same', color: 0xbff8ff, glow: 0.5}, eyes: 0x7ff6ff, skin: 0x86b4d4, chitin: 0x16264e, robeOff: true,
    gear: ['ice_crown', 'icicle_horns', 'shoulder_crystals', 'ice_wings', 'ice_shards'],
    aura: {color: 0x2ac8ff, core: 0xd8faff, size: 0.9, flicker: 0.9, sparks: 2, sparkColor: 0xc8f6ff, motes: 0xe8fcff}},
  FrostKingCrystal: {scale: 3, hair: {style: 'same', color: 0xf4fdff, glow: 0.4}, eyes: 0xe8ffff, skin: 0xd4eefc, chitin: 0xe8f6ff, robeOff: true,
    gear: ['crystal_crown', 'crystal_plates', 'crystal_halo'],
    aura: {style: 'ice', color: 0x8adcff, core: 0xf0fcff, size: 0.62, flicker: 0.25, sparks: 0, motes: 0xffffff}},
};

const rename = s => NAMES.reduce((t, [re, to]) => t.replace(re, to), s);
// every string inside an event row (quests, npcs phases, ...) gets the display-name swap
const renameDeep = v => typeof v === 'string' ? rename(v) : Array.isArray(v) ? v.map(renameDeep)
  : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, renameDeep(x)])) : v;

export function applyXmasLooks(tables) {
  const ev = tables.events?.xmas;
  if (!ev) return tables;
  const out = {...tables, characters: structuredClone(tables.characters), quests: structuredClone(tables.quests), npcs: structuredClone(tables.npcs),
    outfits: structuredClone(tables.outfits), outfit_order: [...tables.outfit_order], form_looks: {...structuredClone(tables.form_looks), ...structuredClone(FORM_LOOKS)}};
  for (const [id, look] of [['grandpa_frost', grandpa()], ['frost_king', frostKing()]]) {
    if (!out.characters[id]) continue;
    out.characters[id].look = {...look, faceSeed: id};
  }
  for (const c of Object.values(out.characters)) if (c?.name) c.name = rename(c.name);
  out.quests = out.quests.map(q => q.event === 'xmas' ? renameDeep(q) : q);
  out.npcs = out.npcs.map(n => n.event === 'xmas' ? renameDeep(n) : n);
  for (const [key, [id, name]] of Object.entries(OUTFITS)) {
    const flag = ev.flags[key];
    if (!flag) throw new Error(`xmas outfit ${id}: no unlock flag ${key} in events.xmas.flags`);
    out.outfits[id] = {id, name, starter: false, races: null, unlock: 'event', price: null, flag};
    if (!out.outfit_order.includes(id)) out.outfit_order.push(id);
    for (const q of out.quests) {
      const r = q.rewards;
      if (q.event === 'xmas' && r?.flags?.includes(flag)) r.outfits = [...new Set([...(r.outfits ?? []), id])];
    }
  }
  return out;
}
