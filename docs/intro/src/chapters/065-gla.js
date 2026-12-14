/* Chapter 6b — At a glance (2.25 and 2.26): the whole season on one page, amber. A row in the side list on the iPad and the Mac,
   the sixth tab, Glance, on the iPhone. Sources: GlancePage (tiles, chart, cards), AMSWorkoutSyncApp (BottomBar), KeyGuide, SideKeyHint.
   Every figure comes from the guide picture's invented plan. */
const GLA_TILES = [['104', 'days to race', 'Lakeside Half · Sun 14 Mar'], ['59h 58m', 'done of 73h 35m planned so far', '81 % kept'], ['—', 'main sessions', 'no star in this plan'],
  ['Build', 'now · week 14 of 28', 'build week'], ['170h 05m', 'whole season', 'about 6.1 h in a load week'], ['1', 'extras · 35m', '0 count as training']];
const GLA_BARS = [[40, 30], [40, 36], [38, 20], [26, 10], [40, 33], [38, 17], [40, 36], [26, 14], [54, 50], [58, 52], [58, 54], [40, 22], [60, 46], [60, 0], [60, 0], [38, 0]];
const glaTiles = wide => `<div class="gla-tiles${wide ? ' gla-w' : ''}">${GLA_TILES.map((t, i) => `<button class="gla-tile" data-act="gla.tile" data-t="gla.tile${i ? ':' + i : ''}"><b class="${i === 0 ? 'gla-race' : ''}">${esc(t[0])}</b><span>${i === 2 ? icon('star') + ' ' : ''}${esc(t[1])}</span><small>${i === 2 ? 'no ' + icon('star') + ' in this plan' : esc(t[2])}</small></button>`).join('')}</div>`;
const glaChart = () => `<div class="k-card" data-t="gla.chart"><b class="gla-h">Hours, week by week</b><div class="gla-bars">${GLA_BARS.map(([p, d], i) =>
  `<span class="gla-bar${i === 13 ? ' gla-now' : ''}" style="height:${p}px"><i style="height:${d}px"></i></span>`).join('')}</div></div>`;
CHAPTER({
  id: 'gla',
  title: 'At a glance',
  icon: 'mobility',
  needs: 'Nothing. The page only gathers what the app already holds: your plan, what you did and your zones.',
  gives: 'You can read the whole season on one page: days to the race, hours done and due, the phase, every week as a bar, and the rules for bending the plan.',
  start: () => ({ device: 'phone', part: 'today', screen: 'gla.today', gla_tap: 0 }),
  screens: {
    'gla.today': S => `<h1 class="k-h1">Today</h1><div class="k-card"><b>This week</b><span class="k-muted">1h 16m of 3h 40m</span>${K.bar(35)}</div>
      <p class="k-muted k-small">Look at the tabs below: since 2.25 there are six.</p>`,
    'gla.other': S => `<h1 class="k-h1">${esc(partName(S.part))}</h1><p class="k-muted">This part has its own chapter.</p>`,
    'gla.page': S => `<h1 class="k-h1">At a glance</h1>${glaTiles()}${glaChart()}
      <div class="k-card" data-t="gla.phases"><b class="gla-h">Phases</b>
        ${[['Base', 100, false], ['Build', 48, true], ['Peak', 0, false], ['Taper', 0, false]].map(([n, p, now]) => `<div class="gla-ph"><span><b class="k-small">${n}</b>${now ? '<em>now</em>' : ''}</span><span class="gla-track"><i style="width:${p}%"></i></span></div>`).join('')}</div>`,
    'gla.wide': S => `<h1 class="k-h1">At a glance</h1>${glaTiles(true)}`,
  },
  actions: {
    tab(arg, S) { S.part = arg; S.screen = arg === 'glance' ? 'gla.page' : arg === 'today' ? 'gla.today' : 'gla.other'; },
    side(arg, S) { S.part = arg; S.screen = arg === 'glance' ? 'gla.wide' : 'gla.other'; },
    'gla.tile'(arg, S) { S.gla_tap++; toast('Nothing happens: At a glance only shows what is already in the app.'); },
  },
  steps: [
    { kind: 'look', head: 'The season on one page', shot: 'gla-01-glance', set: { device: 'pad' }, only: 'iPad and Mac',
      text: 'The real <b>At a glance</b> page on an iPad, with an invented plan. It is amber, like the race flag. In the side list it is a row between <b>Sessions</b> and <b>Body</b>. On the iPhone it is a sixth tab, <b>Glance</b>.',
      hint: 'Nothing on it can be changed. It only gathers what is already in the app.', real: 'At a glance (2.25)' },
    { kind: 'try', head: 'Open the Glance tab', text: 'Press <b>Glance</b> on the bar at the bottom.', target: 'tab.glance', only: 'iPhone',
      until: S => S.part === 'glance', ok: 'Amber is this page’s own colour, as green is Today’s. The tab between Sessions and Body is new in 2.25.', robot: [['act', 'tab', 'glance']] },
    { kind: 'look', head: 'Six tiles at the top', shot: 'gla-01-glance', set: { device: 'pad' },
      text: 'At the top stand six tiles. Days to the race, with its name and day. Hours done of hours planned so far, with the share kept. Main sessions, the ones with the star, done of due; this plan has none, so a dash. The phase you are in, with its week. Hours of the whole season. Extras.',
      hint: 'The picture is from before 2.49: there the second tile still says due and the third key sessions. A figure always stands right above its name; on the iPhone two tiles sit across.' },
    { kind: 'try', head: 'Press a tile', set: { part: 'glance', screen: 'gla.page' }, target: 'gla.tile', text: 'Press the first tile, the days to the race.',
      until: S => S.gla_tap > 0, ok: 'Nothing happens. The tiles only show; they are not buttons that open or change anything.', robot: [['act', 'gla.tile']] },
    { kind: 'look', head: 'Hours, week by week', shot: 'gla-01-glance', set: { device: 'pad' },
      text: 'The wide card below the tiles has a bar for every week up to the race. The outline is the time planned; the colour is what you did: swim blue, bike yellow, run green, strength orange, other grey. A thin strip under each bar has its phase colour, with the phase names under it. This week has a green outline.',
      hint: 'Above a bar, T marks a test week and S a race simulation in that week; the flag marks the race week.' },
    { kind: 'look', head: 'The race and how the plan is built', shot: 'gla-01-glance', set: { device: 'pad' },
      text: 'Under the chart, at the left, the race card: its name, the day, and the distances when the name says its kind, here 1.9 km swim, 90 km bike and 21.1 km run. Below it <b>How the plan is built</b>: Rest day, Swims, Strength, Load week, Biggest week and Phases, all counted from your plan.' },
    { kind: 'look', head: 'Tests and zones', shot: 'gla-01-glance', set: { device: 'pad' },
      text: 'In the middle column, <b>Tests and zones</b>: the numbers in use, here 156 threshold pulse, 114 swim /100 m and 74 weight, a line saying which test they come from, and the zone tables, Pulse and Swim /100 m. A filled dot is a test week that is past, a ring one still to come.',
      hint: 'The dots for the test weeks stand above the numbers when the plan has test weeks; this picture’s plan has none.' },
    { kind: 'look', head: 'Rules and where the hours went', shot: 'gla-01-glance', set: { device: 'pad' },
      text: 'At the right, <b>Rules for bending the plan</b>: six short rules, Protect, Drop first, Missed a day, Back from illness, Warning signs and Never shrinks. They are fixed advice, the same for every plan. Under them, <b>Where the hours went</b>: each sport’s hours, its share and the plan’s share, like “Swim 11h 12m, 19 % · plan 20 %”.',
      hint: 'Since 2.49 Back from illness reads: rest until you have felt well for 2 full days; then half the minutes and all easy, then three quarters. The picture still shows the older words.' },
    { kind: 'look', head: 'Phases on the iPhone', set: { part: 'glance', screen: 'gla.page' }, target: 'gla.phases', only: 'iPhone',
      text: 'On the iPhone a <b>Phases</b> card stands under the chart: a row for each phase with its weeks, its dates, its hours a week and an amber bar for how much of it is done. The phase you are in says <b>now</b>.',
      hint: 'Wide screens do not need it: the strip under the bars already names the phases.' },
    { kind: 'try', head: 'Find it in the side list', set: { device: 'pad', part: 'today', screen: 'gla.today' }, target: 'side.glance', only: 'iPad and Mac',
      text: 'Press <b>At a glance</b> in the side list.', until: S => S.part === 'glance', ok: 'It stands between Sessions and Body. On a keyboard, ⌘4 opens it.', robot: [['act', 'side', 'glance']] },
    { kind: 'check', head: 'What can you change here?', text: 'You press a tile and a bar on At a glance. What does the app change?',
      answers: ['The planned hours of that week', 'Nothing: the page only gathers what the app already holds', 'The race day'], right: 1,
      ok: 'Right. To change the plan, use Sessions or Plan; At a glance only shows.' },
    { kind: 'check', head: 'Which key opens it?', only: 'iPad and Mac', text: 'Before 2.25 Body was ⌘4. Which key opens At a glance now, and what happened to the others?',
      answers: ['⌘4; Body, Progress and Settings each moved up by one', '⌘7; the others stay', '⌘4; Body, Progress and Settings stay'], right: 0,
      ok: 'Right. ⌘1 to ⌘7: Today, Plan, Sessions, At a glance, Body, Progress, Settings. Hold ⌘ to see them in the side list.' },
  ],
});
