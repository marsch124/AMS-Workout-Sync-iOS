/* Chapter 8 — Progress, first half (2.50.1): the hours chart, the head card, Load, the season letters, Month in review, Your bests, the parts that wait.
   All figures are invented. The words are the app's own (ProgressView, GlancePage, LoadViews, MonthReview, PersonalBests, ProgressHidden). */
const PRO_WEEKS = [['27 Jul', 1500, 0], ['3 Aug', 1800, 0], ['10', 1200, 400], ['17', 2100, 0], ['24', 1600, 0], ['31', 1900, 500], ['7 Sep', 2000, 0], ['now', 600, 0]];
const PRO_MONTHS = ['August 2026', 'July 2026', 'June 2026'];
const proFig = n => n == null ? '—' : String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
/* The weeks as the Load card draws them: the Health workout, once he gave it a number, adds to this week outside the plan. */
function proWeeks(S) { return PRO_WEEKS.map((w, i) => ({ l: w[0], a: w[1], o: w[2] + (i === 7 && S.pro_hard ? 90 * S.pro_hard : 0) })); }
CHAPTER({
  id: 'pro',
  title: 'Progress',
  icon: 'progress',
  needs: 'Nothing: Progress only shows. It is worked out from your sessions each time you open it. The Health workout questions are the one thing you can answer.',
  gives: 'You can read every figure on the top half of Progress: what it counts and what it does not.',
  start: () => ({ part: 'progress', screen: 'pro.top', pro_race: false, pro_hw: true, pro_ask: false, pro_hard: 0,
    pro_month: 0, pro_list: false, pro_tab: 'month' }),
  screens: {
    /* The head card: the road to the race. */
    'pro.top': S => `
      <h1 class="k-h1">Progress</h1>
      <div class="k-card pro-road" data-t="pro.head">
        <div class="k-top"><span class="pro-clock"><b>4</b><span class="k-muted">days to go</span></span><span class="k-sp"></span>
          <button class="pro-racebtn" data-act="pro.race" data-t="pro.race">${icon('race')}<span>The race</span></button></div>
        ${S.pro_race ? `<span>Sprint triathlon (invented)</span><span class="pro-link">Open your race page ›</span>` : ''}
        <span class="k-muted">Sunday 20 September 2026</span>
        <div class="pro-phases"><i class="pro-p1" style="flex:5"></i><i class="pro-p2" style="flex:5"></i><i class="pro-p3" style="flex:3"></i><i class="pro-p4" style="flex:2"><u></u></i></div>
        <span class="k-muted k-small">You are in <b>Taper</b></span>
        <div class="k-grid3" data-t="pro.figs">
          <div class="k-col"><b class="pro-n">9</b><span class="k-muted k-small">done so far, of 11 in the plan</span></div>
          <div class="k-col"><b class="pro-n">5h 47m</b><span class="k-muted k-small">done of 7h 00m planned so far</span></div>
          <div class="k-col"><b class="pro-n">7h 00m</b><span class="k-muted k-small">the whole build</span></div></div>
        <span class="k-small k-failtext" data-t="pro.nomark">1 earlier session has no mark, and counts as missed.</span>
      </div>
      <div class="k-card" data-t="pro.sofar"><b class="k-h2">So far</b><span class="k-small">Of the 11 sessions planned up to yesterday, 9 were done, and 1 has no mark.</span>
        <div class="k-grid3"><div class="k-col"><b class="pro-n">9</b><span class="k-muted k-small">done</span></div>
          <div class="k-col"><b class="pro-n">1</b><span class="k-muted k-small">missed</span></div>
          <div class="k-col"><b class="pro-n">1</b><span class="k-muted k-small">not marked</span></div></div>
        <span class="k-muted k-small">A past session with no mark counts as missed here. If you did it, open it and tap Done. If you did not, there is nothing to do: it is gone.</span></div>`,
    /* The Load card. */
    'pro.load': S => {
      const w = proWeeks(S), tot = x => x.a + x.o, tallest = Math.max(...w.map(tot));
      const usual = w.slice(3, 7).reduce((s, x) => s + tot(x), 0) / 4;
      const unanswered = S.pro_hard ? 8 : 9;
      return `
      <h1 class="k-h1">Progress</h1>
      <div class="k-card"><b class="k-h2">Load</b>
        <div class="k-grid3" data-t="pro.loadfigs">
          <div class="k-col"><b class="pro-n" data-t="pro.thisweek">${proFig(tot(w[7]))}</b><span class="k-muted k-small">this week so far</span></div>
          <div class="k-col"><b class="pro-n">${proFig(tot(w[6]))}</b><span class="k-muted k-small">last week</span></div>
          <div class="k-col"><b class="pro-n">${proFig(usual)}</b><span class="k-muted k-small">usual week</span></div></div>
        <div class="pro-bars" data-t="pro.bars">${w.map(x => `<div class="pro-bcol"><div class="pro-bstack">
          ${x.o ? `<i class="pro-dot" style="height:${Math.max(5, 70 * x.o / tallest)}px"></i>` : ''}<i class="pro-solid" style="height:${Math.max(5, 70 * x.a / tallest)}px"></i></div>
          <span class="k-muted pro-lab">${x.l}</span></div>`).join('')}</div>
        <div class="k-line k-small k-muted" data-t="pro.key"><span class="k-line"><i class="pro-solid pro-sw"></i>In the plan</span>
          <span class="k-line"><i class="pro-dot pro-sw"></i>Outside the plan (hikes, gym)</span></div>
        <span class="k-muted k-small">Load = minutes × how hard (1–10). A 60-minute run at 5 counts 300. Hikes and gym sessions come from Apple Health. This is the app’s own count: Body › Training load is Garmin’s figure, counted differently, so the two numbers differ. ${unanswered} of 21 had no number from you: counted from the plan's zone, or as 3 (easy).</span>
        ${S.pro_hw && !S.pro_hard ? `<div class="k-col"><div class="k-line"><span class="k-small">Mon 14 Sep · Hike · 1h 30m</span><span class="k-sp"></span>
          ${S.pro_ask ? '' : K.btn('How hard?', 'pro.ask', { t: 'pro.how' })}</div>
          ${S.pro_ask ? `<div class="pro-effort" data-t="pro.effort">${[1, 2, 3, 4, 5, 6, 7, 8, 9, 10].map(n => `<button data-act="pro.hard" data-arg="${n}" data-t="pro.hard:${n}">${n}</button>`).join('')}</div>
            <div class="k-line k-small k-muted"><span>1 very easy</span><span class="k-sp"></span><span>7 hard</span><span class="k-sp"></span><span>10 all out</span></div>` : ''}</div>` : ''}
        ${S.pro_hard ? `<span class="k-small k-oktext">Your ${S.pro_hard} is kept. The hike now counts ${proFig(90 * S.pro_hard)} in this week's dotted bar.</span>` : ''}
      </div>`;
    },
    /* The season bars with their letters (iPad and Mac, the Plan page). */
    'pro.season': S => `
      <h1 class="k-h1">Plan</h1>
      <div class="k-card"><div class="pro-season" data-t="pro.sbars">${[['', 5], ['', 6], ['', 6], ['E', 3], ['', 6], ['', 7], ['E', 4], ['T', 3], ['', 5]].map(([l, h]) =>
        `<div class="pro-scol">${l ? `<b class="pro-sl">${l}</b>` : '<b class="pro-sl">&nbsp;</b>'}<i style="height:${h * 9}px"></i></div>`).join('')}</div>
        <span class="k-muted k-small" data-t="pro.skey">E = easy week · T = test week · Tap a bar to see its week</span></div>`,
    /* The cards between the head card and Load, and below Time in zones, as the code words them. */
    'pro.trend': S => `
      <h1 class="k-h1">Progress</h1>
      <div class="k-card" data-t="pro.trendcard"><b class="k-h2">Is it working?</b>
        <span class="k-small">How far you travel per heartbeat, then against now. Going faster at the same heart rate moves it; so does the same speed at a lower one. Both are fitness.</span>
        <b style="color:var(--ink-run)">Runs</b>
        <div class="k-line"><span class="k-col"><span class="k-muted k-small">then</span><b class="pro-n">6:00 /km</b><span class="k-muted k-small">at 140 bpm</span></span>
          <b class="k-oktext" style="font-size:22px">${icon('up')}</b>
          <span class="k-col"><span class="k-muted k-small">now</span><b class="pro-n">5:46 /km</b><span class="k-muted k-small">at 140 bpm</span></span></div>
        <b class="k-small">+4% · Better — you are covering more ground for the same heartbeats.</b>
        <span class="k-muted k-small">10 logged easy sessions, the first 5 against the last 5.</span>
        <span class="k-muted k-small">Heart rate answers to heat, sleep, coffee and stress as well as to training, so this is worth reading over months rather than weeks.</span></div>`,
    'pro.form': S => `
      <h1 class="k-h1">Progress</h1>
      <div class="k-card" data-t="pro.formcard"><b class="k-h2">Fitness and freshness</b>
        <span class="k-small">Each session costs something — an hour at your threshold heart rate counts 100 points, and an easy hour far fewer. Six weeks of points is fitness; the last week is fatigue; fitness minus fatigue is freshness. These are the app’s own figures: Body › Fitness shows Garmin’s fitness age and VO2 max, which are counted differently.</span>
        <div class="k-grid3"><div class="k-col"><b class="pro-n">42</b><span class="k-muted k-small">fitness</span></div>
          <div class="k-col"><b class="pro-n">55</b><span class="k-muted k-small">fatigue of the last week</span></div>
          <div class="k-col"><b class="pro-n">-13</b><span class="k-muted k-small">freshness: building</span></div></div>
        <div class="k-line k-small k-muted"><span class="k-line"><i class="pro-solid pro-sw"></i>fitness</span><span class="k-line"><i class="pro-dot pro-sw"></i>fatigue</span></div>
        <span class="k-muted k-small">Under zero means you are carrying fatigue, which is where the work gets done; over zero is rested.</span></div>`,
    'pro.weeks': S => {
      const w = [[3, 4], [4, 4], [3.5, 4.5], [5, 5], [2, 5], [4.5, 5], [5.5, 5.5], [4, 5], [5, 5.5], [5, 5.5], [3, 5], [5.5, 6]];
      return `
      <h1 class="k-h1">Progress</h1>
      <div class="k-card" data-t="pro.weekscard"><b class="k-h2">Twelve weeks</b>
        <span class="k-small">51h 00m of 60h 30m asked for over the last twelve finished weeks — 84%.</span>
        <div class="pro-bars">${w.map(([a, p]) => `<div class="pro-bcol"><div class="pro-bstack" style="position:relative"><i class="pro-solid" style="height:${a * 11}px;opacity:.6"></i><u style="position:absolute;left:0;right:0;bottom:${p * 11}px;height:2px;background:var(--win-fg)"></u></div></div>`).join('')}</div>
        <span class="k-muted k-small">Each column is a week with training in it: the hours you did, with a line across it where the plan asked you to reach. Only weeks that are over are counted.</span></div>`;
    },
    'pro.chart': S => `
      <h1 class="k-h1">Progress</h1>
      <div class="k-card" data-t="pro.chartcard"><b class="k-h2">Hours, week by week</b>
        <div class="pro-bars">${[[40, 30, ''], [44, 36, ''], [38, 20, ''], [26, 12, 'T'], [48, 40, ''], [40, 22, 'now'], [52, 0, 'S'], [30, 0, '']].map(([p, d, m]) =>
          `<div class="pro-bcol"><span class="k-muted pro-lab">${m === 'now' ? '' : m}</span><div class="pro-bstack" style="position:relative"><i style="display:block;height:${p}px;border:1.4px solid ${m === 'now' ? 'var(--s-ok)' : 'var(--win-muted)'};border-radius:3px;position:absolute;left:0;right:0;bottom:0"></i><i class="pro-solid" style="height:${d}px;background:var(--sp-run)"></i></div></div>`).join('')}</div>
        <span class="k-small"><b style="color:var(--sp-swim)">Base</b> · <b style="color:var(--sp-bike)">Build</b> · <b style="color:var(--sp-run)">Peak</b></span></div>`,
    'pro.hidden': S => `
      <h1 class="k-h1">Progress</h1>
      <div class="k-card"><b class="k-h2">So far</b><span class="k-small">Of the 3 sessions planned up to yesterday, 3 were done.</span></div>
      <span class="k-small" data-t="pro.hiddenline" style="color:var(--pt);font-weight:600">2 parts appear once more is logged</span>
      <span class="k-muted k-small">Worked out from your sessions each time this screen is opened. Nothing here is stored in the plan, and nothing here changes it.</span>`,
    'pro.mix': S => `
      <h1 class="k-h1">Progress</h1>
      <div class="k-card" data-t="pro.mixcard"><b class="k-h2">Where the hours went</b>
        <span class="k-muted k-small">The whole season so far, by sport: the hours done, their share, and the share the plan asked for.</span>
        ${[['Run', 'run', 38, '19h 20m', 33], ['Bike', 'bike', 34, '17h 20m', 35], ['Swim', 'swim', 18, '9h 10m', 17], ['Strength', 'strength', 10, '5h 10m', 15]].map(([n, k, pc, h, pl]) =>
          `<div class="k-line"><i class="pro-sw" style="background:var(--sp-${k});border-radius:2px;width:10px;height:10px"></i><span>${n}</span><b>${h}</b><span class="k-muted k-small">${pc} % · plan ${pl} %</span></div>`).join('')}</div>`,
    'pro.consist': S => `
      <h1 class="k-h1">Progress</h1>
      <div class="k-card" data-t="pro.consistcard"><b class="k-h2">Consistency</b><span class="k-small">4 in a row right now.</span>
        <div class="k-grid3"><div class="k-col"><b class="pro-n">4</b><span class="k-muted k-small">in a row now</span></div>
          <div class="k-col"><b class="pro-n">9</b><span class="k-muted k-small">most in a row</span></div>
          <div class="k-col"><b class="pro-n">92%</b><span class="k-muted k-small">of those answered</span></div></div></div>`,
    'pro.sport': S => `
      <h1 class="k-h1">Progress</h1>
      <div class="k-card" data-t="pro.sportcard"><b class="k-h2">Which sport you do least</b><span class="k-small">Swim is done least: 75% of its sessions.</span>
        ${[['Swim', 'swim', 75, '6/8'], ['Bike', 'bike', 92, '11/12'], ['Run', 'run', 100, '14/14'], ['Strength', 'strength', 88, '7/8']].map(([n, k, pc, c]) =>
          `<div class="k-line"><i class="pro-sw" style="background:var(--sp-${k});border-radius:50%;width:10px;height:10px"></i><span style="width:62px">${n}</span><b style="width:40px">${pc}%</b><span class="k-muted k-small" style="width:40px">${c}</span><span class="pro-slim" style="flex:1"><i style="width:100%;background:var(--card-2)"></i><i style="width:${pc}%;background:var(--sp-${k})"></i></span></div>`).join('')}</div>`,
    'pro.moves': S => `
      <h1 class="k-h1">Progress</h1>
      <div class="k-card" data-t="pro.movescard"><b class="k-h2">Missed, or moved</b><span class="k-small">2 sessions were moved rather than lost, against 1 missed outright.</span>
        <div class="k-grid3"><div class="k-col"><b class="pro-n">2</b><span class="k-muted k-small">moved</span></div>
          <div class="k-col"><b class="pro-n">1</b><span class="k-muted k-small">missed</span></div></div>
        <span class="k-muted k-small">Counted from this app's own list of moves since Mon 3 Aug, kept on this device only.</span></div>`,
    /* Month in review */
    'pro.month': S => {
      const m = PRO_MONTHS[S.pro_month], newest = S.pro_month === 0;
      return `
      <div class="pro-head" data-t="pro.mhead"><span class="pro-cap">${newest ? 'MONTH IN REVIEW' : 'AN EARLIER MONTH'}</span><b class="pro-month">${m}</b></div>
      <div class="pro-grid">
        <div class="pro-tile" data-t="pro.hours"><span class="pro-tn">HOURS</span><b class="pro-big">14h 20m</b><span class="k-muted k-small">done of 16h 40m planned</span></div>
        <div class="pro-tile"><span class="pro-tn">SESSIONS</span><b class="pro-big">7</b><span class="k-muted k-small">done of 8 planned</span></div>
        <div class="pro-tile" data-t="pro.followed"><span class="pro-tn">PLAN FOLLOWED</span><b class="pro-big">88 <small>%</small></b><span class="k-muted k-small">7 of 8 sessions, as on the Plan page</span></div>
        <div class="pro-tile"><span class="pro-tn">LONGEST SESSION</span><b class="pro-big">2h 30m</b><span class="k-muted k-small">Bike · Wed 9 Sep</span></div></div>
      <div class="pro-tile"><span class="pro-tn">HOURS PER SPORT</span>
        ${[['Swim', 'swim', 2.5, 3], ['Bike', 'bike', 6.5, 7.5], ['Run', 'run', 5.3, 6.2]].map(([n, k, d, p]) => `<div class="k-col" style="gap:2px"><span><b>${n}</b> <span class="k-muted k-small">${dur(d * 60)} of ${dur(p * 60)}</span></span>
          <span class="pro-slim"><i style="width:${100 * p / 7.5}%;background:var(--sp-${k});opacity:.25"></i><i style="width:${100 * d / 7.5}%;background:var(--sp-${k})"></i></span></div>`).join('')}</div>
      <div class="pro-tile" data-t="pro.felt"><span class="pro-tn">HOW YOU FELT</span>
        <span class="k-line"><span>Bad <b>0</b></span><span>Tired <b>1</b></span><span>OK <b>3</b></span><span>Good <b>4</b></span><span>Great <b>1</b></span></span>
        <span class="k-muted k-small">mornings answered, by word</span></div>
      <span class="k-muted k-small" data-t="pro.closing">7 of 8 sessions done, 14h 20m of 16h 40m planned. Longest: Bike, Wed 9 Sep, 2h 30m.</span>
      <div class="k-line"><button class="pro-pdf" data-act="pro.note" data-t="pro.pdf"><span>Report as PDF</span>${icon('share')}</button>
        <button class="pro-earlier" data-act="pro.earlier" data-t="pro.earlier">${S.pro_list ? 'Hide months' : 'Earlier months'}</button></div>
      ${S.pro_list ? `<div class="pro-list" data-t="pro.months">${PRO_MONTHS.map((x, i) => `<button data-act="pro.pick" data-arg="${i}" data-t="pro.pick:${i}"><span ${i === S.pro_month ? 'style="font-weight:700"' : ''}>${x}</span></button>`).join('')}</div>` : ''}`;
    },
    /* Your bests */
    'pro.bests': S => `
      <b class="pro-h" style="color:var(--pt)">Your bests</b>
      <div class="pro-grid">
        <div class="pro-tile" data-t="pro.ride"><span class="pro-tn">LONGEST RIDE</span><span class="k-line"><b class="pro-big">2h 30m</b><b class="k-small">62.4 km</b></span><span class="k-muted k-small">Wed 9 Sep</span>
          <span class="k-muted k-small">Farthest: 64.0 km, Sat 29 Aug</span></div>
        <div class="pro-tile"><span class="pro-tn">LONGEST RUN</span><span class="k-line"><b class="pro-big">1h 10m</b><b class="k-small">12 km</b></span><span class="k-muted k-small">Sun 6 Sep</span></div>
        <div class="pro-tile"><span class="pro-tn">LONGEST SWIM</span><span class="k-line"><b class="pro-big">45m</b><b class="k-small">1,800 m</b></span><span class="k-muted k-small">Tue 1 Sep</span></div>
        <div class="pro-tile" data-t="pro.week"><span class="pro-tn">BIGGEST WEEK</span><b class="pro-big">6h 40m</b><span class="k-muted k-small">Week of Mon 24 Aug</span></div>
        <div class="pro-tile" data-t="pro.row"><span class="pro-tn">LONGEST ROW OF WEEKS</span><b class="pro-big">3 <small>weeks</small></b><span class="k-muted k-small">Ending the week of Mon 31 Aug</span></div></div>`
  },
  actions: {
    'pro.race'(a, S) { S.pro_race = !S.pro_race; },
    'pro.ask'(a, S) { S.pro_ask = true; },
    'pro.hard'(a, S) { S.pro_hard = Number(a); S.pro_ask = false; },
    'pro.earlier'(a, S) { S.pro_list = !S.pro_list; },
    'pro.pick'(a, S) { S.pro_month = Number(a); S.pro_list = false; },
    'pro.note'() { toast('The report has its own chapter, the next one.'); },
  },
  steps: [
    { kind: 'look', head: 'Colour tiles to jump with', shot: 'pro-06-tiles',
      text: 'Under the hours chart stand colour tiles, each one part of Progress with a live figure: here Race 4 days, Load 1h 20m, Routes Map, Done 8 of 8 and Bests 5. Fitness, Zones and Month join them when they have something to show. Tap a tile and the page scrolls to that part.',
      hint: 'The grey line says it: Tap a tile to jump to that part. The tiles only show and jump; they change nothing. The Fitness tile first shows the first sport’s change, then the fitness figure once 14 days of sessions give one. The iPhone shows two columns of tiles, iPad on its side and the Mac four. The picture is an iPhone.', real: 'Progress, under the title (2.20)' },
    { kind: 'look', head: 'A pinned row of chips', set: { screen: 'pro.top' },
      text: 'Scroll down until the tiles are out of sight: a slim row of the same colours stays at the top. The part on screen is a filled chip, the others are pale. Tap a chip to jump there. Scroll back to the top and the row goes away, because the tiles are there again.',
      hint: 'The first card of each part has a strip of the part’s colour along its top edge, so you see where a part starts.', real: 'Progress, scrolled down (2.20)' },
    { kind: 'look', head: 'The Progress tab', shot: 'pro-01-top', text: 'Progress only shows: it suggests nothing and changes nothing in the plan. Every figure is worked out from your sessions each time it opens. From the top: the hours chart, the colour tiles, the head card (<b>4 days to go</b>), three small figure tiles, then <b>Load</b> and the cards below it. The next chapter reads tests, zones and steady weeks.',
      hint: 'Since 2.50 there is no At a glance tab: its parts stand on this page. A part with nothing to show yet is left out, and a purple line at the foot counts them.',
      real: 'the Progress tab (purple)' },
    { kind: 'look', head: 'Hours, week by week', set: { screen: 'pro.chart' }, target: 'pro.chartcard',
      text: 'The page opens with <b>Hours, week by week</b>, one column for each week of the plan. The colour is what you did, by sport; the outline is what the plan asked for, and this week’s has a green outline. A <b>T</b> marks a test week, an <b>S</b> a race simulation, a flag the race. The phase names stand under it.',
      hint: 'This was the At a glance page. Its chapter reads the chart and the season cards in full.', real: 'Progress, at the top (2.50)' },
    { kind: 'look', head: 'The head card: the road to the race', target: 'pro.head', text: 'The big number is the time to the race: weeks to go, or days to go from 21 days out. Under it, the day of the race, then the phases of your build as one bar, with a thin green line for today. The words under the bar say which phase you are in.' },
    { kind: 'try', head: 'Ask what the race is', target: 'pro.race', text: 'Press <b>The race</b>, the button with the flag.', until: S => S.pro_race,
      ok: 'The race’s own words open, and <b>Open your race page ›</b> takes you to the race page. It has its own chapter.', robot: [['act', 'pro.race']] },
    { kind: 'look', head: 'The three figures under the bar', target: 'pro.figs',
      text: 'Left: sessions done so far, of all in the plan. Middle: time you did, against the time the plan asked for up to now. Right: every planned hour up to the race. The red line appears only when earlier sessions have no mark: they count as missed. The card So far, lower down, counts done, missed and not marked.' },
    { kind: 'look', head: 'Is it working?', set: { screen: 'pro.trend' }, target: 'pro.trendcard',
      text: 'This card compares the first half of a sport’s logged sessions with the last half (easy ones, effort 5 or less, when there are 8 of them): how far you travel per heartbeat. An arrow up is better, down is a little lower, across is steady. While no sport has enough sessions with a distance, a time and a heart rate, the whole card is left out.' },
    { kind: 'look', head: 'Fitness and freshness', set: { screen: 'pro.form' }, target: 'pro.formcard',
      text: 'Each session is turned into what it cost, so an easy hour counts far less than an hour at threshold. Fitness is six weeks of that, fatigue is the last week, and the third figure, freshness, is the difference: under zero you are carrying work, over zero you are rested. The card appears once 14 days of sessions give a figure.',
      hint: 'The word after <b>freshness:</b> is deep in it, building, holding, fresh or very fresh. It describes; it advises nothing.' },
    { kind: 'look', head: 'The Load card', shot: 'pro-02-load',
      text: 'Load is minutes times how hard, 1 to 10: a 60-minute run at 5 counts 300. Figures: this week so far (467), last week and your usual week. Eight weekly bars, the last <b>now</b>: solid is the plan, dotted is outside it, like a hike. A grey line says how many had no number from you.',
      hint: 'This is the app’s own count. Body › Training load is Garmin’s figure, counted differently, so the two numbers differ. Without a number from you, a session counts by the plan’s zone (Z1 2, Z2 3, Z3 5, Z4 7, Z5 9), or 3 with no zone.' },
    { kind: 'try', head: 'Give a hike its number', set: { screen: 'pro.load' }, target: S => S.pro_ask ? 'pro.effort' : 'pro.how',
      text: 'Under the card a Health workout has no number yet. Press <b>How hard?</b>, then press <b>6</b>.', until: S => S.pro_hard === 6,
      ok: 'Your 6 is kept. The hike counts 90 × 6 = 540 in this week’s dotted bar, and the line above says one fewer was guessed.', robot: [['act', 'pro.ask'], ['act', 'pro.hard', '6']] },
    { kind: 'look', head: 'Time in zones', shot: 'tst-04-zones-card',
      text: 'Under Load, <b>Time in zones · this week</b>: Z1 to Z5 with the minutes beside each name, and last week in words. A grey line says what the plan asked for, only when this week’s sessions name zones. The minutes are the pulse zones as Garmin counted them, and the card shows only when a Garmin key is saved and Garmin has sent them.' },
    { kind: 'look', head: 'Twelve weeks', set: { screen: 'pro.weeks' }, target: 'pro.weekscard',
      text: 'Each purple column is the hours you did in a week; the dark line across it is the hours the plan asked for. The sentence at the top is the total, as a percentage. Only weeks that are over count, so this week never shows its remaining sessions as hours missed. Until three weeks hold training, the card is left out.' },
    { kind: 'look', head: 'Where the hours went', set: { screen: 'pro.mix' }, target: 'pro.mixcard',
      text: 'Near the foot, <b>Where the hours went</b> counts the whole season so far, by sport: one coloured bar, then a row for each sport with its time, its share and the share the plan asked for, like 38 % · plan 33 %. It needs something done before it shows.',
      hint: 'Until 2.50 a second card counted the last twelve weeks by sport and marked a sport five points off. It is gone; this one stands once.', real: 'Progress, near the foot (2.50)' },
    { kind: 'look', head: 'Consistency', set: { screen: 'pro.consist' }, target: 'pro.consistcard',
      text: 'In a row now is how many sessions in a row you have done, counting back from the last one due. Most in a row is the longest such run. The last figure is the share of the sessions you marked done or missed that were done. A missed or not marked session ends a run.' },
    { kind: 'look', head: 'Which sport you do least', set: { screen: 'pro.sport' }, target: 'pro.sportcard',
      text: 'Each sport with the share of its planned sessions done, and done over planned beside it. A session with no mark counts as not done. The sentence names the sport done least, only when it has at least 3 planned sessions and is below 100%.' },
    { kind: 'look', head: 'Missed, or moved', set: { screen: 'pro.moves' }, target: 'pro.movescard',
      text: '<b>Moved</b> counts past sessions you moved to another day, unless you marked them missed; <b>missed</b> counts the ones you marked missed. The app remembers its own moves, on this device only.' },
    { kind: 'look', head: 'Easy and test weeks: the letters E and T', set: { device: 'pad', part: 'plan', screen: 'pro.season' }, target: 'pro.skey', only: 'iPad and Mac',
      text: 'On the Plan page of an iPad or Mac, the season bars carry a small <b>E</b> over an easy week and a <b>T</b> over a test week. On wide bars the words Easy and Test stand there instead. A test week always shows its letter. The key names only the letters that occur in your plan.', real: 'Plan page, season bars' },
    { kind: 'look', head: 'Month in review', set: { screen: 'pro.month' }, shot: 'pro-04-month-review',
      text: 'The purple head card names the last finished month, from the 1st. The picture shows an empty invented month, October 2026: Hours 0m of 0m planned, Sessions 0, Plan followed and Longest session a dash. Below, <b>How you felt</b> counts mornings by word, then <b>Report as PDF</b> and <b>Earlier months</b>.' },
    { kind: 'try', head: 'Go to an earlier month', set: { screen: 'pro.month' }, target: S => S.pro_list ? 'pro.pick:1' : 'pro.earlier',
      text: 'Press <b>Earlier months</b>, then press <b>July 2026</b>.', until: S => S.pro_month === 1,
      ok: 'The head card now reads AN EARLIER MONTH. Every finished month back to the plan’s first is in that list.', robot: [['act', 'pro.earlier'], ['act', 'pro.pick', '1']] },
    { kind: 'look', head: 'Your bests', shot: 'pro-05-bests',
      text: 'Longest ride, run and swim by time, with the distance beside it and the date: here a ride of 1h 02m, 28.4 km. The grey <b>Farthest</b> line shows only when another session went farther (42 km). Pressing a ride, run or swim tile opens that session. <b>Biggest week</b> and <b>Longest row of weeks</b> come from logged, not-missed plan sessions, never extras.' },
    { kind: 'look', head: 'The lower block of Progress', shot: 'pro-03-new-cards',
      text: 'Further down: <b>Steady weeks</b> with its row of squares, <b>Your bests</b>, then <b>Tests</b> with the threshold pulse. After them the season’s own cards: <b>How the plan is built</b>, <b>Tests and zones</b>, <b>Rules for bending the plan</b>. The next chapter reads Steady weeks and Tests.' },
    { kind: 'look', head: 'Parts that wait', set: { screen: 'pro.hidden' }, target: 'pro.hiddenline',
      text: 'A part with nothing to show yet is not drawn: no card that says Not yet. Near the foot a purple line counts them, for example <b>2 parts appear once more is logged</b>. When none waits, there is no line. Under it a grey line says the figures are worked out each time and change nothing.',
      hint: 'Left out while empty: Is it working?, Fitness and freshness, Twelve weeks, Time in zones, Fitter at the same pulse, Where the hours went, Tests and zones. The Routes card stays, because it asks you to add your Garmin key.', real: 'Progress, at the foot (2.50)' },
    { kind: 'look', head: 'Routes: the month on a map', set: { screen: 'pro.top' },
      text: 'The card <b>ROUTES</b> shows this month’s outdoor routes from Garmin on a small map, each sport in its own colour, with a line like “12 routes · 5 runs · 6 rides · 1 hike”. Outdoor means runs, rides, open-water swims, hikes and walks with a GPS track; a treadmill run, a pool swim and the gym are not on it.',
      hint: 'Without a Garmin key the card says: Routes come from Garmin. Add your Garmin key in Settings › Connections › Garmin. While it reads it says Reading your routes…; if Garmin did not answer, Garmin did not answer just now. Tap to try again. The map is taller on iPad and Mac (240 points) than on iPhone (140).', real: 'Progress › Routes (2.19)' },
    { kind: 'look', head: 'The Routes page', set: { screen: 'pro.top' },
      text: 'A tap on the card opens a full map you can move and zoom. At the top the month, with ‹ and › to go back and forward. The chips <b>Run</b>, <b>Bike</b>, <b>Swim</b> and <b>Hike</b> are filled when that sport’s routes are shown and outlined when hidden. A tap on a route gives a small plate: the day, Garmin’s name, the distance in km and the time. <b>Done</b> closes it.',
      hint: 'On the Mac, Escape closes it too. The map first frames the area where most of your routes are; a far-away route is still drawn, so move or zoom the map to see it. Up to 20 new routes are read on each visit, and each is kept on the device.', real: 'Progress › Routes › the map (2.19)' },
    { kind: 'look', head: 'Fitter at the same pulse', shot: 'pro-07-fitter',
      text: 'Under the Routes card a blue line says <b>On target: 0 of 2 sessions this week</b>: the sessions of the week that have a score. Below it a pink card, <b>FITTER AT THE SAME PULSE</b>, compares your pace at the same pulse: <b>Run: 5:58 /km in Sep at the same pulse</b> and a ride in km/h, with a slim bar for each month.',
      hint: 'With only one month of sessions there is nothing to compare yet, so the lines show the one month. It uses runs and rides of 20 minutes or more at your zone 2 pulse, the middle value of each month. A month with fewer than 2 such sessions shows a dash.', real: 'Progress, under Routes' },
    { kind: 'look', head: 'The page behind it', shot: 'pro-08-fitter-page',
      text: 'A tap opens <b>Fitter at the same pulse</b>: a tile for the run (pace, and power when there is enough) and one for the ride (speed), then the words <b>How it is worked out</b>. It only shows; it changes nothing in your plan.' },
    { kind: 'check', head: 'A swim with no mark', set: { screen: 'pro.top' }, text: 'Last Tuesday’s swim has no mark: you never pressed Done or Missed. How does Progress count it?',
      answers: ['As done', 'As missed, and So far shows it under not marked', 'It leaves it out until you answer'], right: 1,
      ok: 'Right. A past session with no mark counts as missed. If you did swim, open it and tap Done; if not, there is nothing to do: it is gone.' },
    { kind: 'check', head: 'A hike with no number', text: 'Apple Health holds a 90-minute hike that is in neither the plan nor your extras, and you never answered How hard?. What does the Load card do with it?',
      answers: ['Leaves it out', 'Counts it in a dotted bar as 3, which is easy, and says so', 'Asks the plan for a zone'], right: 1,
      ok: 'Right. It counts in the dotted bar with 3 for easy, and the card says how many were counted that way.' },
    { kind: 'check', head: 'What goes into Your bests?', text: 'You did a long hike as an extra workout, and a ride you marked missed. Which of these can become a best?',
      answers: ['Both', 'Only the hike', 'Neither: only logged sessions of the plan that were not missed'], right: 2,
      ok: 'Right. Extras and missed sessions are never in the bests.' },
  ],
});
