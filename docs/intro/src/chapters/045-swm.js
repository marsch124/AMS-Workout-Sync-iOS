/* Chapter 4b — Score, drill cards, swim check (2.18). A done run, ride or swim gets one of three words under its pills; a session's page
   can hold a row of drill cards and, on a swim, the Swim video check; Settings › Your plan › Drill cards holds all 24 cards.
   Words from Score30, CoachDrillCards, CoachSwimCheck, DrillCards, SwimCheck (spec E, M, N). State keys swm_, screens swm., actions swm.
   The drawings on the real cards are line drawings; here a card shows its sport mark in their place. The 24 cards' words are the app's own. */
(() => {
const CARDS = [["catch-up","Catch-up","swim",["Stretch both arms out in front, one hand on top of the other.","Pull with one arm while the other waits out in front.","Touch hands again before the other arm starts."],"A long reach and patience in the glide."],["fingertip-drag","Fingertip drag","swim",["Swim easy freestyle with a relaxed arm.","Keep your elbow high and let your fingertips skim the water.","Reach forward and enter the water ahead of your shoulder."],"A high elbow and a relaxed arm recovery."],["fist","Fist","swim",["Swim easy freestyle with both hands closed in loose fists.","Keep your elbows high and pull with the whole forearm.","After 25 m open your hands and feel the extra grip."],"Pulling with the forearm, not only the hand."],["single-arm","Single arm","swim",["Rest one arm at your side.","Swim with the other arm only, and roll your body with each pull.","Swap arms every length."],"One clean pull at a time, and body rotation."],["side-kick","Kick on the side","swim",["Lie on your side with the lower arm stretched out in front.","Rest the top arm on your hip and your head on the lower arm.","Kick from the hips with small, quick kicks."],"Balance on your side and a steady kick."],["six-one-six","6-1-6","swim",["Kick six times on your side with one arm out in front.","Take one stroke and roll to your other side.","Kick six times on that side, then repeat."],"Rotation and timing between strokes."],["sculling","Sculling","swim",["Stretch both arms out in front, palms facing down.","Sweep your hands out and in, drawing a thin figure of eight.","Keep your elbows high and feel the water on your palms."],"A feel for the water."],["zipper","Zipper","swim",["Swim easy freestyle.","As your hand leaves the water, run your thumb up your side from hip to armpit, as if closing a zip.","Then reach forward and enter the water."],"A high elbow and a short, relaxed recovery."],["pull-buoy","Pull buoy","swim",["Hold the buoy between your thighs.","Swim freestyle with a steady pull, keeping your hips high.","Breathe every third stroke to stay balanced."],"Pulling strength and body position."],["head-up","Head-up swim","swim",["Swim freestyle and look forward, with the water at your hairline.","Keep your hands strong and your stroke quick.","After 4 to 8 strokes, put your face back in."],"Sighting in open water and a strong pull."],["squats","Squats","strength",["Stand with your feet shoulder-width apart, toes slightly out.","Sit your hips back and down, chest up, knees over your toes.","Push through your whole foot to stand tall."],"Legs and hips, for the bike and the run."],["reverse-lunges","Reverse lunges","strength",["Stand tall with your hands on your hips.","Step back with one foot and lower until both knees bend.","Push through the front foot to come back, then swap legs."],"Single-leg strength and balance."],["push-ups","Push-ups","strength",["Put your hands under your shoulders, body in one long line.","Lower your chest towards the floor, elbows at about 45 degrees.","Press back up. Drop to your knees if you need to."],"Chest, shoulders and arms, for the swim."],["glute-bridge","Glute bridge","strength",["Lie on your back with your knees bent and feet flat.","Press through your heels and lift your hips.","Pause at the top, then lower slowly."],"Glutes and hamstrings, the engine of the run and the ride."],["plank","Plank","strength",["Rest on your forearms with your elbows under your shoulders.","Make one straight line from your head to your heels.","Hold, breathing evenly, then lower."],"A steady core."],["side-plank","Side plank","strength",["Lie on one side, elbow under your shoulder, feet stacked.","Lift your hips so your body makes a straight line.","Hold, then swap sides."],"Side core and hip stability."],["calf-raises","Calf raises","strength",["Stand tall, with a wall or chair for balance.","Rise slowly onto your toes.","Pause, then lower slowly."],"Calves and ankles, for running."],["superman","Superman","strength",["Lie face down with your arms stretched out in front.","Lift your arms, chest and legs a little off the floor.","Hold for a second, then lower slowly."],"Back muscles, for posture on the bike and in the water."],["hamstring-stretch","Hamstring stretch","mobility",["Lie on your back and loop a towel round one foot.","Lift that leg, keeping it nearly straight.","Hold for 30 seconds with easy breaths, then swap."],"Loose hamstrings."],["calf-stretch","Calf stretch","mobility",["Stand facing a wall with your hands on it.","Step one foot back, keeping the heel on the floor.","Lean in, hold for 30 seconds, then swap."],"Loose calves."],["open-book","Open book","mobility",["Lie on your side with your knees bent and arms out in front.","Open your top arm up and back, following it with your eyes.","Come back slowly. Do 8 on each side."],"Upper-back movement, for the swim and the bike position."],["hip-flexor-stretch","Hip flexor stretch","mobility",["Kneel on one knee with the other foot in front.","Tuck your tailbone and press your hips gently forward.","Hold for 30 seconds, then swap."],"Open hips, after long rides."],["hip-hinge","Hip hinge","strength",["Stand tall with your feet hip-width apart and soft knees.","Push your hips back and tip forward with a flat back.","Squeeze your glutes to stand tall again."],"The movement behind strong, safe lifting and riding."],["row","Row","strength",["Hinge forward with a flat back and a weight or band in one hand.","Pull your elbow back past your ribs.","Lower slowly. Do all the reps, then swap arms."],"Upper back and pulling muscles."]];
const KIND = { swim: 'SWIM DRILL', strength: 'STRENGTH', mobility: 'MOBILITY' };
const card = id => CARDS.find(c => c[0] === id);
const hue = id => CARDS.findIndex(c => c[0] === id) % 9;
const SESS = [
  { sport: 'run', title: 'Easy run', day: 'Mon 14 Sep', min: 45, zone: 'Z2', power: 'Power 203–220 W', word: 'On target', line: '38 of 45 min in zone 2' },
  { sport: 'run', title: 'Steady run', day: 'Sat 12 Sep', min: 45, zone: 'Z2', power: 'Power 203–220 W', word: 'A bit hard', line: '30 of 45 min in zone 2' },
  { sport: 'run', title: 'Easy run', day: 'Fri 11 Sep', min: 45, zone: 'Z2', power: 'Power 203–220 W', word: 'Too hard', line: '22 of 45 min in zone 2' },
  { sport: 'strength', title: 'Lower body and core', day: 'Tue 15 Sep', min: 30, zone: '', power: '', word: '', line: '' },
  { sport: 'run', title: 'Hard run, 5 x 4 min', day: 'Thu 10 Sep', min: 50, zone: 'Z4–Z5', power: '', word: '', line: '' },
];
const SPORTWORD = { run: 'Run', strength: 'Strength', swim: 'Swim' };
const btn = (label, a, o = {}) => `<button class="swm-btn${o.out ? ' swm-out' : ''}" data-act="${a}"${o.arg !== undefined ? ` data-arg="${esc(o.arg)}"` : ''}${o.t ? ` data-t="${o.t}"` : ''}>${esc(label)}</button>`;
const art = c => `<div class="swm-art swm-h${hue(c[0])}">${icon(c[2] === 'swim' ? 'swim' : c[2] === 'strength' ? 'strength' : 'mobility')}</div>`;
const body = c => `<div class="swm-cardbody swm-h${hue(c[0])}" data-t="swm.cardbody:${c[0]}">
  <div class="swm-cardhead"><span class="swm-cap">${KIND[c[2]]}</span><b class="swm-cardname">${esc(c[1])}</b></div>${art(c)}
  <div class="swm-steps">${c[3].map((s, i) => `<span class="swm-step"><i>${i + 1}</i><span>${esc(s)}</span></span>`).join('')}</div>
  <div class="swm-trains"><span class="swm-cap swm-acc">WHAT IT TRAINS</span><span>${esc(c[4])}</span></div></div>`;
const tiles = kind => `<div class="swm-grid">${CARDS.filter(c => c[2] === kind).map(c => `<button class="swm-tile swm-h${hue(c[0])}" data-act="swm.tile" data-arg="${c[0]}" data-t="swm.tile:${c[0]}">${art(c)}<span class="swm-tn">${esc(c[1].toUpperCase())}</span></button>`).join('')}</div>`;
const TIPS = [['Your hand lands short of your head. Reach a little further before you pull.', 'catch-up'], ['The elbow drops early in the pull. Keep it high, as if reaching over a barrel.', 'fist'],
  ['You lift your head to breathe. Turn it with your shoulders and keep one goggle in the water.', 'side-kick']];

CHAPTER({
  id: 'swm',
  title: 'Score, drills, swim check',
  icon: 'swim',
  needs: 'For the score, your Garmin key (the minutes you spent in each pulse zone). For the swim video check, your own Claude key and a short video of one pool length. The drill cards need nothing.',
  gives: 'A word for how a done run, ride or swim sat against its planned zone; a drawing and three steps for each drill and exercise; and three plain tips on your stroke from a video.',
  start: () => ({ device: 'phone', part: 'sessions', screen: 'swm.list', sheet: null, swm_run: 0, swm_seen: [], swm_card: '', swm_from: 'page', swm_opened: false, swm_closed: false,
    swm_frames: false, swm_tips: false, swm_key: true }),
  screens: {
    /* Sessions: the done sessions of the week (the five it keeps for this chapter). */
    'swm.list': S => `<h1 class="k-h1">Sessions</h1><span class="k-muted k-small">Done this week</span>
      <div class="k-list">${SESS.map((r, i) => K.nav(r.title, 'swm.openrun', { arg: i, t: 'swm.run:' + i, sub: `${r.day} · ${dur(r.min)} · done`, lead: K.sport(r.sport) })).join('')}</div>`,
    /* A done session's page: pills, then the score (runs, rides and swims only) */
    'swm.run': S => { const r = SESS[S.swm_run]; return `
      ${K.back('Sessions', 'swm.back', { t: 'swm.back' })}
      <span class="k-line">${K.sport(r.sport, { size: 40 })}<span class="k-col swm-words"><span class="k-sportword k-sp-${r.sport}">${SPORTWORD[r.sport]}</span><span class="k-muted">${r.day}</span></span>${K.done()}</span>
      <b class="swm-title">${esc(r.title)}</b>
      <span class="k-line">${K.chip(dur(r.min))}${r.zone ? K.chip(r.zone) : ''}${r.power ? `<span class="k-chip" data-t="swm.power">${r.power}</span>` : ''}</span>
      ${r.word ? `<div class="swm-score" data-t="swm.score"><b class="swm-word">${r.word}</b><span class="k-muted k-small">${r.line}</span></div>` : `<span class="k-muted k-small" data-t="swm.noscore">Nothing stands under the pills: this session gets no score.</span>`}
      <div class="k-card"><span class="k-cap">Purpose</span><span>${r.sport === 'strength' ? 'Strength for the run and the ride' : r.zone === 'Z4–Z5' ? 'Threshold' : 'Aerobic base'}</span></div>`; },
    /* The rule, as the app words it */
    'swm.rules': S => `<h1 class="k-h1">Session score</h1>
      <span class="k-muted k-small">The share of the session’s time above the planned zone:</span>
      <div class="k-stats k-three">${K.stat('On target', 'up to 15 %', { t: 'swm.r1' })}${K.stat('A bit hard', 'up to 35 %', { t: 'swm.r2' })}${K.stat('Too hard', 'more than 35 %', { t: 'swm.r3' })}</div>
      <div class="k-card"><span class="k-small">Time below the zone never counts against it. A run of 45 min with 20 min below zone 2 and the rest in zone 2 is still <b>On target</b>.</span></div>
      <span class="k-muted k-small">It describes the session, not you, and changes nothing in your plan.</span>`,
    /* A planned swim: the drill row and the swim check row */
    'swm.swim': S => `${K.back('Sessions', 'swm.note')}
      <span class="k-line">${K.sport('swim', { size: 40 })}<span class="k-col swm-words"><span class="k-sportword k-sp-swim">Swim</span><span class="k-muted">Thursday 17 September</span></span></span>
      <b class="swm-title">Drills: catch-up and fist, then 6 x 50 smooth</b>
      <span class="k-line">${K.chip('30m')}${K.chip('Z1-Z2')}</span>
      ${btn('Drill cards: Catch-up, Fist', 'swm.cards', { out: true, t: 'swm.drillrow' })}
      ${btn('Swim video check', 'swm.openchk', { out: true, t: 'swm.chkrow' })}
      <div class="k-card"><span class="k-cap">Purpose</span><span>Technique</span></div>
      <span class="k-line">${K.btn('Done · 30m', 'swm.note', { main: true, icon: 'check' })}${K.btn('Log details', 'swm.note')}</span>`,
    /* Settings, the Your plan group (the rows round Drill cards) */
    'swm.settings': S => `<h1 class="k-h1">Settings</h1><span class="k-cap">Your plan</span>
      <div class="k-list">${K.nav('My week shape', 'swm.note')}${K.nav('Make a new plan', 'swm.note')}${K.nav('Mobility and strength', 'swm.note')}
      ${K.nav('Drill cards', 'swm.row', { t: 'swm.row', sub: '24 swim, strength and mobility cards — a drawing and three steps each' })}${K.nav('Favourite sessions', 'swm.note')}</div>`,
    'swm.page': S => `${K.back('Settings', 'swm.pageback')}<h1 class="k-h1 swm-plan">Drill cards</h1>
      <div class="swm-head"><span class="swm-cap">A DRAWING AND THREE STEPS</span><span>24 cards: swim drills, strength and mobility. Tap one to open it.</span></div>
      ${btn('Swim video check', 'swm.openchk', { t: 'swm.pagechk' })}
      <span class="k-muted k-small">Film one pool length and get three tips on your stroke.</span>
      <span class="swm-sec">Swim drills</span>${tiles('swim')}<span class="swm-sec">Strength</span>${tiles('strength')}<span class="swm-sec">Mobility</span>${tiles('mobility')}`,
    'swm.card': S => { const c = card(S.swm_card) || CARDS[0]; return `${K.back(S.swm_from === 'tip' ? 'Swim video check' : 'Drill cards', 'swm.cardback', { t: 'swm.cardback' })}${body(c)}`; },
    'swm.check': S => `${K.back('Drill cards', 'swm.chkback')}<h1 class="k-h1 swm-plan">Swim video check</h1>
      <div class="swm-head"><span class="swm-cap">ONE POOL LENGTH, THREE TIPS</span><span>Film one length of front crawl from the side of the pool, choose it here, and Claude gives three plain tips on your stroke.</span></div>
      ${btn(S.swm_frames ? 'Choose another video' : 'Choose a video', 'swm.choose', { t: 'swm.choose' })}
      ${S.swm_frames ? `<div class="swm-frames" data-t="swm.frames">${[1, 2, 3, 4, 5, 6].map(n => `<span class="swm-frame"><i>${n}</i></span>`).join('')}</div>
        <span class="k-muted k-small" data-t="swm.sent">Six still pictures go to Anthropic; the video stays on your device.</span>` : ''}
      ${S.swm_frames && !S.swm_tips ? (S.swm_key ? btn('Send to Claude · about 3 cents', 'swm.send', { t: 'swm.send' })
        : `<span class="k-muted k-small" data-t="swm.rest">Claude is resting: it is not switched on. Settings › Claude.</span>`) : ''}
      ${S.swm_tips ? TIPS.map((t, i) => `<div class="swm-tip swm-h${[0, 2, 4][i]}" data-t="swm.tip${i + 1}"><span class="swm-step"><i>${i + 1}</i><span>${esc(t[0])}</span></span>
        ${btn('Drill card: ' + card(t[1])[1], 'swm.tipcard', { arg: t[1], out: true, t: 'swm.tipdrill' + (i + 1) })}</div>`).join('') : ''}`,
  },
  sheets: {
    'swm.cards': S => `<div class="k-top"><h3>Drill cards</h3><span class="k-sp"></span>${K.btn('Done', 'swm.cardsdone', { t: 'swm.sheetdone' })}</div>${body(card('catch-up'))}${body(card('fist'))}`,
  },
  actions: {
    'swm.openrun'(a, S) { S.swm_run = +a; if (!S.swm_seen.includes(+a)) S.swm_seen.push(+a); S.screen = 'swm.run'; },
    'swm.back'(a, S) { S.screen = 'swm.list'; },
    'swm.note'() { toast('This part of the page has its own chapter.'); },
    'swm.cards'(a, S) { S.sheet = 'swm.cards'; S.swm_opened = true; },
    'swm.cardsdone'(a, S) { S.sheet = null; S.swm_closed = true; },
    key(k, S) { if (k === 'Escape' && S.sheet === 'swm.cards') { S.sheet = null; S.swm_closed = true; } },
    'swm.row'(a, S) { S.screen = 'swm.page'; },
    'swm.pageback'(a, S) { S.screen = 'swm.settings'; },
    'swm.tile'(a, S) { S.swm_card = a; S.swm_from = 'page'; S.screen = 'swm.card'; },
    'swm.cardback'(a, S) { S.screen = S.swm_from === 'tip' ? 'swm.check' : 'swm.page'; },
    'swm.openchk'(a, S) { S.screen = 'swm.check'; },
    'swm.chkback'(a, S) { S.screen = 'swm.page'; },
    'swm.choose'(a, S) { S.swm_frames = true; S.swm_tips = false; },
    'swm.send'(a, S) { S.swm_tips = true; },
    'swm.tipcard'(a, S) { S.swm_card = a; S.swm_from = 'tip'; S.screen = 'swm.card'; },
  },
  steps: [
    { kind: 'look', head: 'A score under the pills', shot: 'swm-01-score-on',
      text: 'A done run: the green tick at the top right, the pills <b>30m</b> and <b>Z2</b> under the title. Under the pills one word in plan blue, <b>On target</b>, with the grey line <b>38 of 45 min in zone 2</b>. The other words are <b>A bit hard</b> and <b>Too hard</b>.',
      real: 'a done session’s page' },
    { kind: 'look', head: 'One rule behind the three words', set: { screen: 'swm.rules' }, target: 'swm.r1',
      text: 'The app takes the time spent above the zone the plan asked for. Up to 15 % is <b>On target</b>, up to 35 % <b>A bit hard</b>, more is <b>Too hard</b>. Time below the zone never counts against you.' },
    { kind: 'try', head: 'Read three scores', text: 'Open the three runs of 45 minutes, one after the other, and use the arrow at the top left to come back: <b>Easy run</b> on Monday, <b>Steady run</b> on Saturday, <b>Easy run</b> on Friday.',
      target: S => S.screen === 'swm.run' ? 'swm.back' : 'swm.run:' + [0, 1, 2].filter(i => !S.swm_seen.includes(i))[0],
      until: S => [0, 1, 2].every(i => S.swm_seen.includes(i)) && S.screen === 'swm.list', ok: 'Same plan, three words: 38 of 45 minutes in zone 2 is On target, 30 is A bit hard and 22 is Too hard.',
      robot: [['act', 'swm.openrun', 0], ['act', 'swm.back'], ['act', 'swm.openrun', 1], ['act', 'swm.back'], ['act', 'swm.openrun', 2], ['act', 'swm.back']] },
    { kind: 'try', head: 'A session with no score', text: 'Open <b>Lower body and core</b>. Strength, mobility, bricks and rest days get no score, nor does a run planned as a zone range such as Z4–Z5, nor a session with under 5 minutes in zones.',
      target: S => S.screen === 'swm.run' ? 'swm.noscore' : 'swm.run:3', until: S => S.swm_run === 3 && S.screen === 'swm.run', ok: 'Nothing stands under the pills. No score is not a bad score: it only means there was nothing to measure against a zone.',
      robot: [['act', 'swm.openrun', 3]] },
    { kind: 'look', head: 'The Power pill on a run', set: { screen: 'swm.run' }, target: 'swm.power',
      text: 'Beside the zone pill, a run shows the power its zone asks for, such as <b>Power 203–220 W</b>. It appears once your run power threshold is known (Settings › Your zones).',
      real: 'a run’s page' },
    { kind: 'look', head: 'The Drill cards page', shot: 'swm-03-drill-cards',
      text: 'Settings › Your plan › <b>Drill cards</b> opens a plan-blue card, “24 cards: swim drills, strength and mobility”, the blue button <b>Swim video check</b> and, under <b>SWIM DRILLS</b>, a grid of tiles, each its own colour. Press one to open it.',
      real: 'Settings › Your plan › Drill cards' },
    { kind: 'look', head: 'One drill card', shot: 'swm-04-drill-card',
      text: 'A card opens with a blue head naming the drill, here <b>Catch-up</b>, a line drawing, steps numbered 1 to 3 and, at the foot, <b>WHAT IT TRAINS</b>. It is words and a drawing only; nothing changes in your plan.' },
    { kind: 'look', head: 'The Drill cards row on a swim', set: { screen: 'swm.swim' }, target: 'swm.drillrow',
      text: 'When a session’s words name a drill, a row under its title says which: <b>Drill cards: Catch-up, Fist</b>. A swim that only says “drill” gets <b>Drill cards: swim drills</b>. Strength and mobility sessions find their own cards too.',
      real: 'a session’s page' },
    { kind: 'try', head: 'Open the cards and close them', set: { screen: 'swm.swim' }, text: 'Press <b>Drill cards: Catch-up, Fist</b> to read the two cards, then press <b>Done</b>. On a Mac, Escape does the same as Done.',
      target: S => S.sheet ? 'swm.sheetdone' : 'swm.drillrow', until: S => S.swm_opened && S.swm_closed, ok: 'Each card has a drawing, three numbered steps and one line, WHAT IT TRAINS. Done or Escape closes the sheet.',
      robot: [['act', 'swm.cards'], ['act', 'swm.cardsdone']] },
    { kind: 'try', head: 'Find a card in Settings', set: { part: 'settings', screen: 'swm.settings' },
      text: 'All 24 cards live under <b>Drill cards</b> in Settings, in the group Your plan. Open it, then press the tile <b>SQUATS</b> under Strength.',
      target: S => S.screen === 'swm.settings' ? 'swm.row' : 'swm.tile:squats', until: S => S.screen === 'swm.card' && S.swm_card === 'squats',
      ok: 'The card has a head with its kind, STRENGTH, a drawing, three steps and what it trains. Each tile has its own colour; the colour only tells cards apart.',
      robot: [['act', 'swm.row'], ['act', 'swm.tile', 'squats']], real: 'Settings › Your plan › Drill cards' },
    { kind: 'look', head: 'The Swim video check', set: { part: 'settings', screen: 'swm.page' }, target: 'swm.pagechk',
      text: 'The same page has a full-colour button, <b>Swim video check</b>. A swim session has it too. You film one pool length, choose the video, and Claude gives three plain tips on your stroke.',
      real: 'Settings › Your plan › Drill cards, and a swim session' },
    { kind: 'try', head: 'Choose a video, then send', set: { part: 'settings', screen: 'swm.check' }, text: 'Press <b>Choose a video</b>. Six still pictures appear. Then press <b>Send to Claude · about 3 cents</b>.',
      target: S => S.swm_frames ? 'swm.send' : 'swm.choose', until: S => S.swm_tips, ok: 'Three tips, each with its own colour and a link to a drill card. The real app opens your Photos to choose; here the six pictures are pretend.',
      robot: [['act', 'swm.choose'], ['act', 'swm.send']] },
    { kind: 'look', head: 'Choose a video', shot: 'swm-05-check',
      text: 'The <b>Swim video check</b> page has a plan-blue card, <b>ONE POOL LENGTH, THREE TIPS</b>: film one length of front crawl from the side of the pool and choose it here. The button <b>Choose another video</b> picks a different one. Six still pictures appear in a grid.' },
    { kind: 'look', head: 'Three tips from six pictures', shot: 'swm-06-tips',
      text: 'The page shows the six still pictures in a grid, the line “Six still pictures go to Anthropic; the video stays on your device.” and three tip cards, each its own colour with a numbered circle and a link such as <b>Drill card: Catch-up</b>. The grey line says why Claude is resting.' },
    { kind: 'look', head: 'What goes where, and when it rests', set: { part: 'settings', screen: 'swm.check', swm_frames: true, swm_key: false }, target: 'swm.rest',
      text: 'Only the six still pictures go to Anthropic, never the video. Nothing is kept of them. It uses your own Claude key. Without a key, or without credit, one grey line says Claude is resting, and no button shows.',
      real: 'Settings › Claude' },
    { kind: 'check', head: 'Twenty minutes below the zone', text: 'A 45-minute run is planned in zone 2. You spent 25 minutes in zone 2 and 20 minutes below it, none above. What does the score say?',
      answers: ['Too hard', 'A bit hard', 'On target'], right: 2, ok: 'On target. Only time above the zone counts, so time below it never lowers the word. The grey line may add that most of it was below the zone.' },
    { kind: 'check', head: 'You press Send to Claude', text: 'You have chosen a video of one pool length. What goes to Anthropic when you press <b>Send to Claude · about 3 cents</b>?',
      answers: ['The whole video', 'Six still pictures taken from it', 'Your whole plan and your swim times'], right: 1, ok: 'Six still pictures. The video stays on your device, and neither the pictures nor the video copy are kept afterwards.' },
  ],
});
})();
