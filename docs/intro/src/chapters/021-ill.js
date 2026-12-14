/* Chapter 2b — Being ill, at the top of Today (2.43, 2.44, 2.45, 2.46, 2.47, 2.48). Words from IllnessStatusView, ReturnLadderCard, ReturnLadder (plain words),
   TodayView. Pretend screens only: there are no real pictures of this yet. The plan is the invented one (Wednesday 16 September). */
const ILL_STEPS = [['Rest', 'No training. Rest until you have felt completely well for 2 full days (48 hours).'],
  ['Two easy days', 'Train, but only easy: no hard parts, nothing long.'], ['Week 1 back', 'About half your planned time. Everything easy, no hard sessions.'],
  ['Week 2 back', 'About three quarters of your planned time. One harder session mid-week.'], ['Back on your plan', 'Your normal plan again.']];
const illBars = (n, rest) => `<div class="ill-bars">${[1, 2, 3, 4, 5].map(i => `<i class="${i < n ? 'ill-f ill-d' : i === n ? (rest ? 'ill-fc' : 'ill-f') : ''}"></i>`).join('')}</div>`;
const illWay = (n, rest) => `<div class="ill-way" data-t="ill.way"><span class="ill-cap">THE WAY BACK</span>
  <p data-t="ill.intro">After an illness you come back in 5 steps, so you don’t fall ill again. You are on step ${n} of 5.</p>
  <p><b data-t="ill.today">${rest ? 'Today: no training, also not the sessions shown on this page. The app leaves your plan as it is while you rest.'
    : 'Today: the app offers a card that makes the coming days lighter. Your plan changes only when you tap Take it on that card.'}</b></p>
  ${ILL_STEPS.map(([t, w], i) => `<div class="ill-st ${i + 1 < n ? 'ill-dn' : i + 1 === n ? 'ill-now' : ''}"><i>${i + 1 < n ? icon('check') : i + 1}</i><div><b>${t}</b><span>${w}</span></div></div>`).join('')}</div>`;
const illSession = (tag) => `<div class="k-card"><span class="k-line">${K.sport('run')}<span class="k-col"><span class="k-sportword k-sp-run">Run</span>
  <b>Easy run + 4x20 s strides</b><span class="k-line">${K.chip('35m')}${K.chip('Z2')}${tag ? '<span class="ill-tag" data-t="ill.easy">Easy only</span>' : ''}</span></span></span></div>`;

CHAPTER({
  id: 'ill',
  title: 'Being ill, on Today',
  icon: 'firstaid',
  needs: 'Nothing, until you are ill. Then two presses: Unwell, I’m ill. Later one more: I feel well again.',
  gives: 'Today tells you at the top that you are resting, and then which step of the way back you are on. Your plan stays as it is until you press Take it.',
  start: () => ({ device: 'phone', part: 'today', screen: 'ill.today', sheet: null, ill_mode: 'none', ill_held: false, ill_open: false, ill_since: null }),
  screens: {
    'ill.today': S => `
      <h1 class="k-h1">Today</h1>
      ${S.ill_mode === 'none' ? `<div class="sug-ask"><b class="k-small">How do you feel?</b><div class="sug-faces">${[['unwell', 'Unwell'], ['bad', 'Bad'], ['tired', 'Tired'], ['ok', 'OK'], ['good', 'Good'], ['great', 'Great']].map(([id]) =>
        `<button class="sug-face sug-f-${id}" ${id === 'unwell' ? 'data-act="ill.notwell" data-t="ill.unwell"' : 'data-act="ill.note"'}>${icon('tod-' + id)}</button>`).join('')}</div></div>` : ''}
      ${S.ill_mode === 'rest' ? `<div class="ill-card" data-t="ill.card">
          <h2>Resting after illness</h2><span class="ill-sub">Day 4 · step 1 of 5</span>
          <b class="ill-words" data-t="ill.notrain">No training today.</b>
          <span class="ill-words k-muted">The next step starts once you have felt well for 2 full days. Your planned sessions wait below.</span>
          <button class="ill-main" data-act="ill.well" data-t="ill.well">I feel well again</button>
          <button class="ill-link" data-act="ill.steps" data-t="ill.steps">${illBars(1, true)}${S.ill_open ? 'Hide the steps back' : 'Show the steps back'}</button></div>` : ''}
      ${S.ill_mode === 'back' ? `<button class="ill-band" data-act="ill.steps" data-t="ill.band"><span class="ill-top"><span><b>Back from illness · step 2 of 5</b><span class="ill-line">Two easy days · day 1 of 2</span></span>
          <span class="ill-show" data-t="ill.show">${S.ill_open ? 'Hide steps' : 'Show steps'}</span></span>${illBars(2, false)}</button>` : ''}
      ${S.ill_open && S.ill_mode !== 'none' ? illWay(S.ill_mode === 'rest' ? 1 : 2, S.ill_mode === 'rest') : ''}
      ${S.ill_mode === 'rest' ? `<button class="ill-hold" data-act="ill.hold" data-t="ill.hold"><b>Planned today, on hold · 1 session</b><span>${S.ill_held ? 'Hide' : 'Show'}</span></button>
        ${S.ill_held ? illSession(false) : ''}<span class="ill-hidden" data-t="ill.hidden">The week and tomorrow are hidden while you rest.</span>`
      : S.ill_mode === 'back' ? `<span class="ill-lighter">A lighter time while you come back from the illness.</span>${illSession(true)}
        <div class="k-card"><b>This week</b><span class="k-muted">1h 16m of 3h 40m</span>${K.bar(35)}</div>`
      : `${illSession(false)}<div class="k-card"><b>This week</b><span class="k-muted">1h 16m of 3h 40m</span>${K.bar(35)}</div>`}`,
    'ill.marks': S => `<h1 class="k-h1">Today</h1>
      <div class="ill-marks"><span data-t="ill.mrest">Today<span class="ill-mk ill-r">Rest</span></span><span data-t="ill.mback">Today<span class="ill-mk ill-g">2/5</span></span></div>
      <span class="k-muted k-small">Left: while you rest. Right: step 2 of 5 on the way back. The mark shows on the Today tab, from any page.</span>`,
  },
  sheets: {
    'ill.plate': S => `<h3>Not well?</h3>
      <button class="sug-row" data-act="ill.note" data-t="ill.stoprow"><b>Stop sign</b><span>Chest pain, unusual breathlessness, dizziness, a racing or uneven heartbeat. Opens the stop sign and pauses suggestions.</span></button>
      <button class="sug-row" data-act="ill.im" data-t="ill.im"><b>I’m ill</b><span>A cold, fever or stomach bug. Opens the illness questions and the steps back.</span></button>
      <div class="k-foot">${K.btn('Done', 'sheet.close', { main: true })}</div>`,
    'ill.since': S => `<h3>Since when have you felt well?</h3>
      <div class="sug-sel"><button class="sug-ok" data-act="ill.since" data-arg="0">Today</button><button class="sug-ok" data-act="ill.since" data-arg="1">Yesterday</button><button class="sug-ok" data-act="ill.since" data-arg="2" data-t="ill.two">2 days ago</button></div>
      <div class="k-foot">${K.btn('Cancel', 'sheet.close')}</div>`,
  },
  actions: {
    'ill.notwell'(arg, S) { S.sheet = 'ill.plate'; },
    'ill.im'(arg, S) { S.sheet = null; S.ill_mode = 'rest'; },
    'ill.well'(arg, S) { S.sheet = 'ill.since'; },
    'ill.since'(arg, S) { S.ill_since = arg; S.sheet = null; if (arg === '2') S.ill_mode = 'back'; else toast('Saved. The next step starts once you have felt well for 2 full days.'); },
    'ill.hold'(arg, S) { S.ill_held = !S.ill_held; },
    'ill.steps'(arg, S) { S.ill_open = !S.ill_open; },
    'ill.note'() { toast('That has its own chapter.'); },
  },
  steps: [
    { kind: 'look', head: 'Saying you are ill', shot: 'tod-01-morning',
      text: 'Since 2.43 and 2.44 Today shows clearly when you are ill and when you are coming back. It starts at the top: in the white card <b>How do you feel?</b>, the first face on the left is <b>Unwell</b>.',
      hint: 'This first picture is real. The other steps are text-only, with no real pictures of this yet: there are no real pictures of this yet, so you practise on the pretend iPhone. The questions after I’m ill are in the chapter before.', real: 'Today, top' },
    { kind: 'try', head: 'Unwell, then I’m ill', target: S => S.sheet === 'ill.plate' ? 'ill.im' : 'ill.unwell',
      text: 'Press <b>Unwell</b>. On <b>Not well?</b> press <b>I’m ill</b>. A cold or a stomach bug does not need the Stop sign.',
      until: S => S.ill_mode === 'rest', ok: 'The top of Today changes: the faces give way to a coral card. You are resting.',
      robot: [['act', 'ill.notwell'], ['act', 'ill.im']], real: 'Today › How do you feel? › Unwell › I’m ill' },
    { kind: 'look', head: 'The coral card: Resting after illness', set: { ill_mode: 'rest' }, target: 'ill.card',
      text: 'It says <b>Resting after illness</b>, the day of the illness and <b>step 1 of 5</b>. In bold: <b>No training today.</b> Below sit five small bars, one for each step of the way back.',
      hint: 'Coral means one thing: you are resting. It is not the red of the Stop sign.' },
    { kind: 'look', head: 'Today’s sessions wait, the rest is hidden', set: { ill_mode: 'rest' }, target: 'ill.hold',
      text: 'Today’s sessions are folded into <b>Planned today, on hold</b>. The week, Behind you, Week so far and Tomorrow are hidden, with one line saying so.',
      hint: 'Nothing is deleted or moved. The plan stays as it is.' },
    { kind: 'try', head: 'Open the sessions on hold', set: { ill_mode: 'rest' }, target: 'ill.hold',
      text: 'Press <b>Planned today, on hold</b>.', until: S => S.ill_held, ok: 'The session shows. <b>Hide</b> folds it again.',
      robot: [['act', 'ill.hold']], real: 'Today › Planned today, on hold › Show' },
    { kind: 'try', head: 'I feel well again', set: { ill_mode: 'rest' }, target: S => S.sheet === 'ill.since' ? 'ill.two' : 'ill.well',
      text: 'Press <b>I feel well again</b>. The app asks <b>Since when have you felt well?</b> with Today, Yesterday and 2 days ago. Choose <b>2 days ago</b>.',
      until: S => S.ill_mode === 'back', ok: 'The next steps get their dates. Step 2 starts once you have felt well for 2 full days, so the coral card gives way to a green band. Had you chosen <b>Today</b>, the coral card would stay, with a green tick line: <b>You feel well since today. Easy training starts again</b> and the day; the button then reads <b>Change since when</b>.',
      robot: [['act', 'ill.well'], ['act', 'ill.since', '2']], real: 'Today › I feel well again',
      hint: 'Before 2.44 you went through Unwell, I’m ill and Symptom-free since. Now it is one button.' },
    { kind: 'look', head: 'The green band: step 2 of 5', set: { ill_mode: 'back' }, target: 'ill.band',
      text: 'The band says <b>Back from illness · step 2 of 5</b>, then the step and its day, for example <b>Two easy days · day 1 of 2</b>. A line says <b>A lighter time while you come back from the illness.</b>',
      hint: 'Green means one thing here: you are on the way back.' },
    { kind: 'try', head: 'Show the steps', set: { ill_mode: 'back' }, target: 'ill.band',
      text: 'Press the band, or <b>Show steps</b>.', until: S => S.ill_open, ok: 'The card <b>THE WAY BACK</b> opens right under the band. <b>Hide steps</b> closes it.',
      robot: [['act', 'ill.steps']], real: 'Today › Back from illness › Show steps' },
    { kind: 'look', head: 'The way back card', set: { ill_mode: 'back', ill_open: true }, target: 'ill.today',
      text: 'First, one plain line: “After an illness you come back in 5 steps …”. Then a bold line starting <b>Today:</b> that says what this means for today. Then the five steps, numbered 1 to 5. A finished step carries a tick, the step you are on is filled, a step to come has its number in a ring.',
      hint: 'The green tick still means done. The five steps have their dates on the right.' },
    { kind: 'look', head: 'A picture for the step', set: { ill_mode: 'back' }, target: 'ill.band',
      text: 'Since 2.45 the coral card and the green band each carry a small picture of your step at the left: a moon for Rest, a walker for Two easy days, breathing for a cold, a runner for Week 1 back, rising bars for Week 2 back and the plan for Back on your plan.',
      hint: 'They are the same pictures as on the way back list. You see the step at a glance. Pretend screen: the picture is not drawn here.' },
    { kind: 'look', head: 'Back on your plan, for one day', set: { ill_mode: 'back' }, target: 'ill.band',
      text: 'The day after the last step, the green band turns into a small green note: the plan picture, in bold <b>Back on your plan</b>, and <b>Your way back after illness is done. Train as your plan says.</b> It goes away by itself the next day. Since 2.46 it can be tapped: a small line says <b>See how it went ›</b>.',
      hint: 'The Today tab carries no mark that day. Pretend screen: the note is not drawn here.' },
    { kind: 'look', head: 'Your way back, in figures', set: { ill_mode: 'back' }, target: 'ill.band',
      text: 'A tap on the note opens a short page, <b>Your way back</b>, with <b>Done</b> (Escape on the Mac). Only figures, each with its name: <b>Ill since</b>, <b>Back on your plan</b>, <b>Days away from training</b>, <b>Easy sessions trained</b>, <b>Sessions trained on the way back</b> and <b>Days the way back took</b>.',
      hint: 'Only sessions that are done count. Pretend screen: the page is not drawn here.' },
    { kind: 'look', head: 'A gentle note, and the page again', set: { ill_mode: 'back' }, target: 'ill.band',
      text: 'Since 2.47, if an easy session on the easy-only steps was rated effort 7 or more, <b>Your way back</b> adds one orange-ish line, for example <b>On Mon 2 Nov an easy session went hard (effort 7 or more). Next time, keep it gentle on the easy steps.</b> After the way back, <b>Progress</b> shows a row <b>Your way back</b> that opens the same page again.',
      hint: 'A hint, not an alarm. Pretend screen: the page is not drawn here.' },
    { kind: 'look', head: 'A gentle note on Today, and every way back', set: { ill_mode: 'back' }, target: 'ill.band',
      text: 'Since 2.48 the green band itself says it: <b>Yesterday an easy session went hard (effort 8). Keep the next ones gentle: easy only on this step.</b> After more than one illness, <b>Progress</b> shows <b>Your ways back · 2</b> and opens a list, newest first. On a done session, <b>Not done after all</b> asks <b>Take this session back to not done?</b> and removes its time, distance, effort and heart rate; your note stays. With a cold, Today says <b>You have a cold</b> and has <b>The cold is gone</b>.',
      hint: 'A hint, not an alarm. Pretend screen: these are not drawn here.' },
    { kind: 'look', head: 'Easy only', set: { ill_mode: 'back' }, target: 'ill.easy',
      text: 'During <b>Two easy days</b>, the cold step and <b>Week 1 back</b>, each of today’s session cards carries a small green <b>Easy only</b> tag. It says how to do the session, not that it changed.',
      hint: 'In Week 2 back and Back on your plan the tag is gone.' },
    { kind: 'look', head: 'A mark on the Today tab', set: { screen: 'ill.marks' }, target: 'ill.mrest',
      text: 'While you rest, the Today tab carries a small coral <b>Rest</b>. On the way back it carries a green mark with the white picture of your step: a walker, breathing, a runner, rising bars or the plan (since 2.46; before it read <b>2/5</b>). You see where you are from any page.',
      hint: 'Pretend drawing of the mark. The real one sits on the Today tab at the bottom of the iPhone.' },
    { kind: 'check', head: 'Does saying you are ill change the plan?', text: 'You press I’m ill and leave Today as it is. What happens to your plan?',
      answers: ['The app lightens the next days by itself', 'Nothing. Only a suggestion you accept with Take it changes it', 'The app deletes today’s sessions'], right: 1,
      ok: 'Right. While you rest the app leaves the plan as it is. In the later steps it offers one card that makes the coming days lighter, and the plan changes only when you press Take it.' },
    { kind: 'check', head: 'What does I feel well again do?', text: 'You press I feel well again on the coral card. What follows?',
      answers: ['It asks since when, and the next steps get their dates', 'It deletes the illness and your plan is normal at once', 'It sends a note to your doctor'], right: 0,
      ok: 'Right. You choose Today, Yesterday or 2 days ago. The steps then get their dates; Easy only and the green band follow when step 2 starts.' },
  ],
});
