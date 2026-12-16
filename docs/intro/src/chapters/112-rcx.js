/* Chapter 11b — More on the race page (2.18). What 11-rac.js does not teach: the race-day forecast, where you would gain most with the
   age group, the button Course pacing, tune-up races with "Make room for the tune-up", the Race week page and the Race report.
   Words from RaceplanViews, RaceWeekViews, RaceWeek, RaceForecast, RaceAgeGroup, RaceSections, RaceCourses (spec G to L).
   State keys rcx_, screens rcx., actions rcx. An invented race, "Jönköping half", Saturday 10 July 2027: a race whose name says Jönköping
   gets the built-in course (so the sections and "Sections are approximate" show); any other race gets a plain flat course. */
(() => {
const KINDS = { flat: ['Flat', '--rcx-flat'], rolling: ['Rolling', '--rcx-rolling'], climb: ['Climb', '--rcx-climb'], descent: ['Downhill', '--rcx-descent'], turns: ['Turns', '--rcx-turns'] };
const BIKE = [[0, 21, 'climb', 'Starts with the first climb, about 2 km', 'Easier on the climb', '136–146', '180–195'], [21, 39, 'rolling', 'Rolling', 'Steady, even on the rises', '141–150', '185–200'],
  [39, 58, 'rolling', 'Rolling', 'Steady, even on the rises', '141–150', '185–200'], [58, 79, 'turns', 'Technical descents', 'Smooth through the turns', '139–148', '175–195'], [79, 90, 'rolling', 'Rolling back towards the city', 'Steady, even on the rises', '141–150', '185–200']];
const RUN = [[0, 10.6, 'flat', 'Loop 1: city centre and the beaches', 'Settle in after the bike', '138–148', '226–238'], [10.6, 21.1, 'flat', 'Loop 2: finish in the city centre', 'Open up if it feels good', '146–156', '238–252']];
const LEGS = [['Swim', '38m – 44m'], ['T1', '6m – 9m'], ['Bike', '2h 50m – 3h 10m'], ['T2', '4m – 6m'], ['Run', '1h 45m – 2h 05m']];
const TREND = [['5h 58m', 100], ['5h 55m', 78], ['5h 53m', 64], ['5h 50m', 46], ['5h 48m', 34]];
const GAIN = {
  '45–49': [['Swim: level with the middle of your age group', 0, '4 min from the fastest quarter'], ['Bike: 10 min behind the middle of your age group — the biggest gain', 100, '21 min from the fastest quarter'],
    ['Run: 6 min ahead of the middle of your age group', 0, '8 min from the fastest quarter'], ['Changeovers: level with the middle of your age group', 0, '2 min from the fastest quarter']],
  '50–54': [['Swim: level with the middle of your age group', 0, '4 min from the fastest quarter'], ['Bike: 7 min behind the middle of your age group — the biggest gain', 70, '20 min from the fastest quarter'],
    ['Run: 8 min ahead of the middle of your age group', 0, '5 min from the fastest quarter'], ['Changeovers: level with the middle of your age group', 0, '2 min from the fastest quarter']] };
const DAYS7 = [[7, 'SAT 3 JUL', [['d7-bike-check', 'Bike check: tyres, brakes, gears and chain'], ['d7-guide', 'Read the race guide again: start, route and cut-off times']]], [6, 'SUN 4 JUL', [['d6-key-session', 'The last hard session, then keep the rest easy']]],
  [5, 'MON 5 JUL', [['d5-travel-plan', 'Check where you sleep and how you get there']]], [4, 'TUE 6 JUL', [['d4-easy', 'Easy day, short and loose'], ['d4-kit', 'Lay out your kit and check it against the kit list']]],
  [3, 'WED 7 JUL', [['d3-carbs', 'Carbs up: a little more at each meal'], ['d3-spares', 'Spare tubes, CO2 or pump, and your nutrition bought']]],
  [2, 'THU 8 JUL', [['d2-pack', 'Pack with your kit list'], ['d2-carbs', 'Carbs up again; drink well through the day'], ['d2-travel', 'Travel to the race']]],
  [1, 'FRI 9 JUL', [['d1-check-in', 'Check in and collect your number'], ['d1-rack', 'Rack the bike and walk through transition'], ['d1-briefing', 'Go to the briefing'], ['d1-early-night', 'Early night']]]];
const clock = (start, before) => { const [h, m] = start.split(':').map(Number), t = h * 60 + m - before; return String(Math.floor(t / 60)).padStart(2, '0') + ':' + String(t % 60).padStart(2, '0'); };
const MORNING = [[180, 'Wake up'], [165, 'Breakfast'], [120, 'Leave for the race'], [105, 'Transition opens: set up the bike and your kit'], [25, 'Wetsuit on, warm up'], [0, 'Start']];
const validTime = t => !t.trim() || /^([01]?\d|2[0-3]):[0-5]\d$/.test(t.trim());
const rbtn = (label, a, o = {}) => `<button class="rcx-btn${o.main ? ' rcx-main' : ''}${o.pill ? ' rcx-pill' : ''}${o.danger ? ' rcx-danger' : ''}" data-act="${a}"${o.arg !== undefined ? ` data-arg="${esc(o.arg)}"` : ''}${o.t ? ` data-t="${o.t}"` : ''}${o.off ? ' disabled' : ''}>${esc(label)}</button>`;
const head = (days) => `<div class="rcx-head" data-t="rcx.head"><span class="rcx-cap">RACE</span><b class="rcx-title">Jönköping half</b><span>Sat 10 Jul 2027</span><span class="rcx-days">${days}</span></div>`;
const tick = (on, text, id) => `<button class="rcx-tick" data-act="rcx.tick" data-arg="${id}" data-t="rcx.tick:${id}" aria-pressed="${on}"><span class="${on ? 'rcx-on' : 'rcx-ring'}">${on ? icon('check') : ''}</span><span>${esc(text)}</span></button>`;
const roomLines = ['Thu · Run 50 min → 30 min, easy', 'Fri · Bike 60 min → 35 min, easy', 'Sat · Swim taken out', 'Mon · Run 60 min, easy', 'Tue · Bike 75 min → 60 min, easy'];
const section = (s, power) => `<div class="rcx-sec" style="--rk: var(${KINDS[s[2]][1]})" data-t="rcx.sec:${s[0]}"><span class="k-line"><b>${s[0]}–${s[1]} km</b><b class="rcx-kind">${KINDS[s[2]][0].toUpperCase()}</b></span>
  <span class="k-muted k-small">${s[3]}</span><span class="k-small">${s[4]}</span><span class="k-line"><span><b>${s[5]}</b> <span class="k-muted k-small">bpm</span></span><span><b>${s[6]}</b> <span class="k-muted k-small">W</span></span></span>
  <span class="rcx-sbar"><i style="width:${Math.max(6, (s[1] - s[0]) / (power === 'bike' ? 90 : 21.1) * 100)}%"></i></span></div>`;

CHAPTER({
  id: 'rcx',
  title: 'More on the race page',
  icon: 'race',
  needs: 'Your Garmin key, for steady rides and runs, your age and the race report. A test, for your threshold pulse. Nothing else: the forecast, the pacing and the lists are worked out for you.',
  gives: 'A likely finish time that narrows as the day comes, pulse and power for each stretch of the course, a tune-up race with room made around it, a race week list with the race morning, and a report on the day.',
  start: () => ({ device: 'phone', part: 'progress', screen: 'rcx.page', sheet: null, rcx_age: 'From Garmin', rcx_pick: 'From Garmin', rcx_pace_open: false,
    rcx_tn: '', rcx_tp: '', rcx_ts: '', rcx_tsize: 'sprint', rcx_tune: false, rcx_room: 0, rcx_ticks: [], rcx_start: '', rcx_startdraft: '', rcx_started: false, rcx_opened: false }),
  screens: {
    'rcx.page': S => `<div class="k-top"><span class="k-sp"></span>${rbtn('Done', 'rcx.note', { pill: true })}</div>${head('297 days to go')}
      <div class="rcx-forecast" data-t="rcx.forecast"><div class="rcx-fhead"><span class="rcx-cap">RACE-DAY FORECAST</span><b class="rcx-total" data-t="rcx.total">5h 20m – 6h 15m</b><span class="k-small">Your likely finish time, from your fitness, the course and July weather.</span></div>
        <div class="k-stats">${LEGS.map(l => `<div class="rcx-ltile" data-t="rcx.leg:${l[0]}"><span class="rcx-tn rcx-ind">${l[0].toUpperCase()}</span><b>${l[1]}</b><span class="k-muted k-small">likely</span></div>`).join('')}</div>
        <div class="rcx-trend"><span class="rcx-tn rcx-ind">THE MIDDLE, WEEK BY WEEK</span><span class="rcx-bars">${TREND.map(t => `<span><i style="height:${t[1] * .36}px"></i><span class="k-small k-muted">${t[0]}</span></span>`).join('')}</span><span class="k-muted k-small">Oldest on the left. A taller bar is a longer likely time.</span></div>
        <span class="k-muted k-small" data-t="rcx.note">Narrows as the race gets closer · worked out Mon 14 Sep</span></div>
      <div class="rcx-gain" data-t="rcx.gain"><span class="rcx-tn rcx-orange">WHERE YOU WOULD GAIN MOST</span>
        ${GAIN[S.rcx_age === 'From Garmin' ? '45–49' : S.rcx_age] ? GAIN[S.rcx_age === 'From Garmin' ? '45–49' : S.rcx_age].map(g => `<span class="rcx-grow"><span class="k-small${g[0].includes('biggest') ? ' rcx-bold' : ''}">${g[0]}</span><span class="rcx-gbar"><i style="width:${g[1]}%"></i></span><span class="k-muted k-small">${g[2]}</span></span>`).join('')
          + '<span class="k-muted k-small">Your likely time for each part against past finishers of this course in your age group.</span>' : '<span class="k-small" data-t="rcx.gainnone">No past results for this course and age group yet.</span>'}
        <span class="k-line"><b class="k-small">Age group ${S.rcx_age === 'From Garmin' ? '45–49' : S.rcx_age}</b><span class="k-muted k-small">${S.rcx_age === 'From Garmin' ? 'from Garmin' : 'chosen by you'}</span>${rbtn('Change', 'rcx.agechange', { pill: true, t: 'rcx.agechange' })}</span></div>
      ${rbtn('Course pacing', 'rcx.pacing', { main: true, t: 'rcx.pacebtn' })}<span class="k-muted k-small">Your bike and run, section by section, with a pulse and power for each.</span>`,
    'rcx.pacing': S => `${K.back('Race', 'rcx.pacingback', { t: 'rcx.pacingback' })}<h1 class="k-h1 rcx-h1">Course pacing</h1><span class="k-muted k-small">IRONMAN 70.3 Jönköping</span>
      <div class="rcx-pacehead"><span class="k-line"><span class="rcx-cap">BIKE</span><b>90 km</b></span><span class="rcx-pbar">${BIKE.map(s => `<i style="flex:${s[1] - s[0]};background:var(${KINDS[s[2]][1]})"></i>`).join('')}</span></div>${BIKE.map(s => section(s, 'bike')).join('')}
      <div class="rcx-pacehead"><span class="k-line"><span class="rcx-cap">RUN</span><b>21.1 km</b></span><span class="rcx-pbar">${RUN.map(s => `<i style="flex:${s[1] - s[0]};background:var(${KINDS[s[2]][1]})"></i>`).join('')}</span></div>${RUN.map(s => section(s, 'run')).join('')}
      <span class="rcx-legend">${['flat', 'rolling', 'climb', 'descent', 'turns'].map(k => `<span><i style="background:var(${KINDS[k][1]})"></i>${KINDS[k][0]}</span>`).join('')}</span>
      <span class="k-muted k-small" data-t="rcx.approx">Sections are approximate.</span>
      <span class="k-muted k-small">Targets come from your latest test and your steady sessions, so they move when those do. Easier on climbs, steady on the flat.</span>`,
    'rcx.tunes': S => `<div class="k-top"><span class="k-sp"></span>${rbtn('Done', 'rcx.note', { pill: true })}</div>${head('297 days to go')}
      <b class="rcx-h2">Tune-up races</b>
      ${S.rcx_tune ? `<div class="rcx-tile" data-t="rcx.tile"><span class="rcx-tn rcx-red">TUNE-UP RACE</span><b>${esc(S.rcx_tn.trim() || 'Tune-up race')}</b><span>Sun 6 Jun 2027${S.rcx_ts ? ' · start ' + esc(S.rcx_ts) : ''}</span>
          <span class="k-muted k-small">${{ sprint: 'Sprint', olympic: 'Olympic', other: 'Other' }[S.rcx_tsize]}${S.rcx_tp ? ' · ' + esc(S.rcx_tp) : ''}</span></div>
        ${S.rcx_room === 1 ? `<span class="k-line"><b class="k-small" data-t="rcx.changed">Changed for the tune-up</b>${rbtn('Undo', 'rcx.roomundo', { danger: true, t: 'rcx.roomundo' })}</span>`
          : S.rcx_room === 2 ? '<span class="k-muted k-small">You trained as planned.</span>'
          : S.rcx_room === 3 ? '<span class="k-muted k-small" data-t="rcx.undone">Undone: the sessions are back as they were.</span>' : `<div class="rcx-room" data-t="rcx.room"><b>Make room for the tune-up: Thu and Fri shorter and easy, Sat rest, Mon and Tue easy</b>
            ${roomLines.map(l => `<span class="k-muted k-small">${l}</span>`).join('')}<span class="k-muted k-small">A session you have done, a test or a race is never changed.</span>
            <span class="k-line">${rbtn('Change my plan', 'rcx.roomtake', { t: 'rcx.roomtake' })}${rbtn('Train as planned', 'rcx.roomkeep', { t: 'rcx.roomkeep' })}</span></div>`}`
        : '<span class="k-muted k-small">A short rehearsal race in May or June. The plan can make room around it.</span>'}
      ${rbtn('Add a tune-up race', 'rcx.tadd', { main: true, t: 'rcx.tadd' })}`,
    'rcx.today': S => `<h1 class="k-h1">Today</h1><span class="k-muted k-small">Monday 5 July 2027</span>
      <button class="rcx-wcard" data-act="rcx.rwopen" data-t="rcx.wcard"><b>Race week · 5 days to go</b><span>Jönköping half · Sat 10 Jul</span><span class="k-small">${S.rcx_ticks.length} of 15 things done · open the list ›</span></button>`,
    'rcx.week': S => { const st = S.rcx_start || '08:00';
      return `<div class="k-top"><span class="k-sp"></span>${rbtn('Done', 'rcx.weekdone', { pill: true, t: 'rcx.weekdone' })}</div>
      <div class="rcx-wcard rcx-whead" data-t="rcx.whead"><span class="rcx-cap">RACE</span><b>Jönköping half</b><span class="k-small">Sat 10 Jul 2027 · 5 days to go</span></div>
      <span class="k-muted k-small">A tick means done.</span>
      ${DAYS7.map((d, i) => `<div class="rcx-day rcx-d${i}" data-t="rcx.day:${d[0]}"><span class="k-line"><b class="rcx-dn">${d[1]}</b><span class="k-muted k-small">${d[0] === 1 ? 'the day before' : d[0] + ' days before'}</span>${d[0] === 5 ? '<b class="rcx-today">Today</b>' : ''}</span>${d[2].map(it => tick(S.rcx_ticks.includes(it[0]), it[1], it[0])).join('')}</div>`).join('')}
      <div class="rcx-morning" data-t="rcx.morning"><span class="k-line"><b class="rcx-mn">RACE MORNING</b><span class="k-muted k-small">Sat 10 Jul</span></span>
        ${MORNING.map(m => `<span class="rcx-mrow" data-t="rcx.m:${clock(st, m[0])}"><b>${clock(st, m[0])}</b><span>${m[1]}</span></span>`).join('')}
        <span class="k-muted k-small">${S.rcx_start ? `Worked back from your start at ${S.rcx_start}. Check the race guide for when transition opens and closes.` : 'Worked back from an assumed start at 08:00. Type your own start time.'}</span>
        ${rbtn('Change the start time', 'rcx.startedit', { pill: true, t: 'rcx.startedit' })}</div>
      ${rbtn('Open your kit list', 'rcx.note', { main: true, t: 'rcx.kit' })}`; },
    'rcx.report': S => `<div class="k-top"><span class="k-sp"></span>${rbtn('Done', 'rcx.note', { pill: true })}</div>
      <div class="rcx-rhead" data-t="rcx.rhead"><span class="rcx-cap">RACE REPORT</span><b class="rcx-title">Spring half</b><span class="k-small">Sat 10 Jul 2027</span><span class="k-line"><b class="rcx-rtotal">6h 00m</b><span>all five parts</span></span></div>
      ${[['SWIM', 'Swim 40m · planned 40m', 100, 98, '1.9 km · 2:10 /100 m · pulse 131', '--sp-swim'], ['T1', 'T1 4m 22s · planned 4m 30s', 100, 100, '', '--i-settings'], ['BIKE', 'Bike 3h 02m · planned 3h 00m', 100, 99, '90.0 km · 29.5 km/h · pulse 139', '--sp-bike'],
        ['T2', 'T2 2m 21s · planned 2m 30s', 100, 100, '', '--i-settings'], ['RUN', 'Run 2h 10m · planned 2h 05m', 100, 96, '21.1 km · 6:10 /km · pulse 152', '--sp-run']].map(r => `<div class="rcx-leg" style="--rk: var(${r[5]})" data-t="rcx.rleg:${r[0]}"><span class="rcx-tn rcx-rk">${r[0]}</span><b>${r[1]}</b>
          <span class="rcx-sbar"><i style="width:${r[2]}%"></i><u style="left:${r[3]}%"></u></span>${r[4] ? `<span class="k-muted k-small">${r[4]}</span>` : ''}</div>`).join('')}
      <span class="k-muted k-small">The dark mark on the bar is your plan.</span>
      <div class="rcx-keep" data-t="rcx.keep"><span class="rcx-tn rcx-keepink">WHAT TO KEEP</span><span>The steadiest leg was the bike: 1 % over its plan.</span><span>The leg that drifted most was the run: 4 % over its plan.</span><span>The changeovers: T1 4m 22s, T2 2m 21s.</span></div>
      ${rbtn('Share as PDF', 'rcx.share', { main: true, t: 'rcx.share' })}<span class="k-muted k-small">Speeds are Garmin’s own averages, written per 100 m, km/h and per km.</span>`,
  },
  sheets: {
    'rcx.age': S => `<div class="k-top">${K.btn('Cancel', 'sheet.close', { t: 'rcx.agecancel' })}<h3>Age group</h3><span class="k-sp"></span>${K.btn('Save', 'rcx.agesave', { main: true, t: 'rcx.agesave' })}</div>
      <span class="k-line"><b>Age group</b>${K.select('rcx_pick', S, ['From Garmin', '40–44', '45–49', '50–54', '55–59'], { t: 'rcx.agepick' })}</span>
      <span class="k-muted k-small">Past results are cut into five-year age groups. Garmin gives your age; pick one here if it does not fit.</span>`,
    'rcx.tune': S => { const ok = validTime(S.rcx_ts);
      return `<div class="k-top">${K.btn('Cancel', 'sheet.close', { t: 'rcx.tcancel' })}<h3>Add a tune-up race</h3><span class="k-sp"></span>${K.btn('Save', 'rcx.tsave', { main: true, t: 'rcx.tsave', off: !ok })}</div>
      <span class="k-muted k-small">A short rehearsal race. Once it is saved, the plan offers to make room around it. Nothing changes until you tap Change my plan.</span>
      <div class="k-field"><span>Name</span>${K.input('rcx_tn', S, { ph: 'Tune-up race', t: 'rcx.tn' })}</div>
      <div class="k-field"><span>Date</span><span>Sun 6 Jun 2027</span></div>
      <div class="k-field"><span>Distance</span>${K.seg([['sprint', 'Sprint'], ['olympic', 'Olympic'], ['other', 'Other']], S.rcx_tsize, 'rcx.tsize', 'rcx.tsizes')}</div>
      <div class="k-field"><span>Place</span>${K.input('rcx_tp', S, { ph: 'Where it is', t: 'rcx.tp' })}</div>
      <div class="k-field"><span>Start time</span>${K.input('rcx_ts', S, { ph: '07:30', t: 'rcx.ts' })}</div>${ok ? '' : '<span class="k-muted k-small">Type the time as 07:30.</span>'}`; },
    'rcx.start': S => { const ok = validTime(S.rcx_startdraft) && S.rcx_startdraft.trim() !== '';
      return `<div class="k-top">${K.btn('Cancel', 'sheet.close', { t: 'rcx.scancel' })}<h3>Start time</h3><span class="k-sp"></span>${K.btn('Save', 'rcx.ssave', { main: true, t: 'rcx.ssave', off: !ok })}</div>
      <span class="k-muted k-small">The time your race starts. The race morning is worked back from it.</span>
      <div class="k-field"><span>Start time</span>${K.input('rcx_startdraft', S, { ph: '07:30', t: 'rcx.sfield' })}</div>${validTime(S.rcx_startdraft) ? '' : '<span class="k-muted k-small">Type the time as 07:30.</span>'}`; },
  },
  actions: {
    'rcx.note'() { toast('The rest of the race page has its own chapters.'); },
    'rcx.agechange'(a, S) { S.rcx_pick = S.rcx_age; S.sheet = 'rcx.age'; },
    in(k, S) { if (k === 'rcx_ts') S.rcx_ts = String(S.rcx_ts); },
    'rcx.agesave'(a, S) { S.rcx_age = S.rcx_pick; S.sheet = null; },
    'rcx.pacing'(a, S) { S.screen = 'rcx.pacing'; S.rcx_pace_open = true; },
    'rcx.pacingback'(a, S) { S.screen = 'rcx.page'; },
    'rcx.tadd'(a, S) { S.sheet = 'rcx.tune'; },
    'rcx.tsize'(a, S) { S.rcx_tsize = a; },
    'rcx.tsave'(a, S) { if (validTime(S.rcx_ts)) { S.rcx_tune = true; S.rcx_room = 0; S.sheet = null; } },
    'rcx.roomtake'(a, S) { S.rcx_room = 1; },
    'rcx.roomkeep'(a, S) { S.rcx_room = 2; },
    'rcx.roomundo'(a, S) { S.rcx_room = 3; },
    'rcx.rwopen'(a, S) { S.screen = 'rcx.week'; S.rcx_opened = true; },
    'rcx.weekdone'(a, S) { S.screen = 'rcx.today'; },
    'rcx.tick'(a, S) { const i = S.rcx_ticks.indexOf(a); if (i >= 0) S.rcx_ticks.splice(i, 1); else S.rcx_ticks.push(a); },
    'rcx.startedit'(a, S) { S.rcx_startdraft = S.rcx_start; S.sheet = 'rcx.start'; },
    'rcx.ssave'(a, S) { if (validTime(S.rcx_startdraft) && S.rcx_startdraft.trim()) { S.rcx_start = S.rcx_startdraft.trim(); S.sheet = null; S.rcx_started = true; } },
    'rcx.share'() { toast('The real app opens the share sheet with an A4 page.'); },
    key(k, S) { if (k === 'Escape' && S.sheet) S.sheet = null; },
  },
  steps: [
    { kind: 'look', head: 'The race-day forecast', shot: 'rcx-01-forecast',
      text: 'Under the red race card stands a card, <b>RACE-DAY FORECAST</b>: a range for your finish, and a tile each for Swim, T1, Bike, T2 and Run. A part it cannot work out yet says <b>Not yet</b>; with too little to go on, the whole card says <b>Not enough yet</b> and what it needs. It narrows as the race gets closer.',
      real: 'Progress › The race › Open your race page' },
    { kind: 'look', head: 'The middle, week by week', shot: 'rcx-02-gain',
      text: 'In the forecast card a row of small bars shows <b>THE MIDDLE, WEEK BY WEEK</b>. Below it comes the orange card <b>WHERE YOU WOULD GAIN MOST</b> with one line for each part and a row <b>Age group 45–49</b> with <b>Change</b>. A blue button <b>Course pacing</b> follows.' },
    { kind: 'look', head: 'Where you would gain most', set: { screen: 'rcx.page' }, target: 'rcx.gain',
      text: 'An orange card sets your likely time for each part against past finishers of this course in your age group. A line names the part furthest behind the middle of the group, the biggest gain. It says what is, and never judges.',
      real: 'the race page' },
    { kind: 'try', head: 'Change your age group', text: 'The row <b>Age group</b> says where your group came from. Press <b>Change</b>, choose <b>50–54</b> and press <b>Save</b>.',
      target: S => S.sheet ? (S.rcx_pick !== '50–54' ? 'rcx.agepick' : 'rcx.agesave') : 'rcx.agechange', until: S => S.rcx_age === '50–54' && !S.sheet,
      ok: 'The row now says chosen by you, and the lines under Where you would gain most follow the new group. A group with no past results for this course says so in one line. From Garmin goes back to the age Garmin holds.',
      robot: [['act', 'rcx.agechange'], ['in', 'rcx_pick', '50–54'], ['act', 'rcx.agesave']] },
    { kind: 'try', head: 'Open Course pacing', text: 'Press the blue button <b>Course pacing</b>. It opens the bike and the run section by section.',
      target: 'rcx.pacebtn', until: S => S.screen === 'rcx.pacing', ok: 'Each section has its kilometres, its kind written in capitals beside its colour, a note, a pulse range and a power range.', robot: [['act', 'rcx.pacing']] },
    { kind: 'look', head: 'Course pacing, as the page shows it', shot: 'rcx-03-pacing',
      text: 'The page starts with the bike as one bar in sections. Each section row gives from–to kilometre, its kind in its own colour (Flat, Climb, Rolling, Downhill, Turns), a short note, a pulse range and a power range.' },
    { kind: 'look', head: 'Sections, colours, ranges', set: { screen: 'rcx.pacing' }, target: 'rcx.sec:0',
      text: 'Flat is blue, Rolling indigo, Climb orange, Downhill purple and Turns amber, always beside their word. Pulse comes from your threshold pulse, power from your bike test. On a climb the target is lower. <b>Sections are approximate.</b>',
      hint: 'Only a race whose name says Jönköping gets this built-in course; any other race gets a plain flat one.' },
    { kind: 'look', head: 'The Add a tune-up race page', shot: 'rcx-04-tuneup-add',
      text: 'The page has <b>Cancel</b> and <b>Save</b>, and asks for <b>NAME</b>, <b>DATE</b>, <b>DISTANCE</b> (Sprint, Olympic or Other), <b>PLACE</b> and <b>START TIME</b>. Above them it says nothing changes until you tap <b>Change my plan</b>.' },
    { kind: 'try', head: 'Add a tune-up race', set: { screen: 'rcx.tunes' }, text: 'Press <b>Add a tune-up race</b>. Type the name <b>Spring tune-up</b>, choose <b>Olympic</b>, type the place <b>The lake</b> and the start time <b>09:00</b>. Press <b>Save</b>.',
      target: S => !S.sheet ? 'rcx.tadd' : !S.rcx_tn ? 'rcx.tn' : S.rcx_tsize !== 'olympic' ? 'rcx.tsize:olympic' : !S.rcx_tp ? 'rcx.tp' : !S.rcx_ts ? 'rcx.ts' : 'rcx.tsave', until: S => S.rcx_tune && S.rcx_tn === 'Spring tune-up' && S.rcx_tsize === 'olympic',
      ok: 'A red tile shows the tune-up. Directly under it the plan offers to make room. A start time that is not written like 07:30 is refused, and the box says so.',
      robot: [['act', 'rcx.tadd'], ['in', 'rcx_tn', 'Spring tune-up'], ['act', 'rcx.tsize', 'olympic'], ['in', 'rcx_tp', 'The lake'], ['in', 'rcx_ts', '09:00'], ['act', 'rcx.tsave']] },
    { kind: 'look', head: 'The offer after Save', shot: 'rcx-05-tuneup-card',
      text: 'After <b>Save</b> a card says <b>Make room for the tune-up</b>, lists each change (Thu and Fri shorter and easy, Sat swim taken out, Mon and Tue easy) and offers <b>Change my plan</b> and <b>Train as planned</b>. The lines here are a sample.' },
    { kind: 'look', head: 'Make room for the tune-up', set: { screen: 'rcx.tunes', rcx_tune: true, rcx_tn: 'Spring tune-up', rcx_tsize: 'olympic', rcx_tp: 'The lake', rcx_ts: '09:00' }, target: 'rcx.room',
      text: 'The card lists every change, day by day: the days before shorter and easy, the day before taken out, the days after easy. Nothing is touched until you press <b>Change my plan</b>. A done session, a test or a race is never changed.' },
    { kind: 'try', head: 'Take the room, then undo it', set: { screen: 'rcx.tunes', rcx_tune: true, rcx_tn: 'Spring tune-up', rcx_tsize: 'olympic', rcx_tp: 'The lake', rcx_ts: '09:00' }, text: 'Press <b>Change my plan</b>. A line says <b>Changed for the tune-up</b>. Press <b>Undo</b>: one Undo takes all the changes back. <b>Train as planned</b> would have put the card away.',
      target: S => S.rcx_room === 0 ? 'rcx.roomtake' : 'rcx.roomundo', until: S => S.rcx_room === 3, ok: 'All the changes are back as they were. The same offer and Undo are in Changes to the plan.',
      robot: [['act', 'rcx.roomtake'], ['act', 'rcx.roomundo']] },
    { kind: 'look', head: 'The Race week page', shot: 'rcx-07-raceweek',
      text: 'A card for each day, in its own colour, starts seven days before. Each has things to tick; a tick means done. Today is marked <b>Today</b>. <b>Done</b> at the top closes the page.' },
    { kind: 'look', head: 'Race week', set: { screen: 'rcx.week' }, target: 'rcx.day:7',
      text: 'In the last 7 days before a race, a card says <b>Race week · 5 days to go</b>. It opens a page with a card for each day, each its own colour, with things to tick, then <b>RACE MORNING</b> worked back from the start, and <b>Open your kit list</b>.',
      hint: 'Not well, or on your way back, within 10 days of the race? Today then shows a card such as Race day is in 8 days, with when your way back ends. Whether you start is a decision for a doctor, never for this app. On Today the race cards are notes: one at a time, the rest behind <b>more notes</b>.',
      real: 'Today and the race page' },
    { kind: 'try', head: 'Tick a thing, set your start', set: { screen: 'rcx.today' }, text: 'Press the card <b>Race week · 5 days to go</b>. Tick <b>Bike check</b>. Press <b>Change the start time</b>, type <b>07:30</b> and press <b>Save</b>.',
      target: S => S.screen === 'rcx.today' ? 'rcx.wcard' : !S.rcx_ticks.length ? 'rcx.tick:d7-bike-check' : !S.sheet ? 'rcx.startedit' : !S.rcx_startdraft ? 'rcx.sfield' : 'rcx.ssave',
      until: S => S.rcx_ticks.includes('d7-bike-check') && S.rcx_start === '07:30', ok: 'The tick means done, and follows you between devices. The morning is now worked back from 07:30: wake up 04:30, start 07:30. Until you type a start, 08:00 is assumed.',
      robot: [['act', 'rcx.rwopen'], ['act', 'rcx.tick', 'd7-bike-check'], ['act', 'rcx.startedit'], ['in', 'rcx_startdraft', '07:30'], ['act', 'rcx.ssave']] },
    { kind: 'look', head: 'The Race report page', shot: 'rcx-08-report',
      text: 'The page shows your total, then a tile for each part with a slim bar and a dark mark for your plan, the distance, the speed and the pulse. Below come <b>WHAT TO KEEP</b> and the button <b>Share as PDF</b>.' },
    { kind: 'look', head: 'The race report', set: { screen: 'rcx.report' }, target: 'rcx.keep',
      text: 'After a race, a violet card <b>Race report</b> opens a page: your total, a tile for each leg against your plan, and <b>What to keep</b>. <b>Share as PDF</b> makes an A4 page. It needs your Garmin key and a triathlon recorded as one multisport activity.',
      real: 'Today and the race page, for 7 days after a race' },
    { kind: 'check', head: 'The forecast and your times', text: 'You typed your own five times under Your plan for the day. The forecast says 5h 20m – 6h 15m. What does the forecast do to your times?',
      answers: ['It replaces them', 'Nothing: they stay yours', 'It averages the two'], right: 1, ok: 'Nothing. The forecast is never a target or a promise, and the times you typed stay yours.' },
    { kind: 'check', head: 'A tune-up too near the race', text: 'You save a tune-up race 14 days before your main race. What does the plan do?',
      answers: ['Makes room anyway', 'Offers nothing, and one grey line says so', 'Moves the main race'], right: 1, ok: 'Offers nothing. A tune-up less than 21 days from the main race, a test in its days or a day already past changes nothing.' },
  ],
});
})();
