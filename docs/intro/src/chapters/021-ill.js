/* Chapter 2b — Being ill, at the top of Today (2.43 to 2.50.1). Words from IllnessStatusView, ReturnLadderCard, ReturnLadder (plain words,
   the Not well button, the next-step line, the long-away note, the race card), NotWellWords, RuleBookHealth (days away), Train249 (Easy = …), TodayView.
   2.50.1: the Not well button of the way back sits on the title row of Today, at the right.
   The plan is the invented one (Wednesday 16 September): ill since Sun 13 Sep on the coral card; on the green band ill since Mon 7 Sep,
   well since Sun 13 Sep, so 11 days away: Half and all easy and Three quarters 7 days each, the way back ends Thu 1 Oct. */
const ILL_STEPS = [['Rest', 'No training. Rest until you have felt completely well for 2 full days (48 hours).'],
  ['Two easy days', 'Train, but only easy: no hard parts, nothing long.'], ['Half and all easy', 'About half your planned time. Everything easy, no hard sessions.'],
  ['Three quarters', 'About three quarters of your planned time. One hard session mid-week.'], ['Back on your plan', 'Your normal plan again.']];
ICON['ill-therm'] = 'M10 14.2V5.5a2 2 0 0 1 4 0v8.7a4 4 0 1 1-4 0Z M12 9v6.5';
const illBars = (n, rest) => `<div class="ill-bars">${[1, 2, 3, 4, 5].map(i => `<i class="${i < n ? 'ill-f ill-d' : i === n ? (rest ? 'ill-fc' : 'ill-f') : ''}"></i>`).join('')}</div>`;
const illWay = (n, rest) => `<div class="ill-way" data-t="ill.way"><span class="ill-cap">THE WAY BACK</span>
  <p data-t="ill.intro">After an illness you come back in 5 steps, so you don’t fall ill again. You are on step ${n} of 5.</p>
  <p><b data-t="ill.today">${rest ? 'Today: no training, also not the sessions shown on this page. The app leaves your plan as it is while you rest.'
    : 'Today: the app offers a card that makes the coming days lighter. Your plan changes only when you tap Make it easier on that card.'}</b></p>
  ${ILL_STEPS.map(([t, w], i) => `<div class="ill-st ${i + 1 < n ? 'ill-dn' : i + 1 === n ? 'ill-now' : ''}"><i>${i + 1 < n ? icon('check') : i + 1}</i><div><b>${t}</b><span>${w}</span></div></div>`).join('')}</div>`;
const illSession = (tag) => `<button class="k-card ill-ses" data-act="ill.open" data-t="ill.ses"><span class="k-line">${K.sport('run')}<span class="k-col"><span class="k-sportword k-sp-run">Run</span>
  <b>Easy run + 4x20 s strides</b><span class="k-line">${K.chip('35m')}${K.chip('Z2')}${tag ? '<span class="ill-tag" data-t="ill.easy">Easy only</span>' : ''}</span></span></span></button>`;
const ILL_WELL = { 0: 'You feel well since today. Easy training starts again Sat 19 Sep.', 1: 'You feel well since yesterday. Easy training starts again Fri 18 Sep.',
  2: 'You feel well since Mon 14 Sep. Easy training starts again tomorrow.' };
const ILL_NR = 'You said today you are not right yet. Easy days go on until Fri 18 Sep. Then: Half and all easy.';
const ILL_BACK = 'You said today the illness is back. You are resting again. When it has gone, tap I feel well again. The 2 full days of rest start then.';
const ILL_TOOK = 'Taken back. You are resting. Tap I feel well again when you do.';

CHAPTER({
  id: 'ill',
  title: 'Being ill, on Today',
  icon: 'firstaid',
  needs: 'Nothing, until you are ill. Then two presses: Not well, Illness. Later one more: I feel well again, and Not well if it was too soon.',
  gives: 'Today tells you that you are resting, then which step of the way back you are on and how long it lasts. Your plan stays as it is until you press Make it easier.',
  start: () => ({ device: 'phone', part: 'today', screen: 'ill.today', sheet: null, ill_mode: 'none', ill_held: false, ill_open: false,
    ill_well: null, ill_took: false, ill_back: false, ill_nr: false, ill_race: false }),
  screens: {
    'ill.today': S => `
      <div class="ill-title"><h1 class="k-h1">Today</h1>${S.ill_mode === 'back' ? `<button class="ill-small ill-nwb" data-act="ill.nw" data-t="ill.nw">${icon('ill-therm')}Not well</button>` : ''}</div>
      ${S.ill_mode === 'rest' ? `<div class="ill-card" data-t="ill.card">
          <h2>Resting after illness</h2><span class="ill-sub">Day ${S.ill_back ? 10 : 4} · step 1 of 5</span>
          <b class="ill-words" data-t="ill.notrain">No training today.</b>
          ${S.ill_well !== null ? `<span class="ill-wl" data-t="ill.wellline">${K.done()}<b>${ILL_WELL[S.ill_well]}</b></span>`
            : '<span class="ill-words k-muted">The next step starts once you have felt well for 2 full days. Your planned sessions are skipped while you rest. They are gone for good.</span>'}
          ${S.ill_took ? `<b class="ill-words" data-t="ill.nwline">${ILL_TOOK}</b>` : ''}
          ${S.ill_back ? `<b class="ill-words" data-t="ill.nwline">${ILL_BACK}</b>` : ''}
          <div class="ill-two">${S.ill_well !== null ? `<button class="ill-soft" data-act="ill.well" data-t="ill.well">Change since when</button><button class="ill-soft ill-nwb" data-act="ill.nw" data-t="ill.nw">${icon('ill-therm')}Not well</button>`
            : '<button class="ill-main" data-act="ill.well" data-t="ill.well">I feel well again</button>'}</div>
          <button class="ill-link" data-act="ill.steps" data-t="ill.steps">${illBars(1, true)}${S.ill_open ? 'Hide the steps back' : 'Show the steps back'}</button></div>` : ''}
      ${S.ill_mode === 'back' ? `<button class="ill-band" data-act="ill.steps" data-t="ill.band"><span class="ill-top"><span><b>Back from illness · step 2 of 5</b><span class="ill-line">Two easy days · day ${S.ill_nr ? '1 of 3' : '2 of 2'}</span>
          <span class="ill-next" data-t="ill.next">${S.ill_nr ? 'Sat 19 Sep' : 'Tomorrow'} step 3 starts by itself: Half and all easy</span></span>
          <span class="ill-show" data-t="ill.show">${S.ill_open ? 'Hide steps' : 'Show steps'}</span></span>${illBars(2, false)}</button>
        ${S.ill_nr ? `<b class="ill-words" data-t="ill.nwline">${ILL_NR}</b>` : ''}
        ${S.ill_race ? `<div class="ill-race" data-t="ill.race"><b>Race day is in 8 days</b><span>Your way back ends on Thu 1 Oct, 7 days after race day.</span>
          <span>On race day the steps still say: easy only.</span><span>Whether you start is a decision for a doctor, never for this app.</span><i>Training app, not medical advice.</i></div>` : ''}` : ''}
      ${S.ill_open && S.ill_mode !== 'none' ? illWay(S.ill_mode === 'rest' ? 1 : 2, S.ill_mode === 'rest') : ''}
      ${S.ill_mode === 'rest' ? `<button class="ill-hold" data-act="ill.hold" data-t="ill.hold"><b>Planned today, skipped while you rest · 1 session</b><span>${S.ill_held ? 'Hide' : 'Show'}</span></button>
        ${S.ill_held ? illSession(false) : ''}<span class="ill-hidden" data-t="ill.hidden">The week and tomorrow are hidden while you rest.</span>`
      : `${illSession(S.ill_mode === 'back')}
        ${S.ill_mode === 'none' ? `<div class="sug-ask"><b class="k-small">How do you feel?</b><div class="sug-faces">${[['unwell', 'Not well'], ['bad', 'Bad'], ['tired', 'Tired'], ['ok', 'OK'], ['good', 'Good'], ['great', 'Great']].map(([id, w]) =>
          `<button class="sug-face sug-f-${id}" ${id === 'unwell' ? 'data-act="ill.notwell" data-t="ill.unwell"' : 'data-act="ill.note"'}>${icon('tod-' + id)}<span>${w}</span></button>`).join('')}</div></div>` : ''}
        ${S.ill_mode === 'back' ? '<span class="ill-lighter" data-t="ill.lighter">Your plan is not changed yet. A card to make these days lighter comes here on Today.</span>' : ''}
        <div class="k-card"><b>This week</b><span class="k-muted">1h 15m of 3h 40m · 5m less than planned</span>${K.bar(34)}</div>`}`,
    /* A session's page on an easy-only step: the two Easy = lines under its title. */
    'ill.session': S => `${K.back('Today', 'ill.home')}
      <span class="k-line">${K.sport('run')}<span class="k-sportword k-sp-run">Run</span></span>
      <h1 class="k-h1">Easy run + 4x20 s strides</h1>
      <span class="k-line">${K.chip('35m')}${K.chip('Z2')}<span class="ill-tag">Easy only</span></span>
      <div class="ill-means" data-t="ill.means"><b>Easy = you can speak in full sentences the whole time.</b>
        <span class="k-muted">Chest pain, a racing pulse or unusual breathlessness: stop, and tap Not well on Today.</span></div>
      <div class="k-card"><span class="k-muted k-small">The session’s own steps, Done and the rest of the page follow as usual.</span></div>`,
  },
  sheets: {
    'ill.plate': S => `<h3>Not well</h3>
      <button class="sug-row sug-red" data-act="ill.note" data-t="ill.stoprow"><b>Stop sign</b><span>Chest pain, unusual breathlessness, dizziness, a racing or uneven heartbeat. Opens the stop sign; nothing is paused until you tap its button.</span></button>
      <button class="sug-row" data-act="ill.im" data-t="ill.im"><b>Illness</b><span>A cold, fever or stomach bug. Opens the illness questions and the steps back.</span></button>
      <div class="k-foot">${K.btn('Done', 'sheet.close', { main: true })}</div>`,
    'ill.since': S => `<h3>Since when have you felt well?</h3>
      <div class="sug-sel"><button class="sug-ok" data-act="ill.since" data-arg="0" data-t="ill.sincetoday">Today</button><button class="sug-ok" data-act="ill.since" data-arg="1">Yesterday</button><button class="sug-ok" data-act="ill.since" data-arg="2">2 days ago</button></div>
      <div class="k-foot">${K.btn('Cancel', 'sheet.close')}</div>`,
    /* "What is it?" — the answers depend on the step: on the rest card after I feel well again, or on a later step. */
    'ill.what': S => `<h3>What is it?</h3>
      <div class="k-col ill-what"><button class="sug-row" data-act="ill.isback" data-t="ill.isback"><b>The illness is back</b></button>${S.ill_mode === 'rest'
        ? '<button class="sug-row" data-act="ill.early" data-t="ill.early"><b>I said it too early</b></button>'
        : '<button class="sug-row" data-act="ill.notyet" data-t="ill.notyet"><b>Just not right yet</b></button>'}</div>
      <div class="k-foot">${K.btn('Cancel', 'sheet.close')}</div>`,
  },
  actions: {
    'ill.notwell'(arg, S) { S.sheet = 'ill.plate'; },
    'ill.im'(arg, S) { S.sheet = null; S.ill_mode = 'rest'; },
    'ill.well'(arg, S) { S.sheet = 'ill.since'; },
    'ill.since'(arg, S) { S.sheet = null; S.ill_well = Number(arg); S.ill_took = false; S.ill_back = false; },
    'ill.nw'(arg, S) { S.sheet = 'ill.what'; },
    'ill.early'(arg, S) { S.sheet = null; S.ill_well = null; S.ill_took = true; },
    'ill.notyet'(arg, S) { S.sheet = null; S.ill_nr = true; },
    'ill.isback'(arg, S) { S.sheet = null; S.ill_mode = 'rest'; S.ill_well = null; S.ill_took = false; S.ill_back = true; S.ill_nr = false; S.ill_race = false; },
    'ill.hold'(arg, S) { S.ill_held = !S.ill_held; },
    'ill.steps'(arg, S) { S.ill_open = !S.ill_open; },
    'ill.open'(arg, S) { if (S.ill_mode === 'back') S.screen = 'ill.session'; else toast('The session page has its own chapter.'); },
    'ill.home'(arg, S) { S.screen = 'ill.today'; },
    'ill.note'() { toast('That has its own chapter.'); },
  },
  steps: [
    { kind: 'look', head: 'Saying you are ill', shot: 'tod-01-morning',
      text: 'Today shows clearly when you are ill and when you are coming back. It starts at the top: in the white card <b>How do you feel?</b>, the first face on the left is <b>Not well</b>.',
      hint: 'This first picture is real; you practise the rest on the pretend iPhone. The questions after Illness are in the chapter before.', real: 'Today, top' },
    { kind: 'try', head: 'Not well, then Illness', target: S => S.sheet === 'ill.plate' ? 'ill.im' : 'ill.unwell',
      text: 'Press <b>Not well</b>. On the page <b>Not well</b> press <b>Illness</b>; <b>Stop sign</b>, in red, is the other row. A cold or a stomach bug does not need the Stop sign.',
      until: S => S.ill_mode === 'rest', ok: 'The top of Today changes: the faces give way to a coral card. You are resting.',
      robot: [['act', 'ill.notwell'], ['act', 'ill.im']], real: 'Today › How do you feel? › Not well › Illness' },
    { kind: 'look', head: 'The coral card: Resting after illness', set: { ill_mode: 'rest' }, target: 'ill.card',
      text: 'It says <b>Resting after illness</b>, the day of the illness and <b>step 1 of 5</b>. In bold: <b>No training today.</b> Then: your planned sessions are skipped while you rest, and they are gone for good. Small bars below stand for the steps of the way back.',
      hint: 'Coral means one thing: you are resting. It is not the red of the Stop sign. The Today tab carries a small coral Rest meanwhile; on the way back a green mark with your step.' },
    { kind: 'try', head: 'Today’s skipped sessions', set: { ill_mode: 'rest' }, target: 'ill.hold',
      text: 'Today’s sessions are folded into <b>Planned today, skipped while you rest</b>. The week and tomorrow are hidden, with one line saying so. Press the row.',
      until: S => S.ill_held, ok: 'The session shows. <b>Hide</b> folds it again. Nothing is moved, and a rest day of an illness is never counted as less than planned.',
      robot: [['act', 'ill.hold']], real: 'Today › Planned today, skipped while you rest › Show' },
    { kind: 'try', head: 'I feel well again', set: { ill_mode: 'rest' }, target: S => S.sheet === 'ill.since' ? 'ill.sincetoday' : 'ill.well',
      text: 'Press <b>I feel well again</b>. The app asks <b>Since when have you felt well?</b> with Today, Yesterday and 2 days ago. Choose <b>Today</b>.',
      until: S => S.ill_well !== null, ok: 'A green tick line says <b>You feel well since today. Easy training starts again Sat 19 Sep.</b> The button now reads <b>Change since when</b>, and beside it <b>Not well</b>.',
      robot: [['act', 'ill.well'], ['act', 'ill.since', '0']], real: 'Today › I feel well again',
      hint: 'The coral card stays until you have felt well for 2 full days. Then step 2 starts and the card gives way to a green band.' },
    { kind: 'try', head: 'Said it too early', set: { ill_mode: 'rest', ill_well: 0 }, target: S => S.sheet === 'ill.what' ? 'ill.early' : 'ill.nw',
      text: 'Felt well too soon? Press <b>Not well</b>, the button with the thermometer. It asks <b>What is it?</b> On the coral card the answers are <b>The illness is back</b> and <b>I said it too early</b>. Press <b>I said it too early</b>.',
      until: S => S.ill_took, ok: 'Your tap is taken back. The card says <b>Taken back. You are resting. Tap I feel well again when you do.</b>',
      robot: [['act', 'ill.nw'], ['act', 'ill.early']], real: 'Today › Not well',
      hint: 'On the resting card Not well shows only after you have said you feel well. Every answer is only ever more careful.' },
    { kind: 'look', head: 'The green band: step 2 of 5', shot: 'sug-05-ladder',
      text: 'At the top of Today: <b>Back from illness · step 2 of 5</b>, then the step and its day, <b>Two easy days · day 1 of 2</b>, a small line <b>Fri 18 Sep step 3 starts by itself: Half and all easy</b> and five bars. The small button <b>Not well</b> sits on the title row, at the right of Today. Today’s run carries the chip <b>Easy only</b>.',
      hint: 'Green means one thing here: you are on the way back. Nothing to tap for the next step: it moves on by the date. If an easy session went hard, the band says so gently.' },
    { kind: 'try', head: 'Show the steps', set: { ill_mode: 'back' }, target: 'ill.band',
      text: 'Press the band, or <b>Show steps</b>.', until: S => S.ill_open, ok: 'The card <b>THE WAY BACK</b> opens right under the band. <b>Hide steps</b> closes it.',
      robot: [['act', 'ill.steps']], real: 'Today › Back from illness › Show steps' },
    { kind: 'look', head: 'The way back card', set: { ill_mode: 'back', ill_open: true }, target: 'ill.today',
      text: 'First a plain line: “After an illness you come back in 5 steps …”. Then a bold line starting <b>Today:</b>. Then the steps: Rest, Two easy days, <b>Half and all easy</b>, <b>Three quarters</b>, Back on your plan. A finished step carries a tick, the step you are on is filled.',
      hint: 'The green tick still means done. In the real app each step has its dates on the right.' },
    { kind: 'look', head: 'How long the way back lasts', set: { ill_mode: 'back', ill_open: true }, target: 'ill.way',
      text: 'Since 2.49 it follows your days away, from the first ill day to the day training starts again. <b>Half and all easy</b> and <b>Three quarters</b> each last half the days away: at least 7, at most 21. Then 7 days Back on your plan. Away under 7 days: neither step.',
      hint: 'Here you were away 11 days: 7 days for each step. 20 days away gives 10 and 10. Rest and the two easy days stay as they were. A new illness during the way back, or within 7 days after it, counts from the first ill day and is one way back.' },
    { kind: 'look', head: 'Away a long time', shot: 'ill-01-long',
      text: 'Here you were away 26 days, so <b>Half and all easy</b> lasts 13 days: the band says <b>day 3 of 13</b>. From 21 days away an orange note follows: the later weeks of your plan may be too much; make a new plan before Fri 9 Oct in Settings, Your plan, Make a new plan.',
      hint: 'The small button <b>Not well</b> is on the title row, at the right of Today.' },
    { kind: 'try', head: 'Just not right yet', set: { ill_mode: 'back' }, target: S => S.sheet === 'ill.what' ? 'ill.notyet' : 'ill.nw',
      text: 'On the way back, press <b>Not well</b> on the title row. Here the answers are <b>The illness is back</b> and <b>Just not right yet</b>. Press <b>Just not right yet</b>.',
      until: S => S.ill_nr, ok: 'The step is 3 days more careful. The band reads day 1 of 3 and the line under it says <b>You said today you are not right yet. Easy days go on until Fri 18 Sep. Then: Half and all easy.</b>',
      robot: [['act', 'ill.nw'], ['act', 'ill.notyet']], real: 'Today › Not well (title row)',
      hint: 'Once a day. On Half and all easy it adds 3 days; on a later step you go a step back for 3 days. The old button Still not right is gone.' },
    { kind: 'look', head: 'Not right yet, on the real page', shot: 'ill-02-notright',
      text: 'After <b>Just not right yet</b>, the line under the band says: <b>You said today you are not right yet. 3 days of half the minutes and all easy again, until Fri 18 Sep. Then Three quarters goes on until Wed 23 Sep.</b> The band is back on <b>Half and all easy · day 1 of 3</b>.',
      hint: 'Once a day at most.' },
    { kind: 'look', head: 'The illness is back', shot: 'ill-03-relapse',
      text: '<b>The illness is back</b> makes you ill again from today, the same illness. The coral card <b>Resting after illness</b> returns, with <b>You said today the illness is back. You are resting again. When it has gone, tap I feel well again. The 2 full days of rest start then.</b>',
      hint: 'With a cold the button reads The cold is back. I feel well again cannot then pick a day before that tap. Today’s session sits in the dashed row, skipped while you rest.' },
    { kind: 'look', head: 'Ill close to the race', shot: 'ill-04-race',
      text: 'When race day is within 10 days, a calm card comes on Today: <b>Race day is in 8 days</b>, when your way back ends against race day, what the steps say on race day, and always <b>Whether you start is a decision for a doctor, never for this app.</b>',
      hint: 'It changes nothing and has no button. While you are still ill it says the last day is not known yet; with the Stop sign on, that all training is paused.' },
    { kind: 'try', head: 'What easy means', set: { ill_mode: 'back' }, target: S => S.screen === 'ill.session' ? 'ill.means' : 'ill.ses',
      text: 'On Two easy days, a cold and Half and all easy, each session carries a green <b>Easy only</b> tag. Press the run to open its page.',
      until: S => S.screen === 'ill.session', ok: 'Under the title: <b>Easy = you can speak in full sentences the whole time.</b> and <b>Chest pain, a racing pulse or unusual breathlessness: stop, and tap Not well on Today.</b>',
      robot: [['act', 'ill.open']], real: 'Today › a session on an easy-only step',
      hint: 'A swim says calm breathing, and you could chat at every wall; strength says light weights. Only on sessions to do, until the step ends.' },
    { kind: 'look', head: 'Back on your plan, and how it went', set: { ill_mode: 'back' }, target: 'ill.band',
      text: 'The day after the last step, the band turns into a small green note, <b>Back on your plan</b>, for one day. <b>See how it went ›</b> opens <b>Your way back</b>: Ill since, Days away from training, Easy sessions trained and more, each figure beside its name.',
      hint: 'Afterwards Progress has a row Your way back (or Your ways back · 2, newest first). Reminders come back when the way back ends. Pretend screen: the note is not drawn here.' },
    { kind: 'check', head: 'Does saying you are ill change the plan?', text: 'You press Illness and leave Today as it is. What happens to your plan?',
      answers: ['The app lightens the next days by itself', 'Nothing. Only a card you accept with Make it easier changes it', 'The app moves today’s sessions to later'], right: 1,
      ok: 'Right. While you rest the sessions are skipped and gone for good, but the plan itself stays. In the later steps a card offers lighter days, and the plan changes only when you press Make it easier.' },
    { kind: 'check', head: 'A longer illness', text: 'You were away 20 days. How long does Half and all easy last?',
      answers: ['Always 7 days', '10 days, and Three quarters 10 days too', 'It is left out'], right: 1,
      ok: 'Right. Each of the two steps lasts half the days away, at least 7 and at most 21. Under 7 days away both are left out.' },
  ],
});
