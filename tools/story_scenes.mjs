// Story cutscenes (Godot only), exported as story_scenes.json; export_godot_data.mjs applies this last.
// Played by godot/rules/cutscene_rules.gd story_chain() + godot/ui/scene_stage.gd, each once per save, skippable
// (Pause: this scene, Menu: the whole chain; Settings "Play story cutscenes").
// Ids: "start:<quest>" / "done:<quest>" (chapter openings, turning points, the ending, the Winter Festival),
// "rift_intro", "rift_arc_start:<n>", "rift_start:<mission>", "rift_boss:<mission>" (staged fight when the boss wave
// appears; "boss" = that enemy), "rift_end:<mission>", "rift_arc_end:<n>", "rift_ending".
// A line is [speaker, text, {face, gesture, shot}?]: speaker "you", an NPC id, a character id, "boss", or "" (narrator).
// face: fierce | determined | hurt | calm. gesture: cheer | power | point | dodge | flinch. shot: wide | ots | two | low | close.
// stage: talk (wide establishing shot, then the lines) or fight (walk-up, low angle on the villain, lines, power-up,
// clash, beams, hand-off into the real fight). A scene may also give its own "steps" (see scene_stage.gd).
// Every character, line and beat here is original writing for this game. Names on screen are the game's own.
// Also here: the Rime King's boss scenes (cutscenes.frost_king), staged like every other boss fight.

const N = '';   // the narrator
const talk = (...lines) => ({stage: 'talk', lines});
const fight = (...lines) => ({stage: 'fight', lines});

const MAIN = {
  // Origins (when the childhood chapters are played)
  'start:k01_emperor_pilav': talk(
    [N, 'A cabin on a wooded mountain. One kid, one staff, and a lot of energy.'],
    ['goku_kid', "Hey! You're new. There's a girl down the road looking for shiny orbs. Wanna come see?", {gesture: 'cheer'}],
    ['you', "Sure. I've got nowhere better to be."]),
  'done:k07_piccor_jr': talk(
    [N, 'Years go by. The kids from the mountain grow up, and for a while the world is quiet.'],
    ['goku_plains', 'Weird, right? No tournament next week. Nobody to chase.'],
    ['you', 'It never stays quiet around you.'],
    ['goku_plains', "Ha! Let's hope not.", {gesture: 'cheer'}]),

  // Saiyar Saga
  'start:m01_arrival': talk(
    [N, 'A calm morning on the plains. Then something hits the ground hard enough to rattle the fences.'],
    ['goku_plains', "You felt that too? Whatever came down out there, it wasn't a rock.", {face: 'determined'}],
    ['you', "Then let's look before anyone else does."]),
  'done:m03_snake_way': talk(
    ['you', "That road just kept going. I think my legs are still running."],
    [N, 'At the far end, a planet the size of a house waits. Its pull is ten times heavier than home.']),
  'done:m04_kaioken': talk(
    ['king_kai', "Listen. That technique borrows from tomorrow's body. Pay it back with rest, or it takes it from your bones."],
    ['you', 'Short bursts. Got it.'],
    ['king_kai', "Good. Now go. The visitors won't wait for you to stretch."]),
  'start:m05_saibamen': talk(
    [N, 'The wasteland goes still. Two pods crack open, and the air gets heavy.'],
    ['krillin_gizard', 'Okay. We trained for this. ...We trained enough for this, right?', {face: 'hurt'}],
    ['you', 'We find out now. Stay close to me.', {face: 'determined'}]),

  // Nameck
  'start:m08_namek': talk(
    [N, 'Friends lost, and one wish that could undo it, on a planet nobody here has seen.'],
    ['bulma_cc', "The ship's patched, fuelled, and only a little bit on fire. Strap in."],
    ['you', 'A little bit?'],
    ['bulma_cc', "It's fine. Probably."]),
  'done:m10_guru': talk(
    ['guru', 'There. What slept in you is awake now. Do not spend it on pride.'],
    ['you', "I can feel it. Like a door I didn't know was shut.", {face: 'determined'}]),

  // Cyborgs and the Cel games
  'start:m14_future_boy': talk(
    [N, 'Earth gets one calm year. Then a stranger with a sword steps out of a machine.'],
    ['trunks_cc', "I can't say much. I've watched this city burn once. I'm not watching it again.", {face: 'determined'}],
    ['you', 'Then tell me where to stand.']),
  'start:m17_imperfect_cell': talk(
    [N, 'In a still wood, an empty husk lies split down the middle. Whatever crawled out is hungry.'],
    ['trunks_cc', "This wasn't in my history. Something followed me back. Or got here first."],
    ['you', 'Then we stop it before it finishes growing.', {face: 'fierce'}]),
  'done:m18_time_chamber': talk(
    [N, 'One day passes on the Lookout. Inside the white room, a whole year of sweat and silence.'],
    ['you', 'I came out lighter. Or the world got slower. Hard to tell.']),
  'done:m20_cell_games': talk(
    ['gohan_games', "I thought it would feel bigger. It's just... quiet."],
    ['you', "Quiet's what you fought for. Let yourself have it."],
    [N, 'The arena empties. For a while, nobody needs saving.']),

  // Majinn Boo
  'start:m21_tournament': talk(
    [N, 'Seven calm years later, the biggest tournament on Earth opens its gates.'],
    ['announcer', 'Fighters, line up! Today we find out who hits hardest and who just talks loudest!', {gesture: 'cheer'}],
    ['you', 'Good. I could use an honest fight.']),
  'done:m24_z_sword': talk(
    ['elder_kai', "Fresh air! I've been stuck in that blade longer than your planet has had calendars."],
    ['you', 'And you can really draw out more power?'],
    ['elder_kai', 'Of course. It just takes a very long ceremony. Get comfortable.']),

  // Gods, rivals, other timelines
  'start:m26_beerus': talk(
    [N, 'A birthday party. Good food, loud friends, and one guest nobody invited.'],
    ['beerus_party', "Don't mind me. I'm only here to decide whether this planet is worth keeping."],
    ['you', "...That's a strange thing to say at a party."]),
  'done:m27_whis': talk(
    ['whis', 'Much better. Your energy sits still now, like water in a cup.'],
    ['you', "First time it hasn't felt like carrying a fire."],
    ['whis', 'Keep it that way. An old acquaintance of yours is on his way back, and he is not bringing gifts.']),
  'start:m28_golden_frieza': talk(
    [N, 'An old enemy, long finished, has been brought back. He spent every day since training for one reason.'],
    ['krillin_gizard', 'Ships on the horizon. Lots of them. And I know that emblem.', {face: 'determined'}],
    ['you', 'Then we meet them before they reach the cities.']),
  'start:m29_u6': talk(
    [N, 'Two gods. Two universes. One bet.'],
    ['champa', 'Five of mine against five of yours. Winner takes the prize and the bragging rights.'],
    ['you', 'And if we lose?'],
    ['champa', "Then your team cooks for me for a thousand years. Kidding. Mostly."]),
  'start:m30_goku_black': talk(
    [N, 'From a ruined future, a call for help. A familiar face is wearing a smile nobody trusts.'],
    ['trunks_cc', "He looks like a friend. He isn't. Please don't hesitate when you see him.", {face: 'determined'}],
    ['you', "I won't."]),
  'start:m32_tournament': talk(
    [N, 'Eight universes, one stage. Whoever falls off loses far more than the match.'],
    ['grand_priest', 'The rules are simple. Stay on the stage. Fight fairly. Everything else is up to you.'],
    ['you', 'Then I stay on the stage.', {face: 'determined'}]),
  'start:m33_broly': talk(
    [N, 'On a frozen plain, a fighter who never asked for a war is about to be pushed into one.'],
    ['cheelai', "He isn't a monster. He just can't stop once it starts. Help me reach him."],
    ['you', "I'll hold him off. You talk him down."]),

  // Later sagas
  'start:m35_moro_escape': talk(
    [N, 'Far away, a prison barge breaks open. Its oldest inmate walks out smiling.'],
    ['merus_namek', 'He drinks the life out of whole worlds. This one is next on his list.'],
    ['you', "Then he'll find it's taken.", {face: 'fierce'}]),
  'start:m38_granolah': talk(
    [N, 'On a far world, the last of its people trains for one thing: getting even.'],
    ['vegeta_cereal', "He wished to be the strongest. Don't expect him to listen."],
    ['you', 'People listen eventually. Sometimes after a fight.']),
  'start:m39_bardock': talk(
    ['monaito_cereal', "I owe you an old story. About a soldier who stood up when nobody asked him to."],
    ['you', "I'm listening."]),
  'start:m34_super_hero': talk(
    [N, 'An old army returns with new science, and two young fighters who truly believe they are the good guys.'],
    ['piccolo_rr', "They've been lied to. Strike hard, but leave them room to change their minds.", {face: 'determined'}],
    ['you', 'Room to change. Got it.']),
  // the main story's ending (Rift Patrol opens after it)
  'done:m34_super_hero': talk(
    ['piccolo_rr', "It's over. For now, anyway."],
    ['you', '"For now" always turns into "next time".'],
    ['piccolo_rr', "Then keep training. That's the only promise I'll make."],
    [N, 'Every story here has been told. Somewhere outside of time, someone has started tearing out the pages.']),
};

// Winter Festival (event): Grandpa Yule's opening, the Rime King before and after, and the festival's close.
const FESTIVAL = {
  'start:xmas_1_deliveries': talk(
    [N, 'Snowpeak Village, the night before the Winter Festival. The lamps are dark and the gifts are still unwrapped.'],
    ['grandpa_frost', 'Ah, a strong pair of legs! Just what an old festival-keeper needs.', {gesture: 'cheer'}],
    ['grandpa_frost', "Three neighbours, three gifts, and my knees won't take the hills tonight. Would you carry them?"],
    ['you', "Hand them over. I'll be quick."],
    ['grandpa_frost', "Mind the ice on the bridge. And don't shake the blue one."]),
  'done:xmas_5_frost_king': talk(
    ['grandpa_frost', 'The lights are back! Listen to that. Even the ridge is humming along.', {gesture: 'cheer'}],
    ['you', 'He might come down for the festival, you know.'],
    ['grandpa_frost', "Then we'll set another place at the table. Happy Winter Festival, friend."]),
};
export const FROST_KING_SCENES = {
  before: [
    ['frost_king', 'Every winter this village sings. And every winter my mountain has to listen.', {face: 'fierce'}],
    ['you', 'So you froze the pass and took their gifts over some singing?'],
    ['frost_king', 'Over a hundred winters of it. Tonight the snow stays quiet.'],
    ['you', "Not while I'm standing here.", {face: 'determined'}]],
  after: [
    ['frost_king', "The cold... it isn't answering me.", {face: 'hurt'}],
    ['you', "Come down to the plaza. It's warmer than it sounds."],
    ['frost_king', '...One song. A short one.']],
};

// Rift Patrol: the Time Nexus story in four arcs. Archivist Tem keeps the records of every age; Vael the Unwound
// steals hours and cracks history with dark crystals; Warden Morrigath breeds hollow copies of heroes in the Echo
// Prison; Empress Nyxara wears them as her court through the Obsidian Crown; Zero-Origin is the blank before the
// first page, and wants every page blank again.
const TEM = 'archivist_tem';
const RIFT = {
  rift_intro: talk(
    [N, 'Outside every age stands the Time Nexus, where history is kept on shelves like books.'],
    [TEM, "You finished the story. Good. Someone has started tearing out pages, and I can't reach the shelves myself."],
    ['you', 'Tearing out pages?'],
    [TEM, "Old battles replaying wrong. Purple crystals where none should be. Put things back the way they happened."]),
  'rift_arc_start:1': talk(
    [N, 'Arc one: The Fractured Timeline.'],
    [TEM, 'The first crack is on the plains, on the day the first invader landed. Start there.']),
  'rift_start:rp01_dark_crystal': talk(
    ['you', 'I remember this day. It looks the same, but it feels wrong.'],
    [TEM, 'That glow is the wrong part. Break the crystals and the day remembers itself.']),
  'rift_boss:rp01_dark_crystal': fight(
    ['boss', 'Strange. I lost here once. Now the light says I win.', {face: 'fierce'}],
    ['you', "The light's lying to you."]),
  'rift_start:rp02_shattered_landing': talk(
    [TEM, 'The crack spread overnight. The wasteland has two visitors who should have stayed beaten.'],
    ['you', 'Then they get beaten twice.', {face: 'determined'}]),
  'rift_end:rp02_shattered_landing': talk(
    [TEM, 'Those crystals were planted. Cut to the same shape, by the same hand.']),
  'rift_start:rp03_nameck_storm': talk(
    [N, "A storm that never happened tears across Nameck's blue fields."],
    [TEM, 'Someone is rehearsing. Each crack is neater than the last.']),
  'rift_start:rp04_shard_emperor': talk(
    [TEM, 'An old tyrant, grown into the crystal itself. He is the lock. Whoever planted it is behind the door.'],
    ['you', 'Then I knock.', {face: 'fierce'}]),
  'rift_boss:rp04_shard_emperor': fight(
    ['boss', 'Kneel. Even the shards kneel now.', {face: 'fierce'}],
    ['you', "Shards don't have knees."]),
  'rift_start:rp05_vael': talk(
    [N, 'On Yardran, a clock tower that was never built strikes thirteen.'],
    ['vael', "Late again. Don't worry, I've borrowed you a little extra time. You'll pay it back."]),
  'rift_boss:rp05_vael': fight(
    ['boss', 'Every crack you mended was a minute I spent. I have plenty more.', {face: 'fierce'}],
    ['you', 'Then I take them back one at a time.', {face: 'determined'}]),
  'rift_arc_end:1': talk(
    ['vael', 'You fixed my scribbles. Cute. The Warden keeps the real copies.', {face: 'hurt'}],
    [TEM, 'Copies? The Echo Prison holds nothing but records. ...It is supposed to.'],
    [N, 'Vael comes apart like smoke, and somewhere a heavy door unlocks.']),
  'rift_arc_start:2': talk(
    [N, 'Arc two: Prison of Echoes.'],
    [TEM, "The Echo Prison stores the shapes of past battles. Someone is filling them with something that moves."]),
  'rift_start:rp06_echo_breakout': talk(
    ['morrigath', 'Inmate count: one over. Correcting.', {face: 'fierce'}],
    ['you', "I'm not one of yours."]),
  'rift_boss:rp06_echo_breakout': fight(
    ['boss', 'I remember being someone. The Warden says that was a rumour.'],
    ['you', "Then let's find out which of us is right."]),
  'rift_start:rp07_cyborg_riot': talk(
    [TEM, 'The cell blocks have turned on each other. One prisoner is asking to help you. Let him.']),
  'rift_end:rp07_cyborg_riot': talk(
    [TEM, 'Every hollow in there has a name tag. They are written in the Warden\'s hand.']),
  'rift_start:rp08_prison_tournament': talk(
    [N, 'In the prison yard, two hollow champions wait in a ring of chalk.'],
    ['morrigath', 'Recreation hour. Winner gets transferred.']),
  'rift_boss:rp08_prison_tournament': fight(
    ['boss', 'Our faces, our moves. Nobody will notice the swap.', {face: 'fierce'}],
    ['you', 'I just did.']),
  'rift_start:rp09_morrigath': talk(
    ['morrigath', 'Rule one: nobody leaves. Rule two: see rule one.'],
    ['you', "I came for your keys.", {face: 'determined'}]),
  'rift_boss:rp09_morrigath': fight(
    ['boss', 'Every chain here was paid for. I keep the receipts.', {face: 'fierce'}],
    ['you', 'Then this one goes on your account.']),
  'rift_arc_end:2': talk(
    ['morrigath', 'I only kept them. The Empress wears them.', {face: 'hurt'}],
    [TEM, 'Nyxara. If she has the hollows, she has an army that knows every hero by heart.'],
    [N, 'The last chain falls. Beyond it, a black crown is being polished.']),
  'rift_arc_start:3': talk(
    [N, 'Arc three: The Dark Crown War.'],
    [TEM, 'The Empress is staging the great fights of history again, with her own cast. Let\'s spoil the show.']),
  'rift_start:rp10_hollow_games': talk(
    ['nyxara', 'Welcome to my games. The audience is small, but very loyal.']),
  'rift_end:rp10_hollow_games': talk(
    [TEM, 'She is moving the stage. The tournament island next. She likes crowds.']),
  'rift_start:rp11_crown_rampage': talk(
    [N, 'Crown-light spills over the tournament island. The hollows march in step.'],
    ['you', "They're getting better at copying."],
    [TEM, 'Then be someone they never saw.']),
  'rift_start:rp12_arena_of_night': talk(
    [N, 'In the Null Realm, three hollow champions stand in a ring of black glass.'],
    ['nyxara', 'My finest pieces. Do try to last more than a minute.']),
  'rift_boss:rp12_arena_of_night': fight(
    ['boss', 'We were built from your best days. Show us a worse one.', {face: 'fierce'}],
    ['you', 'Sorry. Today is a good one.', {face: 'determined'}]),
  'rift_start:rp13_nyxara': talk(
    ['nyxara', 'You broke my court. Kneel, and I will let you be its new centrepiece.'],
    ['you', 'No thanks. I prefer standing.']),
  'rift_boss:rp13_nyxara': fight(
    ['boss', 'Every face I wear was loved once. Strike me and you strike them.', {face: 'fierce'}],
    ['you', 'They would want me to.', {face: 'determined'}]),
  'rift_arc_end:3': talk(
    ['nyxara', 'Fool. That crown was holding something down.', {face: 'hurt'}],
    [N, 'The Obsidian Crown splits. Its shards fall upward, toward the Nexus.'],
    [TEM, 'Something under the shelves is waking. Something older than the first page.']),
  'rift_arc_start:4': talk(
    [N, 'Arc four: The End of Time.'],
    [TEM, "It's inside the Nexus now. I've closed the archive doors. They won't hold long."]),
  'rift_start:rp14_remnants': talk(
    [N, 'Ghosts of the beaten return: a thief, a warden, an empress, stitched from what is left.'],
    ['you', 'Back again?'],
    [TEM, 'Leftovers. Something is using them to stall you.']),
  'rift_boss:rp14_remnants': fight(
    ['boss', 'We are what remains. Remains are patient.', {face: 'fierce'}],
    ['you', "I'm not."]),
  'rift_end:rp14_remnants': talk(
    [TEM, "That's the last of them. Whatever is left down there has no name. I have no record of it at all."]),
  'rift_start:rp15_zero_origin': talk(
    ['zero_origin', 'Before your first page, there was nothing. It was quiet. I liked it.'],
    ['you', "Then you've had a long rest.", {face: 'determined'}]),
  'rift_boss:rp15_zero_origin': fight(
    ['boss', 'Every story ends. I am only early.', {face: 'fierce'}],
    ['you', 'This one keeps going.', {face: 'determined'}]),
  rift_ending: talk(
    ['zero_origin', '...So it continues. How noisy.', {face: 'hurt'}],
    [TEM, 'The shelves are settling. Every page back where it belongs, and a few new ones. Yours, mostly.'],
    ['you', 'Do I get a copy?'],
    [TEM, 'You get a pass to the Nexus. Come back whenever history needs a hand.'],
    [N, 'The archive doors open again. Tem is already sorting the new pages.']),
};

export const STORY_SCENES = {...MAIN, ...FESTIVAL, ...RIFT};

export function applyStoryScenes(tables) {
  const out = {...tables, cutscenes: structuredClone(tables.cutscenes)};
  out.cutscenes.frost_king ??= structuredClone(FROST_KING_SCENES);
  out.story_scenes = structuredClone(STORY_SCENES);
  return out;
}
