/* Chapter 6b — Plan maker and week shape (2.18, moved to Settings in 2.21; since 2.50 My week shape stands at the top of Settings, under Away).
   Settings › My week shape (the days grid, three menus, "Lay out my coming weeks this way") and Settings › Your plan › Make a new plan (the form Plan maker, the draft, Claude's look, the switch). Words from
   WeekShapeView, PlanMakerView, WeekShape, PlanMaker, DraftSwitch (spec A, B). State keys pmk_, screens pmk., actions pmk.
   All figures are invented: a half-distance race on Sunday 2 May 2027, first Monday 21 September 2026. */
(() => {
const DAYS = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'], SHORT = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const SPORTS = ['swim', 'bike', 'run', 'strength', 'mobility'], LABEL = { swim: 'Swim', bike: 'Bike', run: 'Run', strength: 'Strength', mobility: 'Mobility' };
const STD = () => [['swim', 'mobility'], ['bike', 'strength'], ['run', 'mobility'], ['swim', 'run', 'strength'], ['mobility'], ['bike', 'run'], ['swim', 'run']];
const DIST = [['sprint', 'Sprint'], ['olympic', 'Olympic'], ['half', 'Half (70.3)'], ['full', 'Full']];
const FEWEST = { sprint: 6, olympic: 8, half: 12, full: 16 };
const WEEKS_TO_RACE = 32;
const FROMS = [['2026-10-05', 'Mon 5 Oct 2026', 202, 31, 12], ['2026-10-12', 'Mon 12 Oct 2026', 196, 25, 18], ['2026-10-19', 'Mon 19 Oct 2026', 190, 19, 24]];
const BLOCKS = [['Base', 15], ['Build', 13], ['Peak', 2], ['Taper', 1], ['Race week', 1], ['Post-season', 2]];
const WEEKS = [[1, 'Mon 21 Sep', '6h 00m', 'Base 1', '', 'Swim 2 · Bike 2 · Run 3 · Strength 1 · Mobility 2', 62], [2, 'Mon 28 Sep', '6h 20m', 'Base 1', '', 'Swim 2 · Bike 2 · Run 3 · Strength 2 · Mobility 2', 66],
  [3, 'Mon 5 Oct', '4h 15m', 'Base 1', 'Easy week', 'Swim 2 · Bike 2 · Run 2 · Strength 1 · Mobility 2', 44], [4, 'Mon 12 Oct', '6h 40m', 'Base 2', '', 'Swim 2 · Bike 2 · Run 3 · Strength 2 · Mobility 2', 70],
  [5, 'Mon 19 Oct', '7h 00m', 'Base 2', '', 'Swim 3 · Bike 2 · Run 3 · Strength 2 · Mobility 2', 73]];
const SESSIONS = [['Monday 21 September', [['swim', 'Easy swim', '35m · Z2', 'Aerobic base']]], ['Tuesday 22 September', [['bike', 'Easy ride', '45m · Z2', 'Aerobic base'], ['strength', 'Strength A', '30m · RPE 7–8', 'Strength']]],
  ['Wednesday 23 September', [['run', 'Easy run', '30m · Z2', 'Aerobic base'], ['mobility', 'Mobility', '30m', 'Mobility']]], ['Saturday 26 September', [['bike', 'Long ride, steady', '55m · Z2', 'Endurance']]]];

const hrs = h => Number.isInteger(h) ? String(h) : h.toFixed(1);
const norm = S => {
  const d = S.pmk_days.map(l => SPORTS.filter(s => l.includes(s))), ride = S.pmk_ride, run = S.pmk_run, off = S.pmk_rest;
  if (off !== ride && !d[ride].includes('bike')) d[ride] = SPORTS.filter(s => d[ride].includes(s) || s === 'bike');
  if (off !== run && !d[run].includes('run')) d[run] = SPORTS.filter(s => d[run].includes(s) || s === 'run');
  d[off] = d[off].filter(s => s === 'mobility');
  S.pmk_days = d;
};
const shapeProblems = S => {
  const o = [];
  if (S.pmk_ride === S.pmk_run) o.push('The long ride and the long run are on the same day.');
  if (S.pmk_rest === S.pmk_ride) o.push('The rest day is the long ride day.');
  if (S.pmk_rest === S.pmk_run) o.push('The rest day is the long run day.');
  return o;
};
const snap = S => JSON.stringify([S.pmk_days, S.pmk_ride, S.pmk_run, S.pmk_rest]);
const dirty = S => !S.pmk_saved || snap(S) !== S.pmk_snap;
const summary = S => `Long ride ${SHORT[S.pmk_ride]} · long run ${SHORT[S.pmk_run]} · rest ${SHORT[S.pmk_rest]}`;
const formProblems = S => { const o = []; if (!(S.pmk_lo >= 3)) o.push('At least 3 hours a week.'); if (!(S.pmk_hi >= S.pmk_lo)) o.push('The high must be at least the low.'); if (!(S.pmk_hi <= 20)) o.push('At most 20 hours a week.'); return o; };
const raceWords = S => S.pmk_name.trim() || (DIST.find(d => d[0] === S.pmk_dist)[1] + ' race');
const distWords = S => DIST.find(d => d[0] === S.pmk_dist)[1];
const moves = S => { const m = []; if (S.pmk_ride !== 5) m.push(`Sat ride → ${SHORT[S.pmk_ride]}`); if (S.pmk_run !== 6) m.push(`Sun run → ${SHORT[S.pmk_run]}`); return m; };
const swapped = () => { const S = { pmk_days: STD(), pmk_ride: 6, pmk_run: 5, pmk_rest: 4 }; norm(S); return { pmk_days: S.pmk_days, pmk_ride: 6, pmk_run: 5, pmk_rest: 4, pmk_saved: true, pmk_snap: snap(S) }; };
const btn = (label, a, o = {}) => `<button class="pmk-btn${o.main ? ' pmk-main' : ''}${o.out ? ' pmk-out' : ''}${o.danger ? ' pmk-danger' : ''}" data-act="${a}"${o.arg !== undefined ? ` data-arg="${esc(o.arg)}"` : ''}${o.t ? ` data-t="${o.t}"` : ''}${o.off ? ' disabled' : ''}>${esc(label)}</button>`;
const topbar = (left, la, right, ra, rt, roff) => `<div class="k-top">${btn(left, la, { out: true, t: la })}<span class="k-sp"></span>${right ? btn(right, ra, { main: true, t: rt, off: roff }) : ''}</div>`;
const card = (cap, hue, inner, t) => `<div class="pmk-card pmk-${hue}"${t ? ` data-t="${t}"` : ''}><span class="pmk-cap">${cap}</span>${inner}</div>`;
const chip = (text, on, a, arg, t, off) => `<button class="pmk-chip${on ? ' pmk-on' : ''}" data-act="${a}" data-arg="${arg}" data-t="${t}"${off ? ' disabled' : ''}>${esc(text)}</button>`;

CHAPTER({
  id: 'pmk',
  title: 'Plan maker and week shape',
  icon: 'plan',
  needs: 'Your usual week in a few presses: which sports fit which day, and your long ride, long run and rest day. For a new season, a race, its date and the hours you can give a week.',
  gives: 'Coming weeks laid out to your own week, with one Undo; and a whole season drafted beside your plan, which changes nothing until you press Switch.',
  start: () => { const S = { pmk_days: STD(), pmk_ride: 5, pmk_run: 6, pmk_rest: 4 };
    return { device: 'phone', part: 'settings', screen: 'pmk.settings', sheet: null, ...S, pmk_saved: false, pmk_snap: snap(S),
      pmk_lo_done: false, pmk_lo_undone: false, pmk_lo_ask: false,
      pmk_name: '', pmk_dist: 'half', pmk_lo: 6, pmk_hi: 10, pmk_easy: 3, pmk_made: false, pmk_ask: 0, pmk_week: 1, pmk_delasked: false,
      pmk_from: '2026-10-05', pmk_switched: false, pmk_sw_ask: false, pmk_sw_undone: false }; },
  screens: {
    /* Settings, the group Your plan */
    'pmk.settings': S => `<h1 class="k-h1">Settings</h1>
      <div class="k-list">${K.nav('My week shape', 'pmk.shaperow', { t: 'pmk.shaperow', sub: (S.pmk_saved ? '' : 'Not set yet — ') + summary(S) })}${K.nav('Reminders', 'pmk.note')}</div><span class="k-cap">Your plan</span>
      <div class="k-list">${K.nav('Mobility and strength', 'pmk.note')}${K.nav('Drill cards', 'pmk.note')}
      ${K.nav(S.pmk_made ? 'Your new plan (draft)' : 'Make a new plan', 'pmk.makerow', { t: 'pmk.makerow', sub: S.pmk_made ? 'Ready to look at — your plan stays until you switch' : 'A draft of a new season beside your plan — you switch when you choose' })}
</div>`,
    /* My week shape */
    'pmk.shape': S => { const p = shapeProblems(S), d = dirty(S);
      return `${topbar(S.pmk_saved && !d ? 'Done' : 'Cancel', 'pmk.close', 'Save', 'pmk.save', 'pmk.save', !d || p.length > 0)}
      <div class="pmk-hero"><span class="pmk-cap">MY WEEK SHAPE</span><b class="pmk-big" data-t="pmk.summary">${summary(S)}</b><span class="k-small">Which sports fit each day. The plan maker builds new plans this way, and your coming weeks can be laid out this way.</span></div>
      ${card('THE DAYS', 'indigo', `<span class="k-muted k-small">Tap a sport to say it fits that day. The rest day holds mobility at most.</span>
        ${DAYS.map((n, d) => `<span class="pmk-day"><span class="k-line"><b>${n}</b>${d === S.pmk_rest ? '<span class="k-muted k-small">rest day</span>' : ''}${d === S.pmk_ride ? '<span class="k-muted k-small">long ride</span>' : ''}${d === S.pmk_run ? '<span class="k-muted k-small">long run</span>' : ''}</span>
          <span class="pmk-chips">${SPORTS.map(s => chip(LABEL[s], S.pmk_days[d].includes(s) && !(d === S.pmk_rest && s !== 'mobility'), 'pmk.chip', d + ':' + s, `pmk.chip:${d}:${s}`, d === S.pmk_rest && s !== 'mobility')).join('')}</span></span>`).join('')}`)}
      ${card('THE LONG DAYS AND THE REST DAY', 'gold', `<span class="k-line"><b>Long ride</b>${K.select('pmk_ride', S, DAYS.map((n, i) => [i, n]), { t: 'pmk.menu.ride' })}</span>
        <span class="k-line"><b>Long run</b>${K.select('pmk_run', S, DAYS.map((n, i) => [i, n]), { t: 'pmk.menu.run' })}</span>
        <span class="k-line"><b>Rest day</b>${K.select('pmk_rest', S, DAYS.map((n, i) => [i, n]), { t: 'pmk.menu.rest' })}</span>`)}
      ${p.length ? `<div class="pmk-problem" data-t="pmk.problems">${p.map(x => `<span>${esc(x)}</span>`).join('')}</div>` : ''}
      ${card('YOUR COMING WEEKS', 'rust', d ? `<span class="k-muted k-small" data-t="pmk.savefirst">Save first, then lay out your coming weeks this way.</span>`
        : `<span class="k-muted k-small">Shows first what would move. Only sessions after today that are not done, in ordinary weeks.</span>${K.btn('Lay out my coming weeks this way', 'pmk.layopen', { main: true, t: 'pmk.layopen' })}`)}`; },
    /* Lay out my weeks */
    'pmk.layout': S => { const m = moves(S), n = m.length * 7;
      return `${topbar(S.pmk_lo_done ? 'Done' : 'Cancel', 'pmk.layclose')}
      <div class="pmk-hero"><span class="pmk-cap">LAY OUT MY COMING WEEKS</span><span class="k-line"><b class="pmk-huge" data-t="pmk.count">${S.pmk_lo_done ? n : m.length ? n : 0}</b><b>${n === 1 ? 'session moves' : 'sessions move'}</b>${S.pmk_lo_done || !m.length ? '' : '<span>in 7 weeks</span>'}</span><span class="k-small">${summary(S)}</span></div>
      ${S.pmk_lo_done ? `<div class="pmk-card pmk-slate"><b data-t="pmk.lodone">${S.pmk_lo_undone ? 'Undone: your sessions are back on their days.' : `Done: ${n} sessions moved. One Undo takes them all back.`}</b>
        ${S.pmk_lo_undone ? '' : K.btn('Undo', 'pmk.loundo', { t: 'pmk.loundo', danger: true })}</div>
        ${S.pmk_lo_ask && !S.pmk_lo_undone ? `<div class="pmk-card pmk-gold"><b>Undo the lay-out?</b><span class="k-small">The moved sessions go back to their days. What you have logged since stays.</span>
          <span class="k-line">${K.btn('Undo', 'pmk.loconfirm', { t: 'pmk.loconfirm', danger: true })}${K.btn('Keep the lay-out', 'pmk.lokeep', { t: 'pmk.lokeep' })}</span></div>` : ''}`
      : m.length ? `${['WEEK OF MON 21 SEP', 'WEEK OF MON 28 SEP'].map((w, i) => `<div class="pmk-card pmk-${i ? 'gold' : 'indigo'}"><span class="pmk-cap">${w}</span>${m.map(x => `<span>${esc(x)}</span>`).join('')}</div>`).join('')}
        <span class="k-muted k-small">And 5 more weeks the same way.</span>
        <span class="k-muted k-small">Never moved: sessions on or before today, done or missed sessions, tests, races, easy weeks, test weeks, race week and your away days. Each session stays in its own week.</span>
        <span class="k-line">${K.btn('Change my plan', 'pmk.take', { main: true, t: 'pmk.take' })}${K.btn('Train as planned', 'pmk.layclose', { t: 'pmk.lokeepplan' })}</span>`
      : `<div class="pmk-card pmk-indigo"><span>Nothing to move: your coming weeks already fit this shape, or their sessions are done, tests, races or in special weeks.</span></div>`}`; },
    /* Plan maker: the form */
    'pmk.form': S => { const p = formProblems(S), fewest = FEWEST[S.pmk_dist];
      return `${topbar('Cancel', 'pmk.formclose', 'Save', 'pmk.make', 'pmk.save2', p.length > 0)}
      <div class="pmk-hero pmk-amberhero"><span class="pmk-cap">PLAN MAKER</span><b class="pmk-big">A new season plan, made as a draft</b><span class="k-small">It sits beside your plan: your plan is not changed until you switch.</span></div>
      ${card('THE RACE', 'indigo', `${K.input('pmk_name', S, { ph: 'Race name', t: 'pmk.name' })}<span class="k-line"><b>Race date</b><span class="k-muted">Sun 2 May 2027</span></span>
        <span class="pmk-chips">${DIST.map(d => chip(d[1], S.pmk_dist === d[0], 'pmk.dist', d[0], 'pmk.dist:' + d[0])).join('')}</span>`)}
      ${card('THE WEEKS', 'gold', `<span class="k-line"><b>First day</b><span class="k-muted">Mon 21 Sep 2026</span></span><span class="k-muted k-small">Always a Monday: Mon 21 Sep 2026. Unless you pick another, the Monday after your plan’s last session.</span>
        <span class="k-line"><b class="pmk-fig" data-t="pmk.weeks">${WEEKS_TO_RACE}</b><b class="k-small">weeks to the race, race week included</b></span>`)}
      ${card('HOURS A WEEK', 'magenta', `${['Lowest|pmk_lo', 'Highest|pmk_hi'].map(x => { const [n, k] = x.split('|'); return `<span class="pmk-hrow"><b>${n}</b><b class="pmk-fig">${hrs(S[k])} h</b><span class="k-sp"></span>
          <button class="pmk-step" data-act="pmk.hrs" data-arg="${k}:-0.5" data-t="pmk.hrs:${k}:-">−</button><button class="pmk-step" data-act="pmk.hrs" data-arg="${k}:0.5" data-t="pmk.hrs:${k}:+">+</button></span>`; }).join('')}
        <span class="k-muted k-small">Ordinary weeks climb from the lowest to the highest; Peak is the highest.</span><b>An easy week</b>
        <span class="pmk-chips">${chip('Every 3rd week', S.pmk_easy === 3, 'pmk.easy', 3, 'pmk.easy:3')}${chip('Every 4th week', S.pmk_easy === 4, 'pmk.easy', 4, 'pmk.easy:4')}</span>
        <span class="k-muted k-small">Tests about every 8 weeks: a swim, a bike and a run test, in an easy week.</span>`)}
      ${card('MY WEEK SHAPE', 'rust', `<b>${summary(S)}</b><span class="k-muted k-small">The plan lays its sessions out this way. Mobility on the days your shape gives it, 30 min.</span>${K.btn('Change my week shape', 'pmk.note')}`)}
      ${p.length ? `<div class="pmk-problem" data-t="pmk.fproblems">${p.map(x => `<span>${esc(x)}</span>`).join('')}</div>` : ''}
      <span class="k-muted k-small">A ${distWords(S).toLowerCase()} plan needs at least ${fewest} weeks to the race.</span>
      ${btn('Make the draft', 'pmk.make', { main: true, t: 'pmk.makebtn', off: p.length > 0 })}`; },
    /* The draft */
    'pmk.draft': S => { const tweak = S.pmk_ask === 1 || S.pmk_ask === 2;
      return `${K.back('Settings', 'pmk.toset', { t: 'pmk.toset' })}
      <div class="pmk-hero pmk-amberhero" data-t="pmk.head"><span class="pmk-cap">DRAFT</span><b class="pmk-big">Draft — your plan is not changed</b><span class="k-small">${esc(raceWords(S))} · ${distWords(S)} · Sun 2 May 2027</span>
        <span class="k-small">${WEEKS_TO_RACE} weeks from Mon 21 Sep 2026 · ${hrs(S.pmk_lo)}–${hrs(S.pmk_hi)} h a week</span></div>
      ${S.pmk_switched ? card('IN YOUR PLAN', 'slate', `<b>${S.pmk_sw_undone ? 'Switched, then undone.' : 'New plan: ' + esc(raceWords(S)) + '.'}</b>`) : ''}
      ${card('THE SEASON', 'amber', `<span class="pmk-seasonbar">${BLOCKS.map((b, i) => `<i class="pmk-b${i}" style="flex:${b[1]}"></i>`).join('')}</span>
        <span class="pmk-legend">${BLOCKS.map((b, i) => `<span class="pmk-ink${i}"><b>${b[0]}</b> <span class="k-muted">${b[1]} wk</span></span>`).join('')}</span>`)}
      <div class="k-stats k-three">${K.stat(String(WEEKS_TO_RACE), 'WEEKS · to the race', { t: 'pmk.tile1' })}${K.stat('214', 'SESSIONS', { t: 'pmk.tile2' })}${K.stat('9h 30m', 'LONGEST WEEK', { t: 'pmk.tile3' })}</div>
      ${card('CLAUDE’S LOOK', 'indigo', `${S.pmk_ask ? ['The hours climb gently, with an easy week every third week.', 'Peak holds the longest weeks, then the taper brings them down.', 'A test comes in the first easy week, so your zones stay current.'].map(l => `<span>${esc(l)}</span>`).join('') : ''}
        ${S.pmk_ask === 1 ? `<b class="k-small">Claude picks, from the changes the rules allow:</b><span class="k-small">Base: 10 % more time each week</span>
          <span class="k-line">${btn('Use these changes', 'pmk.use', { main: true, t: 'pmk.use' })}${btn('Keep the draft as it is', 'pmk.keep', { out: true, t: 'pmk.keep' })}</span>` : ''}
        ${S.pmk_ask === 2 ? `<span class="k-muted k-small" data-t="pmk.taken">Taken: Base: 10 % more time each week.</span>` : ''}
        ${S.pmk_ask === 3 ? `<span class="k-muted k-small" data-t="pmk.kept">Nothing in the draft changed.</span>` : ''}
        ${S.pmk_ask === 0 ? `<span class="k-muted k-small">The draft’s weeks, hours and week shape — no names, no notes. It counts toward the 12 US dollars a month. Claude may only pick from the changes the rules allow.</span>${btn('Ask Claude to look it over', 'pmk.askc', { out: true, t: 'pmk.askc' })}` : ''}`)}
      <div class="pmk-weeks"><span class="pmk-cap pmk-rustink">THE WEEKS</span><span class="k-muted k-small">Tap a week to see its sessions.</span>
        ${WEEKS.map(w => `<button class="pmk-wrow" data-act="pmk.weekrow" data-arg="${w[0]}" data-t="pmk.wk:${w[0]}"><span class="k-line"><b>Week ${w[0]} · ${w[1]}</b><b class="pmk-fig">${w[2]}</b><span class="k-muted">›</span></span>
          <span class="k-small"><b>${w[3]}</b>${w[4] ? ' · <span class="k-muted">' + w[4] + '</span>' : ''}</span><span class="pmk-wbar"><i style="width:${w[6]}%"></i></span><span class="k-muted k-small">${w[5]}</span></button>`).join('')}
        <span class="k-muted k-small">The list goes on, week by week, to the end of the season.</span></div>
      ${btn('Switch to this plan', 'pmk.switchopen', { main: true, t: 'pmk.switchopen' })}<span class="k-muted k-small">You pick the first day and see what happens before anything changes.</span>
      <span class="k-line">${btn('Change the settings', 'pmk.edit', { out: true })}${btn('Delete draft', 'pmk.del', { danger: true, t: 'pmk.del' })}</span>`; },
    'pmk.week': S => `${K.back('New plan', 'pmk.weekback', { t: 'pmk.weekback' })}
      <div class="pmk-hero pmk-amberhero" data-t="pmk.weekhead"><span class="pmk-cap">WEEK 1 · BASE 1</span><b class="pmk-big">Mon 21 Sep – Sun 27 Sep</b><span class="k-line"><b class="pmk-huge2">6h 00m</b><span class="k-small">planned · 10 sessions</span></span><span class="k-small">A draft: nothing here is in your plan yet.</span></div>
      ${SESSIONS.map(([day, list]) => `<div class="pmk-card pmk-plain"><span class="pmk-cap pmk-ink0">${day.toUpperCase()}</span>${list.map(m => `<span class="k-line">${K.sport(m[0], { size: 30 })}<span class="k-col pmk-sw"><b>${m[1]}</b><span class="k-small">${m[2]}</span><span class="k-muted k-small">${m[3]}</span></span></span>`).join('')}</div>`).join('')}`,
    'pmk.switch': S => { const f = FROMS.find(x => x[0] === S.pmk_from) || FROMS[0], done = S.pmk_switched && S.screen === 'pmk.switch';
      return `${topbar(S.pmk_switched ? 'Done' : 'Cancel', 'pmk.swclose')}
      <div class="pmk-hero pmk-amberhero"><span class="pmk-cap">SWITCH TO THIS PLAN</span><b class="pmk-big">${esc(raceWords(S))}</b><span class="k-small">Nothing changes until you tap the button below. A safety copy of your plan is kept first.</span></div>
      ${S.pmk_switched ? `<div class="pmk-card pmk-slate"><b data-t="pmk.swdone">${S.pmk_sw_undone ? 'Undone: your plan is back as it was before the switch.' : `Done: ${f[2]} sessions added from ${f[1]}, ${f[3]} taken out.`}</b>
          ${S.pmk_sw_undone ? '' : `<span class="k-muted k-small">A safety copy was kept first. Undo takes the whole switch back.</span>${K.btn('Undo the switch', 'pmk.swundo', { danger: true, t: 'pmk.swundo' })}`}</div>
        ${S.pmk_sw_ask && !S.pmk_sw_undone ? `<div class="pmk-card pmk-gold"><b>Undo the switch?</b><span class="k-small">The new plan’s sessions are taken out again and the sessions it took out come back.</span>
          <span class="k-line">${K.btn('Undo', 'pmk.swconfirm', { danger: true, t: 'pmk.swconfirm' })}${K.btn('Keep it', 'pmk.swkeep')}</span></div>` : ''}`
      : `${card('THE FIRST DAY', 'gold', `<span class="k-line"><b>From</b>${K.select('pmk_from', S, FROMS.map(x => [x[0], x[1]]), { t: 'pmk.from' })}</span><span class="k-muted k-small">Always a Monday, after every session of your plan that must stay (done ones, tests and the race).</span>`)}
        ${card('WHAT HAPPENS', 'indigo', `<b data-t="pmk.words">From ${f[1]}: ${f[2]} sessions added. Nothing before that day changes.</b>
          <span class="k-small">${f[3]} sessions of your current plan from that day on are taken out (none of them done).</span><span class="k-small">The draft’s ${f[4]} sessions before that day are left out.</span>
          <span class="k-muted k-small">A safety copy of your plan is kept first (Settings › Safety copies). One Undo takes the whole switch back.</span>`)}
        ${btn('Switch from ' + f[1], 'pmk.swgo', { main: true, t: 'pmk.swgo' })}`}`; },
  },
  sheets: {
    'pmk.del': S => `<h3>Delete this draft?</h3><span class="k-small">The draft goes on all your devices. Your plan is not changed.</span>
      <div class="k-foot">${K.btn('Keep it', 'pmk.delkeep', { t: 'pmk.delkeep' })}${K.btn('Delete draft', 'pmk.delnow', { danger: true, t: 'pmk.delnow' })}</div>`,
  },
  actions: {
    'pmk.note'() { toast('This row has its own chapter.'); },
    'pmk.shaperow'(a, S) { S.screen = 'pmk.shape'; },
    'pmk.makerow'(a, S) { S.screen = S.pmk_made ? 'pmk.draft' : 'pmk.form'; },
    'pmk.close'(a, S) { S.screen = 'pmk.settings'; },
    'pmk.chip'(a, S) { const [d, s] = a.split(':'), l = S.pmk_days[+d]; if (l.includes(s)) l.splice(l.indexOf(s), 1); else l.push(s); S.pmk_days[+d] = SPORTS.filter(x => l.includes(x)); },
    in(k, S) { if (['pmk_ride', 'pmk_run', 'pmk_rest'].includes(k)) { S[k] = +S[k]; norm(S); } if (k === 'pmk_from') S.pmk_from = String(S.pmk_from); },
    'pmk.save'(a, S) { if (!shapeProblems(S).length && dirty(S)) { norm(S); S.pmk_snap = snap(S); S.pmk_saved = true; } },
    'pmk.layopen'(a, S) { S.screen = 'pmk.layout'; },
    'pmk.layclose'(a, S) { S.screen = 'pmk.shape'; },
    'pmk.take'(a, S) { S.pmk_lo_done = true; },
    'pmk.loundo'(a, S) { S.pmk_lo_ask = true; },
    'pmk.lokeep'(a, S) { S.pmk_lo_ask = false; },
    'pmk.loconfirm'(a, S) { S.pmk_lo_undone = true; S.pmk_lo_ask = false; },
    'pmk.formclose'(a, S) { S.screen = 'pmk.settings'; },
    'pmk.dist'(a, S) { S.pmk_dist = a; },
    'pmk.easy'(a, S) { S.pmk_easy = +a; },
    'pmk.hrs'(a, S) { const [k, d] = a.split(':'); S[k] = Math.min(20, Math.max(3, S[k] + +d)); },
    'pmk.make'(a, S) { if (!formProblems(S).length) { S.pmk_made = true; S.screen = 'pmk.draft'; } },
    'pmk.toset'(a, S) { S.screen = 'pmk.settings'; },
    'pmk.weekrow'(a, S) { if (a === '1') S.screen = 'pmk.week'; else toast('This practice copy opens Week 1.'); },
    'pmk.weekback'(a, S) { S.screen = 'pmk.draft'; },
    'pmk.askc'(a, S) { S.pmk_ask = 1; },
    'pmk.use'(a, S) { S.pmk_ask = 2; },
    'pmk.keep'(a, S) { S.pmk_ask = 3; },
    'pmk.edit'(a, S) { S.screen = 'pmk.form'; },
    'pmk.del'(a, S) { S.sheet = 'pmk.del'; S.pmk_delasked = true; },
    'pmk.delkeep'(a, S) { S.sheet = null; },
    'pmk.delnow'(a, S) { S.sheet = null; S.pmk_made = false; S.screen = 'pmk.settings'; toast('The draft is deleted. Your plan is not changed.'); },
    'pmk.switchopen'(a, S) { S.screen = 'pmk.switch'; },
    'pmk.swclose'(a, S) { S.screen = 'pmk.draft'; },
    'pmk.swgo'(a, S) { S.pmk_switched = true; },
    'pmk.swundo'(a, S) { S.pmk_sw_ask = true; },
    'pmk.swkeep'(a, S) { S.pmk_sw_ask = false; },
    'pmk.swconfirm'(a, S) { S.pmk_sw_undone = true; S.pmk_sw_ask = false; },
    key(k, S) { if (k === 'Escape') { if (S.sheet) S.sheet = null; else if (S.screen === 'pmk.shape' || S.screen === 'pmk.form') S.screen = 'pmk.settings'; } },
  },
  steps: [
    { kind: 'look', head: 'My week shape', shot: 'pmk-01-weekshape',
      text: 'At the top of Settings, under Away, the row <b>My week shape</b> opens this page. A slate card sums it up: <b>Long ride Sat · long run Sun · rest Fri</b>. Under <b>THE DAYS</b> each weekday has chips Swim, Bike, Run, Strength and Mobility; the rest day allows only Mobility. <b>Cancel</b> and <b>Save</b> are at the top.',
      real: 'Settings › My week shape' },
    { kind: 'try', head: 'Two long sessions, one day', text: 'Press <b>My week shape</b>. Then, under <b>THE LONG DAYS AND THE REST DAY</b>, choose <b>Saturday</b> for the long run. The long ride is on Saturday already.',
      target: S => S.screen === 'pmk.settings' ? 'pmk.shaperow' : 'pmk.menu.run', until: S => S.screen === 'pmk.shape' && S.pmk_run === S.pmk_ride,
      ok: 'A note says: The long ride and the long run are on the same day. Save stays grey until you fix it.', robot: [['act', 'pmk.shaperow'], ['in', 'pmk_run', '5']] },
    { kind: 'try', head: 'Swap the long days and save', set: { screen: 'pmk.shape' }, text: 'Choose <b>Sunday</b> for the long ride, then <b>Saturday</b> for the long run. Press <b>Save</b>.',
      target: S => S.pmk_ride !== 6 ? 'pmk.menu.ride' : S.pmk_run !== 5 ? 'pmk.menu.run' : 'pmk.save', until: S => S.pmk_saved && S.pmk_ride === 6 && S.pmk_run === 5 && !dirty(S),
      ok: 'Saved. The page now offers “Lay out my coming weeks this way”; before saving it said “Save first”. Cancel has turned into Done.',
      robot: [['in', 'pmk_ride', '6'], ['in', 'pmk_run', '5'], ['act', 'pmk.save']] },
    { kind: 'try', head: 'Lay out your coming weeks', set: () => ({ screen: 'pmk.shape', ...swapped() }), text: 'Press <b>Lay out my coming weeks this way</b>. It shows what would move before anything does. Press <b>Change my plan</b>, then <b>Undo</b> and confirm with <b>Undo</b>.',
      target: S => S.screen === 'pmk.shape' ? 'pmk.layopen' : !S.pmk_lo_done ? 'pmk.take' : !S.pmk_lo_ask ? 'pmk.loundo' : 'pmk.loconfirm', until: S => S.pmk_lo_undone,
      ok: 'One Undo took every moved session back to its day. What you log in between stays. Tests, races, easy weeks and your away days are never moved.',
      robot: [['act', 'pmk.layopen'], ['act', 'pmk.take'], ['act', 'pmk.loundo'], ['act', 'pmk.loconfirm']], real: 'Settings › My week shape' },
    { kind: 'look', head: 'Lay out my weeks: the real page', shot: 'pmk-02-layout',
      text: 'The page <b>Lay out my weeks</b> opens with a slate card: <b>2 sessions move in 1 week</b>, then the week spelled out, here Fri rest day → Sat and Sat ride → Fri. A grey note lists what is never moved. The green button <b>Change my plan</b> sits above <b>Train as planned</b>.' },
    { kind: 'look', head: 'The Plan maker form, as it is', shot: 'pmk-03-form',
      text: 'The page <b>Plan maker</b> has <b>Cancel</b> and <b>Save</b>. <b>THE RACE</b> asks for a name and a date and has the chips Sprint, Olympic, Half (70.3) and Full. <b>THE WEEKS</b> gives the first day, always a Monday, and the count of weeks to the race. <b>HOURS A WEEK</b> has Lowest and Highest.' },
    { kind: 'look', head: 'Make a new plan: the form', set: { screen: 'pmk.form' }, target: 'pmk.makebtn',
      text: 'The row <b>Make a new plan</b> opens <b>Plan maker</b>: THE RACE (name, date, Sprint, Olympic, Half (70.3) or Full), THE WEEKS (first Monday), HOURS A WEEK (Lowest and Highest) and your week shape. Cancel and Save, or <b>Make the draft</b>.',
      real: 'Settings › Your plan › Make a new plan' },
    { kind: 'try', head: 'Make a draft', text: 'Press <b>Make a new plan</b>. Type <b>Spring half</b> as the race name and make sure <b>Half (70.3)</b> is chosen. Press <b>Make the draft</b>. If Highest sat below Lowest, the button would stay grey.',
      target: S => S.screen === 'pmk.settings' ? 'pmk.makerow' : !S.pmk_name ? 'pmk.name' : 'pmk.makebtn', until: S => S.pmk_made && S.screen === 'pmk.draft' && S.pmk_name === 'Spring half',
      ok: 'The draft is made beside your plan. Back in Settings the row now reads “Your new plan (draft)”, and your plan has not changed.', robot: [['act', 'pmk.makerow'], ['in', 'pmk_name', 'Spring half'], ['act', 'pmk.dist', 'half'], ['act', 'pmk.make']] },
    { kind: 'look', head: 'A draft, beside your plan', shot: 'pmk-04-draft',
      text: 'The Draft page has an amber head card, <b>Draft — your plan is not changed</b>, a season bar (Base, Build, Peak, Taper, Race week, Post-season), three tiles <b>WEEKS</b>, <b>SESSIONS</b> and <b>LONGEST WEEK</b>, then <b>CLAUDE’S LOOK</b> (here it says Claude is off) and the list <b>THE WEEKS</b>. Figures here are invented.' },
    { kind: 'look', head: 'The draft', set: { screen: 'pmk.draft', pmk_made: true, pmk_name: 'Spring half' }, target: 'pmk.head',
      text: 'An amber card says <b>Draft — your plan is not changed</b>. Under it: the season as one bar (Base, Build, Peak, Taper, Race week, Post-season), three tiles — Weeks, Sessions, Longest week — and THE WEEKS, a list you can open.',
      real: 'Settings › Your plan › Your new plan (draft)' },
    { kind: 'try', head: 'Open a week', set: { screen: 'pmk.draft', pmk_made: true, pmk_name: 'Spring half' }, text: 'Press <b>Week 1</b> in the list THE WEEKS. Each week opens to its days, with the sessions, their length and zone, and what each is for.',
      target: 'pmk.wk:1', until: S => S.screen === 'pmk.week', ok: 'Week 1 of the draft: nothing here is in your plan yet. The arrow at the top left leads back.', robot: [['act', 'pmk.weekrow', '1']] },
    { kind: 'try', head: 'Ask Claude to look it over', set: { screen: 'pmk.draft', pmk_made: true, pmk_name: 'Spring half' }, text: 'Press <b>Ask Claude to look it over</b> (it needs your Claude key). Claude writes three lines and may pick a change from the rules’ own menu. Press <b>Use these changes</b>, or <b>Keep the draft as it is</b>.',
      target: S => S.pmk_ask === 1 ? 'pmk.use' : 'pmk.askc', until: S => S.pmk_ask === 2, ok: 'The draft is made again with the change, and a line says Taken. Claude only picks from what the rules allow; keeping the draft would have changed nothing.',
      robot: [['act', 'pmk.askc'], ['act', 'pmk.use']], real: 'needs Settings › Connections › Claude' },
    { kind: 'try', head: 'Delete draft asks first', set: { screen: 'pmk.draft', pmk_made: true, pmk_name: 'Spring half' }, text: 'Press <b>Delete draft</b>. A question comes first: <b>Delete this draft?</b> Press <b>Keep it</b>.',
      target: S => S.sheet ? 'pmk.delkeep' : 'pmk.del', until: S => S.pmk_delasked && !S.sheet && S.pmk_made, ok: 'Kept. Deleting would take the draft from all your devices, and your plan would still not change.',
      robot: [['act', 'pmk.del'], ['act', 'pmk.delkeep']] },
    { kind: 'look', head: 'Switch to this plan: the real page', shot: 'pmk-07-switch',
      text: 'The Switch page asks <b>THE FIRST DAY</b>, a Monday, and <b>WHAT HAPPENS</b> says it in words: sessions added, and that nothing before that day changes. A safety copy is made first. The full-colour button names the day: <b>Switch from Mon 21 Sep 2026</b>.' },
    { kind: 'look', head: 'Switch to this plan', set: { screen: 'pmk.switch', pmk_made: true, pmk_name: 'Spring half' }, target: 'pmk.words',
      text: 'The Switch page says in words what will happen before anything does: sessions added, sessions of your current plan taken out, sessions of the draft left out. A safety copy of your plan is kept first.',
      real: 'Your new plan (draft) › Switch to this plan' },
    { kind: 'try', head: 'Switch, then undo the switch', set: { screen: 'pmk.switch', pmk_made: true, pmk_name: 'Spring half' }, text: 'Choose <b>Mon 12 Oct 2026</b> under <b>From</b>. Read what happens. Press <b>Switch from Mon 12 Oct 2026</b>, then <b>Undo the switch</b>, then <b>Undo</b>.',
      target: S => S.pmk_from !== '2026-10-12' ? 'pmk.from' : !S.pmk_switched ? 'pmk.swgo' : !S.pmk_sw_ask ? 'pmk.swundo' : 'pmk.swconfirm', until: S => S.pmk_sw_undone && S.pmk_from === '2026-10-12',
      ok: 'The new plan’s sessions went out again and the old ones came back. The switch also leaves one entry, “New plan: …”, with its own Undo, in Changes to the plan. Sessions you logged since stay.',
      robot: [['in', 'pmk_from', '2026-10-12'], ['act', 'pmk.swgo'], ['act', 'pmk.swundo'], ['act', 'pmk.swconfirm']] },
    { kind: 'check', head: 'Logged after the lay-out', text: 'You pressed Change my plan, then logged a done run on a moved day. Later you press Undo on the lay-out. What happens to that run?',
      answers: ['It is taken out with the moved sessions', 'It stays; the other sessions go back to their days', 'Undo is no longer allowed'], right: 1, ok: 'It stays. The note says it: the moved sessions go back to their days, and what you have logged since stays.' },
    { kind: 'check', head: 'Before the first Monday you pick', text: 'You switch to the draft from Mon 12 Oct 2026. What happens to your plan before that day?',
      answers: ['It is replaced by the first weeks of the draft', 'It does not change at all', 'It is deleted, with a safety copy kept'], right: 1, ok: 'Nothing before that day changes. The draft’s earlier sessions are left out, and a safety copy is kept before the switch.' },
  ],
});
})();
