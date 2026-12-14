// Adventurers' Guild hall + Event Map (Godot only; export_godot_data.mjs applies it last). Every design here is original.
//   - table `guild`: the hall landmark (built by godot/world/landmarks_guild.gd), placed at runtime by RuleZone like the
//     festival decorations, so Earth's baked terrain keys stay the same; the map table spot that opens the Event Map.
//   - the guild master NPC (character + npc row + ambient line) inside the hall.
//   - events.rift: the Rift Patrol story as an always-open event (no date window), so the Event Map lists it.
// Each event's `guide` (zone, x, z, npc, start, description, rewards) is what the Event Map shows and where its Go
// button points; the Winter Festival's guide lives in tools/xmas_event.mjs with the rest of that event.

const ZONE = 'amber_city';
// Amber City's south-west plaza corner (town-local m): free of the city's towers (nearest at -25,-45 and -47,-23),
// clear of the two main roads. Front (local +z) faces the main road on x 0, where arrivals walk in from the south.
const HALL = {type: 'guildhall', name: "Adventurers' Guild", x: -24, z: -23, rot: Math.PI / 2};
// Hall-local to area-local (rotation about y by HALL.rot): the map table sits at hall-local (0, -0.5).
const local = (lx, lz) => ({x: HALL.x + lx * Math.cos(HALL.rot) + lz * Math.sin(HALL.rot), z: HALL.z - lx * Math.sin(HALL.rot) + lz * Math.cos(HALL.rot)});
const round = p => ({x: Math.round(p.x * 100) / 100, z: Math.round(p.z * 100) / 100});

export function applyGuildHall(tables) {
  const out = {...tables, characters: structuredClone(tables.characters), npcs: structuredClone(tables.npcs),
    narrative: structuredClone(tables.narrative), events: structuredClone(tables.events ?? {})};
  out.characters.guild_master = {name: 'Guildmaster Hesper Kade', style: 'brawler', look: {race: 'Human', female: true, build: 'Muscular',
    face: 'Smirk', hair: 'SidePonytail', hairRgb: 0x7a4a2e, skin: 1, eyeRgb: 0x3a6a4a, sculpt: {shoulders: 1.06, height: 1.02},
    outfit: 'Wayfarer', outfitRgb: 0x24594a, outfitParts: {pants: 0x3e2e22, shoes: 0x2a1c14}, neckwear: 'scarf', neckRgb: 0xd8a640,
    hat: 'bandana', hatRgb: 0x7a2a22, costume: ['eyepatch'], faceSeed: 'guild_master'}};
  const master = round(local(4.6, 1.6));
  if (!out.npcs.some(n => n.id === 'guild_master')) out.npcs.push({id: 'guild_master', who: 'guild_master', zone: ZONE, ...master, rot: HALL.rot});
  out.narrative.ambient.guild_master = 'Welcome to the Guild. Every event in the world is pinned on that map table. Pick one and I will point you the right way.';
  out.guild = {name: HALL.name, zone: ZONE, landmark: HALL, map: {...round(local(0, -0.5)), r: 3.2}, master: 'guild_master'};
  out.events.rift = {name: 'Rift Patrol', kind: 'story', unlock: 'rift', guide: {zone: 'time_nexus', x: 0, z: 30, npc: 'rift_recruiter',
    start: 'Talk to Archivist Tem, who waits beside every travel pilot',
    description: 'Cracks in time are letting old enemies back into the world. Archivist Tem gathers fighters at the Time Nexus for fifteen missions over four arcs.',
    rewards: ['A Hero Card for each first clear', 'Prismatic cards for three-star clears', 'Big XP and zeni'],
    locked: 'Opens once you finish the main story.',
    route: 'Finish the main story first. Then talk to Archivist Tem beside any travel pilot, or enter the Time Nexus from the Event Map.',
    news: ['The fifteen missions now tell one story, The Unwound Hours.', 'After a clear, Continue story starts the next chapter wherever you are.',
      'Story scenes open each mission and each boss fight. You can skip them.']}};
  return out;
}
