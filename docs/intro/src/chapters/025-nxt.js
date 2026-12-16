/* Chapter 2b — Coaching cards on Today (2.18; 2.49: one heading Next week with the Coach's check-in card — NextWeekPair.swift;
   2.49.5 the small blue SUGGESTION label; 2.49.6 the button words Change my plan / Make it easier / Train as planned; 2.50 the cards are notes under
   the week card, one open at a time (TodayCard250, Today250.swift) —
   NextWeekPairArea.swift, CoachView CoachCardView; the week-jump card — Train249.swift WeekJump, SuggestionCard). Sources: NextWeekTunedCard.swift (NEXT WEEK, TUNED, Change my plan, Train as planned, Changed — Undo,
   Next week stays as planned), ZonesFromSessions.swift (ZONES FROM YOUR SESSIONS, Use the new zones, Keep mine, RUN POWER ZONES, the pill
   Power …), CoachBlockIntro.swift (NEW BLOCK, Got it), RuleBookWords, NextWeekTuning.swift, SessionZones.swift (bands since 2.27), the guide's
   2.18 entry. Every figure is invented. */
const NXT_LINES = ['Tue run: 60 → 50 min', 'Wed run → easy', 'Sat bike: 100 → 80 min'];
const NXT_BLOCK = [['WHAT IT IS FOR', 'Adding harder work on top of the base you have built.'], ['WHAT WILL FEEL DIFFERENT', 'A few sessions are firmer and the long ones get longer.'],
  ['ONE THING TO WATCH', 'Keep the easy days easy so the hard days can be good.']];
const nxtSunday = () => `<div class="k-card"><span class="k-line">${K.sport('run')}<span class="k-col"><span class="k-sportword k-sp-run">Run</span><b>Long run</b>
  <span class="k-muted k-small">Sunday 20 September · 1h 10m</span></span>${K.done()}</span></div>`;
const nxtTune = S => {
  if (S.nxt_tune === 'card') return `<div data-t="nxt.tcard"><div class="nxt-head nxt-i"><span class="nxt-cap">Next week, tuned</span><b class="nxt-fig">3 <span style="font-size:12.5px">changes to next week</span></b></div>
    <div class="nxt-tile nxt-ti">${NXT_LINES.map(l => `<span class="nxt-line">${esc(l)}</span>`).join('')}
      <span class="nxt-why">Why: three sessions felt hard this week.</span>
      <div class="nxt-two"><button class="nxt-eq nxt-cp nxt-fill" data-act="nxt.take" data-t="nxt.take">Change my plan</button><button class="nxt-eq nxt-cp" data-act="nxt.keep" data-t="nxt.keep">Train as planned</button></div>
      <span class="nxt-small">Training suggestion — not medical advice.</span></div></div>`;
  if (S.nxt_tune === 'taken') return `<div class="nxt-tile nxt-ti" data-t="nxt.tchanged"><span class="nxt-cap2" style="color:#4F46E5">Next week, tuned</span>
    <span class="k-line"><b>Changed —</b><button class="nxt-undo nxt-cp" data-act="nxt.undo" data-t="nxt.undo">Undo</button></span>${NXT_LINES.map(l => `<span class="nxt-grey">${esc(l)}</span>`).join('')}
    <span class="nxt-next">Next: Undo stays here until midnight; after that you find it in Settings › Changes to the plan.</span></div>`;
  if (S.nxt_tune === 'stays') return `<span class="nxt-grey" data-t="nxt.stays">Next week stays as planned</span>`;
  if (S.nxt_tune === 'withdrawn') return `<span class="nxt-grey" data-t="nxt.withdrawn">Withdrawn: you changed next week with the Coach.</span>`;
  return '';
};
/* 2.49: the Coach's Sunday check-in card, under the same heading, after the rules' card. */
const nxtCoach = S => {
  if (S.nxt_coach === 'none') return '';
  const fitsLine = S.nxt_tune === 'taken' && S.nxt_coach === 'open'
    ? (S.nxt_fits ? 'You took “Next week, tuned”. This card was checked against the changed plan and still fits.' : 'No longer fits: you changed next week with “Next week, tuned”.') : '';
  const broken = fitsLine && !S.nxt_fits;
  return `<div class="nxt-coach" data-t="nxt.coach"><div class="nxt-coachhead"><span class="nxt-cap2 nxt-cc">From the Coach’s Sunday check-in</span><button class="nxt-undo nxt-cc" data-act="nxt.noop">Read it in Coach</button></div>
    ${fitsLine && !broken ? `<span class="nxt-grey" data-t="nxt.fits">${fitsLine}</span>` : ''}
    <div class="nxt-ccard"><b class="nxt-cc k-small">Change to your plan</b><span class="k-small">A calmer start to next week</span>
      <span class="nxt-grey"><b>Why:</b> Body Battery under 50 on two mornings</span>
      <span class="nxt-grey">Tue 22 Sep · Run · 60 min</span><span class="k-small"><b class="nxt-cc">→</b> <b>Tue 22 Sep · Run · 45 min · easy</b></span>
      <span class="nxt-cc k-small">Week: 6h 55m → 6h 40m</span>
      ${broken ? `<span class="nxt-warn" data-t="nxt.nofit">${fitsLine}</span>` : ''}
      ${S.nxt_coach === 'applied' ? `<span class="k-line"><span class="nxt-ok">Changed your plan</span><button class="nxt-undo nxt-cc" data-act="nxt.cundo">Undo</button></span>`
        : `<div class="nxt-two">${broken ? '<button class="nxt-eq nxt-cc" data-act="nxt.noop" data-t="nxt.cclose">Close</button>'
          : '<button class="nxt-eq nxt-cc" data-act="nxt.ckeep">Train as planned</button><button class="nxt-eq nxt-cc nxt-cfill" data-act="nxt.capply" data-t="nxt.capply">Change my plan</button>'}</div>`}</div></div>`;
};
const nxtPair = S => {
  const any = (S.nxt_tune !== 'none' && S.nxt_tune !== 'kept') || S.nxt_coach !== 'none';
  if (!any) return '';
  const next = S.nxt_tune === 'card' || S.nxt_coach === 'open';
  return `<span class="nxt-heading" data-t="nxt.heading">Next week</span>${nxtTune(S)}${nxtCoach(S)}
    ${next ? '<span class="nxt-next" data-t="nxt.pairnext">Next: nothing changes without your tap; these offers leave Today when Mon 21 Sep ends.</span>' : ''}`;
};
/* 2.49: the Monday card when the plan's week jumps well above what you did lately (rule WJ). */
const nxtJump = S => S.nxt_jump === 'none' ? '' : S.nxt_jump === 'taken'
  ? `<div class="nxt-act" data-t="nxt.jtaken"><b>Changed your plan: ${S.nxt_jpick === 1 ? 'Sat run: 60 → 50 min' : 'Long sessions at 80 %: Sat run 60 → 50 min, Sun bike 100 → 80 min'}</b> <span class="nxt-grey">·</span> <button class="nxt-undo nxt-cp" data-act="nxt.jundo">Undo</button></div>`
  : `<div class="nxt-sug" data-t="nxt.jcard"><span class="nxt-sugl" data-t="nxt.label">SUGGESTION</span><b class="nxt-jhead">Long sessions at 80 %: Sat run 60 → 50 min, Sun bike 100 → 80 min</b>
    <span class="nxt-why">Why: this week is 6h 30m. Your last three weeks averaged 4h 10m.</span>
    <div class="nxt-two"><button class="nxt-eq nxt-cp nxt-fill" data-act="nxt.jtake" data-arg="0" data-t="nxt.jtake">Make it easier</button><button class="nxt-eq nxt-cp" data-act="nxt.noop">Train as planned</button></div>
    ${S.nxt_jother ? ['Sat run: 60 → 50 min', 'Sun bike: 100 → 80 min'].map((l, i) => `<div class="nxt-orow"><span>${l}</span><button data-act="nxt.jtake" data-arg="${i + 1}" data-t="nxt.jtake${i + 1}">Make it easier</button></div>`).join('')
      : '<button class="nxt-other" data-act="nxt.jother" data-t="nxt.jother">Other choice</button>'}
    <span class="nxt-next">Next: the card closes tonight if you do not answer; your plan then stays as it is.</span>
    <span class="nxt-small">Training suggestion — not medical advice.</span></div>`;
const nxtZone = S => {
  if (S.nxt_zone === 'card') return `<div data-t="nxt.zcard"><div class="nxt-head nxt-f"><span class="nxt-cap">Zones from your sessions</span><b>Your sessions point to stronger zones</b></div>
    <div class="nxt-tile nxt-tf"><span class="nxt-cap2" style="color:#A21CAF">Threshold pulse</span><span class="nxt-fig2">160 → 164 <small>bpm</small></span><span class="nxt-small">From 8 Sep run · 12 Sep ride</span></div>
    <div class="nxt-tile nxt-tf"><span class="nxt-cap2" style="color:#A21CAF">Run power</span><span class="nxt-fig2">none yet → 258 <small>W</small></span><span class="nxt-small">From 8 Sep run · 15 Sep run</span></div>
    <span class="nxt-grey" style="margin-top:5px;display:block">Use the new zones adds “Your sessions” to your tests; your zones follow it until your next test. Run power targets then show beside your pulse on runs.</span>
    <div class="nxt-two" style="margin-top:6px"><button class="nxt-eq nxt-cf" data-act="nxt.use" data-t="nxt.use">Use the new zones</button><button class="nxt-eq nxt-cf" data-act="nxt.mine" data-t="nxt.mine">Keep mine</button></div></div>`;
  if (S.nxt_zone === 'taken') return `<div class="nxt-tile nxt-tf" data-t="nxt.zchanged"><span class="nxt-cap2" style="color:#A21CAF">Zones from your sessions</span>
    <span class="k-line"><b>Changed —</b><button class="nxt-undo nxt-cf" data-act="nxt.zundo" data-t="nxt.zundo">Undo</button></span><span class="nxt-grey">Threshold pulse 160 → 164 bpm</span><span class="nxt-grey">Run power none yet → 258 W</span></div>`;
  return '';
};
const nxtBlockCard = S => S.nxt_block !== 'card' ? '' : `<div data-t="nxt.bcard"><div class="nxt-head nxt-b"><span class="nxt-cap">New block</span><b>Build 1</b></div>
  ${NXT_BLOCK.map(([h, t]) => `<div class="nxt-tile nxt-tb"><span class="nxt-wh" style="color:var(--i-today)">${h}</span><span>${esc(t)}</span></div>`).join('')}
  <div style="margin-top:6px">${K.btn('Got it', 'nxt.got', { main: true, t: 'nxt.got' })}</div></div>`;
/* 2.50: the cards are notes under the week card; only the most important one is open (TodayCard250: Next week, new block, zones). */
const nxtNotes = S => {
  const all = [nxtPair(S), nxtBlockCard(S), nxtZone(S)].filter(h => h.trim());
  if (!all.length) return '';
  const wait = all.length - 1, open = S.nxt_open && wait > 0;
  return `<div data-t="nxt.notes">${all[0]}${open ? all.slice(1).join('') : ''}${wait > 0 ? `<button class="nxt-more" data-act="${open ? 'nxt.fewer' : 'nxt.more'}" data-t="${open ? 'nxt.fewer' : 'nxt.more'}">${icon(open ? 'up' : 'down')}${open ? 'Show fewer' : wait === 1 ? '1 more note' : wait + ' more notes'}</button>` : ''}</div>`;
};
const nxtBlockLines = () => NXT_BLOCK.map(([h, t]) => `<div class="nxt-tile nxt-tb"><span class="nxt-wh" style="color:var(--i-today)">${h}</span><span>${esc(t)}</span></div>`).join('');
CHAPTER({
  id: 'nxt',
  title: 'Coaching cards on Today',
  icon: 'growth',
  needs: 'Nothing, but a few weeks of logged sessions. The cards look at what you logged, how your mornings felt and, with a Garmin key, your load.',
  gives: 'You know the cards that offer a change, what each does when you press, and how to take every change back. Nothing changes in your plan until you press.',
  start: () => ({ device: 'phone', part: 'today', screen: 'nxt.today', nxt_tune: 'card', nxt_zone: 'none', nxt_block: 'none', nxt_read: false, nxt_mine: false,
    nxt_coach: 'none', nxt_fits: true, nxt_jump: 'card', nxt_jother: false, nxt_jpick: 0, nxt_open: false }),
  screens: {
    'nxt.today': S => `<h1 class="k-h1">Today</h1><span class="k-muted k-small">Sunday 20 September</span>
      ${S.nxt_tune === 'kept' ? '<div class="nxt-act" data-t="nxt.keptline"><b>You kept next week as planned</b> <span class="nxt-grey">· the card is closed</span></div>' : ''}${nxtSunday()}
      <div class="k-card"><b>This week</b><span class="k-muted k-small">4h 55m of 4h 55m · as planned</span></div>${nxtNotes(S)}`,
    'nxt.monday': S => `<h1 class="k-h1">Today</h1><span class="k-muted k-small">Monday 21 September</span>${nxtJump(S)}
      <div class="k-card"><span class="k-line">${K.sport('swim')}<span class="k-col"><span class="k-sportword k-sp-swim">Swim</span><b>Easy swim, steady</b>
        <span class="k-line">${K.chip('40m')}${K.chip('Z2')}</span></span></span></div>`,
    'nxt.yz': S => `${K.back('Settings', 'nxt.noop')}<h1 class="k-h1">Your zones</h1>${nxtZone(S)}
      <div class="nxt-tile nxt-tg" data-t="nxt.power"><span class="nxt-cap2" style="color:#A16207">Run power zones</span><span class="nxt-fig2">250 <small>W threshold</small></span>
        <span class="nxt-small">From your sessions, 12 Sep</span>
        ${[['Z1 — Recovery', 'up to 200 W'], ['Z2 — Endurance', '201–220 W'], ['Z3 — Tempo', '221–238 W'], ['Z4 — Threshold', '239–263 W'], ['Z5 — Above threshold', 'from 264 W']].map(([a, b]) => `<span class="nxt-pow"><span>${a}</span><b>${b}</b></span>`).join('')}
        <span class="nxt-small">Each zone as a share of your run threshold power: up to 80 %, 81–88, 89–95, 96–105, from 106 %. Shown beside the pulse on your runs.</span></div>`,
    'nxt.run': S => `${K.back('Today', 'nxt.noop')}<span class="k-line">${K.sport('run', { size: 40 })}<span class="k-col"><span class="k-sportword k-sp-run">Run</span><span class="k-muted">Wednesday 16 September</span></span></span>
      <b style="font-size:17px;line-height:1.2">Easy run + 4x20 s strides</b><span class="k-muted k-small">Why: easy aerobic — builds your base without costing much.</span>
      <span class="k-line">${K.chip('35m')}${K.chip('Z2')}<span data-t="nxt.pill">${K.chip('Power 201–220 W')}</span></span>
      <div class="k-card">${K.nav('This block: Build 1 — what it is for', 'nxt.row', { t: 'nxt.row' })}</div>`,
  },
  sheets: {
    'nxt.blocksheet': S => `<h3>Block</h3><div class="nxt-head nxt-b"><span class="nxt-cap">Block</span><b style="font-size:17px">Build 1</b></div>${nxtBlockLines()}
      <div class="k-foot">${K.btn('Done', 'nxt.close', { main: true, t: 'nxt.close' })}</div>`,
  },
  actions: {
    'nxt.more'(a, S) { S.nxt_open = true; },
    'nxt.fewer'(a, S) { S.nxt_open = false; },
    'nxt.take'(a, S) { S.nxt_tune = 'taken'; },
    'nxt.capply'(a, S) { S.nxt_coach = 'applied'; if (S.nxt_tune === 'card' || S.nxt_tune === 'stays') S.nxt_tune = 'withdrawn'; },
    'nxt.cundo'(a, S) { S.nxt_coach = 'none'; S.nxt_tune = 'card'; },
    'nxt.ckeep'(a, S) { S.nxt_coach = 'none'; },
    'nxt.jtake'(a, S) { S.nxt_jump = 'taken'; S.nxt_jpick = Number(a) || 0; },
    'nxt.jundo'(a, S) { S.nxt_jump = 'card'; },
    'nxt.jother'(a, S) { S.nxt_jother = true; },
    'nxt.undo'(a, S) { S.nxt_tune = 'card'; },
    'nxt.keep'(a, S) { S.nxt_tune = 'kept'; },
    'nxt.use'(a, S) { S.nxt_zone = 'taken'; },
    'nxt.zundo'(a, S) { S.nxt_zone = 'card'; },
    'nxt.mine'(a, S) { S.nxt_zone = 'none'; S.nxt_mine = true; },
    'nxt.got'(a, S) { S.nxt_block = 'gone'; },
    'nxt.row'(a, S) { S.sheet = 'nxt.blocksheet'; S.nxt_read = true; },
    'nxt.close'(a, S) { S.sheet = null; },
    'nxt.noop'() { toast('This page has its own chapter.'); },
  },
  steps: [
    { kind: 'look', head: 'Next week: one heading, two offers', set: { nxt_coach: 'open' }, target: 'nxt.heading', real: 'Today, Sunday and Monday',
      text: 'On Sunday and Monday, offers to change next week stand under one heading, <b>NEXT WEEK</b>, under the week card: first the rules’ indigo card, then the Coach’s card from your Sunday check-in. A grey <b>Next:</b> line ends the part: nothing changes without your tap, and the offers leave Today when Monday ends.',
      hint: 'Each card only offers; your plan changes only when you press. Its buttons say what they do: Change my plan, and Train as planned.' },
    { kind: 'look', head: 'One note at a time', set: { nxt_zone: 'card', nxt_block: 'card' }, target: 'nxt.more', real: 'Today, under the week card',
      text: 'These cards are notes, and only the most important one is open. Here it is <b>NEXT WEEK</b>; the new block and the zones wait behind one green line, <b>2 more notes</b>. The order: a suggestion, Next week, a new block, then new zones.',
      hint: 'Press the line and the others open in place; Show fewer folds them. A note that has nothing to say takes no room.' },
    { kind: 'try', head: 'Open the waiting notes', set: { nxt_zone: 'card', nxt_block: 'card' }, target: S => S.nxt_open ? 'nxt.fewer' : 'nxt.more',
      text: 'Press <b>2 more notes</b>.', until: S => S.nxt_open, ok: 'The new block and the zones open under Next week, and the line says <b>Show fewer</b>. They are folded again the next time the app starts.',
      robot: [['act', 'nxt.more']] },
    { kind: 'look', head: 'Next week, tuned', shot: 'nxt-08-tuned',
      text: 'From Sunday, once Sunday’s sessions are done or missed (or from 17:00), and through Monday until you answer, the indigo card <b>NEXT WEEK, TUNED</b> stands first under the heading <b>NEXT WEEK</b>. Here: <b>3 changes to next week</b>, one per line, a <b>Why:</b> line, then <b>Change my plan</b> and <b>Train as planned</b>.',
      hint: 'Under the card a Next: line says nothing changes without your tap, and when the offers leave Today. It looks at sessions that felt hard, mornings you answered Bad or Tired, and Garmin’s load of 7 days against 28. It never reads sleep.', real: 'Today' },
    { kind: 'try', head: 'Change my plan', target: 'nxt.take', text: 'Press <b>Change my plan</b>.', until: S => S.nxt_tune === 'taken',
      ok: 'All three changes are written to next week in one save. The card turns into <b>Changed —</b> with an <b>Undo</b>, and a grey line: Undo stays here until midnight, then it is in Settings › Changes to the plan.', robot: [['act', 'nxt.take']] },
    { kind: 'try', head: 'Undo takes everything back', set: { nxt_tune: 'taken' }, target: 'nxt.undo', text: 'Press <b>Undo</b>.', until: S => S.nxt_tune === 'card',
      ok: 'One Undo takes back all three changes at once, and the card is open again. Undo stays on Today for the rest of that day only.', robot: [['act', 'nxt.undo']] },
    { kind: 'try', head: 'Train as planned', target: 'nxt.keep', text: 'Press <b>Train as planned</b>.', until: S => S.nxt_tune === 'kept',
      ok: 'The card is closed and nothing in your plan has changed. Near the top of Today one line says <b>You kept next week as planned · the card is closed</b>. There is no Undo for that.', robot: [['act', 'nxt.keep']] },
    { kind: 'look', head: 'When nothing needs changing', set: { nxt_tune: 'stays' }, target: 'nxt.stays',
      text: 'When your week went as planned there is no card, only one grey line under the heading: <b>Next week stays as planned</b>. Now and then the rule even lets the long ride and the long run grow by 10 percent.',
      hint: 'No card at all in a pause, in an illness step or in race week. It never touches tests, simulations, the race, or anything done, missed or past, and it never moves a day.' },
    { kind: 'try', head: 'Take the Coach’s card instead', set: { nxt_coach: 'open' }, target: 'nxt.capply',
      text: 'Under the rules’ card stands the Coach’s card, <b>From the Coach’s Sunday check-in</b>, with <b>Train as planned</b> and <b>Change my plan</b>. Press its <b>Change my plan</b>.',
      until: S => S.nxt_coach === 'applied', ok: 'The Coach’s change is in your plan. The rules’ card is gone; in its place one grey line: <b>Withdrawn: you changed next week with the Coach.</b> Undo on the Coach’s card brings it back.',
      robot: [['act', 'nxt.capply']], real: 'Today › Next week',
      hint: 'The rules’ card was worked out for the plan as it stood before, so it steps aside.' },
    { kind: 'look', head: 'The other way round', set: { nxt_tune: 'taken', nxt_coach: 'open', nxt_fits: false }, target: 'nxt.nofit',
      text: 'You took the rules’ card first. The Coach’s card is checked again against the changed plan. If it still fits, a line above it says so and <b>Change my plan</b> stays. If not, it says <b>No longer fits: you changed next week with “Next week, tuned”.</b> and offers only <b>Close</b>.' },
    { kind: 'look', head: 'Monday: a big week after quiet ones', shot: 'nxt-09-jump', real: 'Today, first morning of a plan week',
      text: 'Once a plan week, at the first morning check, the app compares this week with your last three finished weeks. Much more (over 30 % and at least 45 minutes): <b>Long sessions at 80 %: Sat run 100 → 80 min, Sun bike 150 → 120 min</b>, and <b>Why: this week is 6h 30m. Your last three weeks averaged 4h 10m.</b>',
      hint: 'A small blue SUGGESTION label stands above it. This card can only make things lighter, so the buttons are <b>Make it easier</b> and <b>Train as planned</b>, with Other choice; the Next: line says it closes tonight. Weeks with nothing done, or touched by illness, a way back or a pause, are left out. Quiet in plan weeks 1 to 3, easy, race and taper weeks.' },
    { kind: 'try', head: 'See the other choices', set: { screen: 'nxt.monday', nxt_tune: 'none' }, target: S => S.nxt_jother ? 'nxt.jtake1' : 'nxt.jother',
      text: 'This Monday’s card offers both long sessions at 80 %. Press <b>Other choice</b>, then <b>Make it easier</b> beside the long run alone.',
      until: S => S.nxt_jump === 'taken' && S.nxt_jpick === 1, ok: 'Only Saturday’s run is shorter. One line says <b>Changed your plan: Sat run: 60 → 50 min</b>, with <b>Undo</b> until midnight.',
      robot: [['act', 'nxt.jother'], ['act', 'nxt.jtake', '1']], real: 'Today, Monday morning',
      hint: 'It stays quiet in the first three weeks of a plan, in easy, race, wrap-up and taper weeks, while ill or on the way back, and for 14 days after Train as planned.' },
    { kind: 'look', head: 'Zones from your sessions', shot: 'nxt-04-zones-card',
      text: 'The fuchsia card says <b>Your sessions point to stronger zones</b>. Under it a tile for each number that moved: <b>THRESHOLD PULSE</b> 156 → 160 bpm, <b>RUN POWER</b> none yet → 258 W, <b>SWIM PACE</b> 1:54 → 1:51 per 100 m, each with the sessions it comes from. Two outlined buttons: <b>Use the new zones</b> and <b>Keep mine</b>.' },
    { kind: 'look', head: 'After Use the new zones', shot: 'nxt-05-zones-changed',
      text: 'After <b>Use the new zones</b> the card says <b>Changed —</b> with <b>Undo</b> and the new numbers: Threshold pulse 160 → 164 bpm, Run power none yet → 258 W.',
      hint: 'Undo stays for the rest of the day.' },
    { kind: 'try', head: 'Use the new zones', set: { nxt_tune: 'none', nxt_zone: 'card' }, target: 'nxt.use',
      text: 'Between tests, the fuchsia card shows numbers your sessions point to. Press <b>Use the new zones</b>.', until: S => S.nxt_zone === 'taken',
      ok: 'A test result called Your sessions is added after your last test, and your zones follow at once. <b>Changed — Undo</b> stays for the day and removes it on every device.', robot: [['act', 'nxt.use']] },
    { kind: 'try', head: 'Keep mine', set: { nxt_tune: 'none', nxt_zone: 'card' }, target: 'nxt.mine', text: 'Now press <b>Keep mine</b>.', until: S => S.nxt_mine,
      ok: 'Your zones stay as they are. The offer is hidden until your sessions show clearly more again, or for 6 weeks. It never offers lower numbers.', robot: [['act', 'nxt.mine']] },
    { kind: 'look', head: 'Run power zones, as the page shows them', shot: 'nxt-06-power',
      text: 'On the real page the gold card <b>RUN POWER ZONES</b> shows <b>250 W threshold</b> and five zones: Z1 Recovery up to 200 W, Z2 Endurance 201–220 W, Z3 Tempo, Z4 Threshold and Z5 Above threshold. Below it stay <b>Enter a test result</b> and your tests.' },
    { kind: 'look', head: 'The power pill on a run', set: { screen: 'nxt.run', nxt_tune: 'none' }, target: 'nxt.pill',
      text: 'On a run, a pill like <b>Power 201–220 W</b> stands beside the zone pill: the watts the session’s zone names.',
      hint: 'Bike power is only taken from a test, never estimated from sessions.' },
    { kind: 'look', head: 'The new block card, as it is', shot: 'nxt-07-block',
      text: 'The card has the small word <b>NEW BLOCK</b>, the block’s name <b>Build 1</b> and three parts: <b>WHAT IT IS FOR</b>, <b>WHAT WILL FEEL DIFFERENT</b> and <b>ONE THING TO WATCH</b>. The button <b>Got it</b> puts it away for good.',
      hint: 'Like the zones card, it is a note under the week card, open when it is the most important one.' },
    { kind: 'try', head: 'Put the new block away', set: { nxt_tune: 'none', nxt_block: 'card' }, target: 'nxt.got',
      text: 'On the first three days of a block a card in the season’s colour, <b>NEW BLOCK</b>, says what it is for, what will feel different and one thing to watch. Press <b>Got it</b>.', until: S => S.nxt_block === 'gone',
      ok: 'The card is put away for good, on every device. The words come from the rule book.', robot: [['act', 'nxt.got']] },
    { kind: 'try', head: 'Read the block again', set: { screen: 'nxt.run', nxt_tune: 'none' }, target: 'nxt.row', text: 'On any session’s page, press the row <b>This block: Build 1 — what it is for</b>.',
      until: S => S.nxt_read, ok: 'The same three parts, with a <b>Done</b> button. On the wide Plan page, a tap on a block’s name under the season bars opens it too.', robot: [['act', 'nxt.row']] },
    { kind: 'check', head: 'The day after Change my plan', text: 'You pressed <b>Change my plan</b> on Sunday. On Monday, the card is gone from Today. What does that mean?',
      answers: ['The changes are taken back', 'The changes stay in your plan; only the Undo on Today is gone', 'The card waits for a second answer'], right: 1,
      ok: 'Right. Undo on Today lasts for the rest of the day you pressed. The changes stay in next week’s plan, and Settings › Changes to the plan can still undo them.' },
    { kind: 'check', head: 'You took the Coach’s card', set: { nxt_coach: 'applied', nxt_tune: 'withdrawn' }, text: 'On Sunday you pressed <b>Change my plan</b> on the Coach’s card. What happens to the rules’ card <b>Next week, tuned</b>?',
      answers: ['Both changes are added on top of each other', 'It is withdrawn, with one grey line saying so', 'It waits until Tuesday'], right: 1,
      ok: 'Right. Only one offer changes next week. If you undo the Coach’s change, the rules’ card is judged again and may come back.' },
    { kind: 'check', head: 'What changes when you press?', text: 'The fuchsia card is open and you do nothing at all. What happens to your zones?',
      answers: ['They change after a week', 'Nothing: they change only when you press Use the new zones', 'They change when the next test comes'], right: 1,
      ok: 'Right. Nothing in your plan or zones changes without your own press.' },
  ],
});
