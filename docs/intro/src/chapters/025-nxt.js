/* Chapter 2b — Coaching cards on Today (2.18). Sources: NextWeekTunedCard.swift (NEXT WEEK, TUNED, Take it, Keep my plan, Changed — Undo,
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
      <div class="nxt-two"><button class="nxt-eq nxt-ci" data-act="nxt.take" data-t="nxt.take">Take it</button><button class="nxt-eq nxt-ci" data-act="nxt.keep" data-t="nxt.keep">Keep my plan</button></div>
      <span class="nxt-small">Training suggestion — not medical advice.</span></div></div>`;
  if (S.nxt_tune === 'taken') return `<div class="nxt-tile nxt-ti" data-t="nxt.tchanged"><span class="nxt-cap2" style="color:#4F46E5">Next week, tuned</span>
    <span class="k-line"><b>Changed —</b><button class="nxt-undo nxt-ci" data-act="nxt.undo" data-t="nxt.undo">Undo</button></span>${NXT_LINES.map(l => `<span class="nxt-grey">${esc(l)}</span>`).join('')}</div>`;
  if (S.nxt_tune === 'stays') return `<span class="nxt-grey" data-t="nxt.stays">Next week stays as planned</span>`;
  return '';
};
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
const nxtBlockLines = () => NXT_BLOCK.map(([h, t]) => `<div class="nxt-tile nxt-tb"><span class="nxt-wh" style="color:var(--i-today)">${h}</span><span>${esc(t)}</span></div>`).join('');
CHAPTER({
  id: 'nxt',
  title: 'Coaching cards on Today',
  icon: 'growth',
  needs: 'Nothing, but a few weeks of logged sessions. The cards look at what you logged, how your mornings felt and, with a Garmin key, your load.',
  gives: 'You know the four cards that offer a change, what each does when you press, and how to take every change back. Nothing changes in your plan until you press.',
  start: () => ({ device: 'phone', part: 'today', screen: 'nxt.today', nxt_tune: 'card', nxt_zone: 'none', nxt_block: 'none', nxt_read: false, nxt_mine: false }),
  screens: {
    'nxt.today': S => `<h1 class="k-h1">Today</h1><span class="k-muted k-small">Sunday 20 September</span>${nxtSunday()}${nxtTune(S)}${nxtZone(S)}${nxtBlockCard(S)}`,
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
    'nxt.take'(a, S) { S.nxt_tune = 'taken'; },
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
    { kind: 'look', head: 'Cards that offer a change', shot: 'nxt-01-tuned',
      text: 'Today, scrolled down: under the day’s run the indigo card <b>NEXT WEEK, TUNED</b> offers three changes. Since 2.18 up to four coaching cards can join Today: this one, <b>ZONES FROM YOUR SESSIONS</b> in fuchsia, a gold <b>RUN POWER ZONES</b> card and a <b>NEW BLOCK</b> card. Each one offers; your plan changes only when you press.',
      hint: 'The colour only tells the cards apart.', real: 'Today' },
    { kind: 'look', head: 'Next week, tuned', target: 'nxt.tcard',
      text: 'From Sunday, once Sunday’s sessions are logged or missed (or from 17:00), and through Monday until you answer, this indigo card sits under the Sunday card. It names up to three changes to next week, and a <b>Why:</b> line.',
      hint: 'It looks at sessions that felt hard, mornings you answered Bad or Tired, and Garmin’s load of 7 days against 28. It never reads sleep.', real: 'Today' },
    { kind: 'try', head: 'Take it', target: 'nxt.take', text: 'Press <b>Take it</b>.', until: S => S.nxt_tune === 'taken',
      ok: 'All three changes are written to next week in one save. The card turns into <b>Changed —</b> with an <b>Undo</b>.', robot: [['act', 'nxt.take']] },
    { kind: 'try', head: 'Undo takes everything back', set: { nxt_tune: 'taken' }, target: 'nxt.undo', text: 'Press <b>Undo</b>.', until: S => S.nxt_tune === 'card',
      ok: 'One Undo takes back all three changes at once, and the card is open again. Undo stays for the rest of that day only.', robot: [['act', 'nxt.undo']] },
    { kind: 'try', head: 'Keep my plan', target: 'nxt.keep', text: 'Press <b>Keep my plan</b>.', until: S => S.nxt_tune === 'kept',
      ok: 'The card is put away and nothing in your plan has changed. Both buttons are the same size: neither is the one you are meant to press.', robot: [['act', 'nxt.keep']] },
    { kind: 'look', head: 'After Take it: Changed, with Undo', shot: 'nxt-02-tuned-changed',
      text: 'After <b>Take it</b> the card shrinks to <b>Changed —</b> with a small <b>Undo</b> and the three lines that were written: Tue run 60 → 50 min, Wed bike → easy, Thu run 40 → 35 min. The two buttons are gone.' },
    { kind: 'look', head: 'When nothing needs changing', shot: 'nxt-03-stays',
      text: 'When your week went as planned there is no card, only one grey line: <b>Next week stays as planned</b>. Now and then the rule even lets the long ride and the long run grow by 10 percent.' },
    { kind: 'look', head: 'When nothing needs changing (words)', set: { nxt_tune: 'stays' }, target: 'nxt.stays',
      text: 'When your week went as planned there is no card, only one grey line under the Sunday card: <b>Next week stays as planned</b>. Now and then the rule even lets the long ride and the long run grow by 10 percent.' },
    { kind: 'look', head: 'When there is no card at all', set: { nxt_tune: 'none' },
      text: 'No card in a pause, in an illness step or in race week. It never touches tests, simulations, the race, or anything done, missed or past, and it never moves a day. Cuts come in steps of 5 minutes.',
      hint: 'The plan is yours: this only offers.' },
    { kind: 'look', head: 'Zones from your sessions', shot: 'nxt-04-zones-card',
      text: 'The fuchsia card says <b>Your sessions point to stronger zones</b>. Under it a tile for each number that moved: <b>THRESHOLD PULSE</b> 156 → 160 bpm, <b>RUN POWER</b> none yet → 258 W, <b>SWIM PACE</b> 1:54 → 1:51 per 100 m, each with the sessions it comes from. Two outlined buttons: <b>Use the new zones</b> and <b>Keep mine</b>.' },
    { kind: 'look', head: 'After Use the new zones', shot: 'nxt-05-zones-changed',
      text: 'After <b>Use the new zones</b> the card says <b>Changed —</b> with <b>Undo</b> and the new numbers: Threshold pulse 160 → 164 bpm, Run power none yet → 258 W.' },
    { kind: 'try', head: 'Use the new zones', set: { nxt_tune: 'none', nxt_zone: 'card' }, target: 'nxt.use',
      text: 'Between tests, the fuchsia card shows numbers your sessions point to. Press <b>Use the new zones</b>.', until: S => S.nxt_zone === 'taken',
      ok: 'A test result called Your sessions is added after your last test, and your zones follow at once. <b>Changed — Undo</b> stays for the day and removes it on every device.', robot: [['act', 'nxt.use']] },
    { kind: 'try', head: 'Keep mine', set: { nxt_tune: 'none', nxt_zone: 'card' }, target: 'nxt.mine', text: 'Now press <b>Keep mine</b>.', until: S => S.nxt_mine,
      ok: 'Your zones stay as they are. The offer is hidden until your sessions show clearly more again, or for 6 weeks. It never offers lower numbers.', robot: [['act', 'nxt.mine']] },
    { kind: 'look', head: 'Your zones, and run power', set: { part: 'settings', screen: 'nxt.yz', nxt_tune: 'none', nxt_zone: 'card' }, target: 'nxt.power',
      text: 'The same fuchsia card stands at the top of Settings › Your zones. Below it, once a run power is known, the gold <b>RUN POWER ZONES</b> card lists five zones as watts, here from a threshold of 250 W.',
      real: 'Settings › Your zones' },
    { kind: 'look', head: 'Run power zones, as the page shows them', shot: 'nxt-06-power',
      text: 'On the real page the gold card <b>RUN POWER ZONES</b> shows <b>250 W threshold</b> and five zones: Z1 Recovery up to 200 W, Z2 Endurance 201–220 W, Z3 Tempo, Z4 Threshold and Z5 Above threshold. Below it stay <b>Enter a test result</b> and your tests.' },
    { kind: 'look', head: 'The power pill on a run', set: { screen: 'nxt.run', nxt_tune: 'none' }, target: 'nxt.pill',
      text: 'On a run, a pill like <b>Power 201–220 W</b> stands beside the zone pill: the watts the session’s zone names.',
      hint: 'Bike power is only taken from a test, never estimated from sessions.' },
    { kind: 'look', head: 'The new block card, as it is', shot: 'nxt-07-block',
      text: 'The card has the small word <b>NEW BLOCK</b>, the block’s name <b>Build 1</b> and three parts: <b>WHAT IT IS FOR</b>, <b>WHAT WILL FEEL DIFFERENT</b> and <b>ONE THING TO WATCH</b>. The button <b>Got it</b> puts it away for good.' },
    { kind: 'try', head: 'Put the new block away', set: { nxt_tune: 'none', nxt_block: 'card' }, target: 'nxt.got',
      text: 'On the first three days of a block a card in the season’s colour, <b>NEW BLOCK</b>, says what it is for, what will feel different and one thing to watch. Press <b>Got it</b>.', until: S => S.nxt_block === 'gone',
      ok: 'The card is put away for good, on every device. The words come from the rule book.', robot: [['act', 'nxt.got']] },
    { kind: 'try', head: 'Read the block again', set: { screen: 'nxt.run', nxt_tune: 'none' }, target: 'nxt.row', text: 'On any session’s page, press the row <b>This block: Build 1 — what it is for</b>.',
      until: S => S.nxt_read, ok: 'The same three parts, with a <b>Done</b> button. On the wide Plan page, a tap on a block’s name under the season bars opens it too.', robot: [['act', 'nxt.row']] },
    { kind: 'check', head: 'The day after Take it', text: 'You pressed <b>Take it</b> on Sunday. On Monday, the card is gone from Today. What does that mean?',
      answers: ['The changes are taken back', 'The changes stay in your plan; only the Undo on Today is gone', 'The card waits for a second answer'], right: 1,
      ok: 'Right. Undo on Today lasts for the rest of the day you pressed. The changes stay in next week’s plan.' },
    { kind: 'check', head: 'What changes when you press?', text: 'The fuchsia card is open and you do nothing at all. What happens to your zones?',
      answers: ['They change after a week', 'Nothing: they change only when you press Use the new zones', 'They change when the next test comes'], right: 1,
      ok: 'Right. Nothing in your plan or zones changes without your own press.' },
  ],
});
