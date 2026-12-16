/* Chapter 6b — At a glance (2.25, 2.26; since 2.50 it is the top and the foot of Progress, no page or tab of its own). The season's parts keep
   their amber inside the purple Progress page. Sources: GlancePage (SeasonParts, GlanceChart), ProgressView (RoadCard, order of the cards),
   ProgressHidden (the closing line), KeyGuide. Every figure comes from the guide picture's invented plan. */
const GLA_TILES = [['—', 'main sessions', 'no star in this plan'], ['Build', 'now · week 14 of 28', 'build week'], ['1', 'extras · 35m', '0 count as training']];
const GLA_BARS = [[40, 30], [40, 36], [38, 20], [26, 10], [40, 33], [38, 17], [40, 36], [26, 14], [54, 50], [58, 52], [58, 54], [40, 22], [60, 46], [60, 0], [60, 0], [38, 0]];
const glaTiles = wide => `<div class="gla-tiles${wide ? ' gla-w' : ''}">${GLA_TILES.map((t, i) => `<button class="gla-tile" data-act="gla.tile" data-t="gla.tile${i ? ':' + i : ''}"><b>${esc(t[0])}</b><span>${i === 0 ? icon('star') + ' ' : ''}${esc(t[1])}</span><small>${i === 0 ? 'no ' + icon('star') + ' in this plan' : esc(t[2])}</small></button>`).join('')}</div>`;
const glaChart = () => `<div class="k-card" data-t="gla.chart"><b class="gla-h">Hours, week by week</b><div class="gla-bars">${GLA_BARS.map(([p, d], i) =>
  `<span class="gla-bar${i === 13 ? ' gla-now' : ''}" style="height:${p}px"><i style="height:${d}px"></i></span>`).join('')}</div></div>`;
const glaRace = () => `<div class="k-card" data-t="gla.race"><div class="k-line"><b class="gla-big">15</b><span class="k-muted">weeks to go</span></div><span class="k-muted k-small">Sunday 14 March 2027</span></div>`;
const glaRaceCard = () => `<div class="k-card" data-t="gla.racecard"><b class="gla-race">Lakeside Half</b><span class="k-small"><b>1.9 km swim</b> · <b>90 km bike</b> · <b>21.1 km run</b></span><span class="k-small"><b class="gla-s">S</b> Race simulation · Sat 30 Jan · week 21</span></div>`;
const glaPhases = () => `<div class="k-card" data-t="gla.phases"><b class="gla-h">Phases</b>
  ${[['Base', 100, false], ['Build', 48, true], ['Peak', 0, false], ['Taper', 0, false]].map(([n, p, now]) => `<div class="gla-ph"><span><b class="k-small">${n}</b>${now ? '<em>now</em>' : ''}</span><span class="gla-track"><i style="width:${p}%"></i></span></div>`).join('')}</div>`;
const GLA_JUMP = [['Race', '15 weeks'], ['Fitness', '47'], ['Load', '0m'], ['Routes', 'Map'], ['Done', '87 of 104'], ['Bests', '4'], ['Month', 'October']];
const glaJump = () => `<div class="gla-tiles" data-t="gla.jumps">${GLA_JUMP.map(t => `<button class="gla-tile" data-act="gla.jump"><span>${t[0]}</span><b>${t[1]}</b></button>`).join('')}</div><span class="k-small k-muted">Tap a tile to jump to that part</span>`;
const glaRef = () => `<div class="k-card" data-t="gla.zones"><b class="gla-h">Tests and zones</b><span class="k-small">156 threshold pulse · 114 swim /100 m · 74 weight</span><span class="k-small k-muted">The zone tables follow; a filled dot is a test week that is past, a ring one still to come.</span></div>
  <div class="k-card" data-t="gla.rules"><b class="gla-h">Rules for bending the plan</b>${['Protect', 'Drop first', 'Missed a day', 'Back from illness', 'Warning signs', 'Never shrinks'].map(r => `<span class="k-small"><b>${r}</b></span>`).join('')}</div>
  <div class="k-card" data-t="gla.sports"><b class="gla-h">Where the hours went</b><span class="k-small">Swim 11h 12m, 19 % · plan 20 %</span></div>
  <div class="k-card" data-t="gla.built"><b class="gla-h">How the plan is built</b><span class="k-small">Rest day · Swims · Strength · Load week · Biggest week · Phases</span></div>`;
const glaHint = () => `<span class="k-small k-muted">2 parts appear once more is logged</span>`;
CHAPTER({
  id: 'gla',
  title: 'At a glance',
  icon: 'mobility',
  needs: 'Nothing. The season’s parts only gather what the app already holds: your plan, what you did and your zones.',
  gives: 'You can read the whole season on Progress: the hours week by week, days to the race, the phase, and the rules for bending the plan.',
  start: () => ({ device: 'phone', part: 'progress', screen: 'gla.page', gla_tap: 0 }),
  screens: {
    'gla.today': S => `<h1 class="k-h1">Today</h1><div class="k-card"><b>This week</b><span class="k-muted">1h 16m of 3h 40m</span>${K.bar(35)}</div>
      <p class="k-muted k-small">Look at the tabs below: there are six.</p>`,
    'gla.other': S => `<h1 class="k-h1">${esc(partName(S.part))}</h1><p class="k-muted">This part has its own chapter.</p>`,
    'gla.page': S => `<h1 class="k-h1">Progress</h1>${glaChart()}${glaJump()}${glaRace()}${glaTiles(S.device === 'pad')}${S.device === 'pad' ? '' : glaPhases()}`,
    'gla.ref': S => `<h1 class="k-h1">Progress</h1>${glaRef()}`,
    'gla.low': S => `<h1 class="k-h1">Progress</h1>${glaRaceCard()}${glaPhases()}`,
  },
  actions: {
    tab(arg, S) { S.part = arg; S.screen = arg === 'progress' ? 'gla.page' : arg === 'today' ? 'gla.today' : 'gla.other'; },
    side(arg, S) { S.part = arg; S.screen = arg === 'progress' ? 'gla.page' : arg === 'today' ? 'gla.today' : 'gla.other'; },
    'gla.jump'() { toast('A coloured tile jumps to its part of Progress.'); },
    'gla.tile'(arg, S) { S.gla_tap++; toast('Nothing happens: the season’s parts only show what is already in the app.'); },
  },
  steps: [
    { kind: 'look', head: 'The season on top of Progress', shot: 'gla-01-glance', set: { device: 'pad' }, only: 'iPad and Mac',
      text: 'The real <b>Progress</b> page on an iPad, with an invented plan. Since 2.50 <b>At a glance</b> is no page of its own: the season’s hours stand at the very top of Progress, coloured tiles under them jump to each part, and the season’s other parts stand further down.',
      hint: 'Nothing on it can be changed. It only gathers what is already in the app.', real: 'Progress' },
    { kind: 'try', head: 'Open Progress', set: { part: 'today', screen: 'gla.today' }, text: 'Press <b>Progress</b> on the bar at the bottom.', target: 'tab.progress', only: 'iPhone',
      until: S => S.part === 'progress', ok: 'The iPhone has six tabs: Today, Sessions, Body, Coach, Progress and Settings. The Glance tab is gone; its page is now the top of Progress.', robot: [['act', 'tab', 'progress']] },
    { kind: 'try', head: 'Find Progress in the side list', set: { device: 'pad', part: 'today', screen: 'gla.today' }, target: 'side.progress', only: 'iPad and Mac',
      text: 'Press <b>Progress</b> in the side list.', until: S => S.part === 'progress', ok: 'The side list has six rows now: Today, Plan, Body, Coach, Progress and Settings. On a keyboard, ⌘5 opens Progress.', robot: [['act', 'side', 'progress']] },
    { kind: 'look', head: 'Hours, week by week', shot: 'gla-01-glance', set: { device: 'pad' },
      text: 'The first card on Progress has a bar for every week up to the race. The outline is the time planned; the colour is what you did: swim blue, bike yellow, run green, strength orange, other grey. A thin strip under each bar has its phase colour, with the phase names under it. This week has a green outline.',
      hint: 'Above a bar, T marks a test week and S a race simulation in that week; the flag marks the race week.' },
    { kind: 'look', head: 'Jump tiles, the race and three tiles', shot: 'gla-01-glance', set: { device: 'pad' },
      text: 'Under the chart, coloured tiles jump to each part: Race, Fitness, Load, Routes, Done, Bests, Month. Then the race card: the weeks to go (days once it is three weeks or less), the race day, the phases as one strip. Further down three plain tiles: main sessions (a dash here), the phase you are in, and extras.',
      hint: 'Hours done, hours planned and the whole season’s hours are said once, on the race card; they are no longer tiles. A figure always stands right above its name.' },
    { kind: 'try', head: 'Press a tile', target: 'gla.tile:1', text: 'Press the second of the three plain tiles under the race card, the phase you are in.',
      until: S => S.gla_tap > 0, ok: 'Nothing happens. These three tiles only show; they do not open or change anything. The coloured tiles above the race card are the ones that jump.', robot: [['act', 'gla.tile']] },
    { kind: 'look', head: 'Phases on the iPhone', set: { screen: 'gla.low' }, target: 'gla.phases', only: 'iPhone',
      text: 'On the iPhone a <b>Phases</b> card stands under the tiles: a row for each phase with its weeks, its dates, its hours a week and an amber bar for how much of it is done. The phase you are in says <b>now</b>.',
      hint: 'Wide screens do not need it: the strip under the bars already names the phases.' },
    { kind: 'look', head: 'The race and its simulations', set: { screen: 'gla.low' }, target: 'gla.racecard',
      text: 'When the plan names a race, a card carries its name and the distances when the name says its kind, here 1.9 km swim, 90 km bike and 21.1 km run. Under them a line with an <b>S</b> for each race simulation, with its day and week.',
      hint: 'The race day is not repeated here: it stands on the race card above.' },
    { kind: 'look', head: 'How the plan is built, tests and zones', set: { screen: 'gla.ref' },
      text: 'Near the foot: <b>How the plan is built</b> with Rest day, Swims, Strength, Load week, Biggest week and Phases, counted from your plan, and <b>Tests and zones</b>: the numbers in use, here 156 threshold pulse, 114 swim /100 m and 74 weight, and the zone tables. A filled dot is a test week that is past, a ring one still to come.',
      hint: 'Tests and zones stands only when the plan has test weeks or you have entered zones.' },
    { kind: 'look', head: 'Rules and where the hours went', set: { screen: 'gla.ref' },
      text: 'Also <b>Rules for bending the plan</b>: six short rules, Protect, Drop first, Missed a day, Back from illness, Warning signs and Never shrinks. They are fixed advice, the same for every plan. Last, <b>Where the hours went</b>: each sport’s hours, its share and the plan’s share, like “Swim 11h 12m, 19 % · plan 20 %”.',
      hint: 'It counts the whole season so far. The twelve-week version of this card is gone from Progress.' },
    { kind: 'look', head: 'Parts that wait for something to show', set: { screen: 'gla.low' },
      text: 'A part with nothing to show yet is left out, not shown empty. At the foot of Progress one purple line counts them, like “2 parts appear once more is logged”. There is no line when nothing waits.',
      hint: 'Where the hours went waits for the first hours done; Tests and zones for a test week or zones.' },
    { kind: 'check', head: 'What can you change here?', text: 'You press a tile and a bar in the season’s parts. What does the app change?',
      answers: ['The planned hours of that week', 'Nothing: the parts only gather what the app already holds', 'The race day'], right: 1,
      ok: 'Right. To change the plan, use Sessions or Plan; the season’s parts only show.' },
    { kind: 'check', head: 'Where did the Glance tab go?', text: 'Before 2.50 the iPhone had a Glance tab. Where is the season’s page now?',
      answers: ['In Settings', 'At the top of Progress, with its other cards further down', 'It is gone for good'], right: 1,
      ok: 'Right. The link amsworkoutsync://glance opens Progress too. On iPad and Mac, ⌘5 opens Progress.' },
  ],
});
