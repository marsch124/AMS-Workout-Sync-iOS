/* Chapter 2 — Suggestions and Not well?. Words from SuggestionCard, StopSignView, TodayNext, TodayActions, ReturnLadder, PlanChangesView,
   MoveView, RuleBookWords, RuleBookHealth and Train249 (HurtFollowUp). The plan is the invented one (Wednesday 16 September).
   Cards are made on the iPhone only. */
const SUG_HEAD = 'Wed run: 35 min → rest';
const SUG_OTHER = 'Wed run: 35 → 25 min, easy';
const SUG_OTHER2 = 'Wed run swaps with Sat bike';
const SUG_WHY = 'Why: you felt tired two mornings running.';

const sugSession = S => S.sug_state === 'taken' && S.sug_took === 0
  ? `<div class="k-card"><span class="k-line">${K.sport('rest')}<b class="k-muted">rest (your choice)</b></span></div>`
  : `<div class="k-card"><span class="k-line">${K.sport('run')}<span class="k-col sug-words"><span class="k-sportword k-sp-run">Run</span>
      <b class="sug-title">Easy run + 4x20 s strides</b><span class="k-line">${K.chip(S.sug_state === 'taken' && S.sug_took === 1 ? '25m' : '35m')}${K.chip('Z2')}</span></span></span></div>`;

const sugStairs = `<div class="sug-boxed" data-t="sug.stairs"><span class="k-cap" style="color:var(--i-today)">THE WAY BACK</span><div class="sug-stairs">
    ${[['Rest', 'No training. Rest until you have felt completely well for 2 full days (48 hours).', true],
      ['Two easy days', 'Train, but only easy: no hard parts, nothing long.'], ['Half and all easy', 'About half your planned time. Everything easy, no hard sessions.'],
      ['Three quarters', 'About three quarters of your planned time. One hard session mid-week.'], ['Back on your plan', 'Your normal plan again.']]
      .map(([t, w, now], i) => `<div class="sug-stair ${now ? 'sug-now' : ''}" ><div><b>${t}</b><span>${w}</span></div></div>`).join('')}</div></div>`;

const SUG_SORE = {
  yes1: ['Noted. The app asks once more tomorrow morning.'],
  yes2: ['Two days in a row: one for a physio.', 'If a run is coming up this week, the app may offer a bike or row session instead.'],
  no: ['Good. No more questions about it; your plan stays as it is.'],
};

CHAPTER({
  id: 'sug',
  title: 'Suggestions and Not well?',
  icon: 'firstaid',
  needs: 'Nothing. A card comes only now and then; you answer it, or ignore it.',
  gives: 'A calm second opinion on your plan, with every change yours to take or leave, and a quiet way to pause everything when you are ill.',
  start: () => ({ device: 'phone', part: 'today', screen: 'sug.today', sheet: null,
    sug_state: 'open', sug_other: false, sug_took: 0, sug_paused: false, sug_ill: null, sug_undone: false,
    sug_day: 'wed', sug_moved: false, sug_sore: null, sug_soreday: 1, sug_hurt: false }),
  screens: {
    /* Today's top with the slim question row and its six small faces (Unwell is the way in to Not well?), the rule book's card, and today's session. */
    'sug.today': S => `
      <div class="sug-top"><h1 class="k-h1">Today</h1></div>
      <div class="sug-ask sug-slim"><b class="k-small">How do you feel?</b><div class="sug-faces">${[['unwell', 'Unwell'], ['bad', 'Bad'], ['tired', 'Tired'], ['ok', 'OK'], ['good', 'Good'], ['great', 'Great']].map(([id, w]) =>
        `<button class="sug-face sug-f-${id} ${id === 'tired' ? 'sug-on' : ''}" ${id === 'unwell' ? 'data-act="sug.notwell" data-t="sug.notwell"' : 'data-act="sug.note"'}>${icon('tod-' + id)}</button>`).join('')}</div></div>
      ${S.sug_sore === 'ask' ? `<div class="sug-card" data-t="sug.sore"><b class="k-small">Is your knee still sore?</b>
          <div class="sug-btns sug-yn"><button class="sug-eq" data-act="sug.sore" data-arg="yes" data-t="sug.soreyes">Yes</button><button class="sug-eq" data-act="sug.sore" data-arg="no" data-t="sug.soreno">No</button></div></div>`
        : S.sug_sore ? `<div class="sug-reply" data-t="sug.sorereply">${SUG_SORE[S.sug_sore].map((l, i) => i ? `<span>${l}</span>` : `<b>${l}</b>`).join('')}</div>` : ''}
      ${S.sug_paused ? `<button class="sug-paused" data-act="sug.openstop" data-t="sug.ladderline"><span class="k-col"><b>Suggestions are paused — Stop sign</b>
          <span>Next: paused since Wed 16 Sep, and it stays so until you tap “A doctor has seen me” on the Stop sign page.</span></span><span class="sug-openbtn" data-t="sug.open">Open</span></button>`
        : S.sug_state === 'open' ? `<div class="sug-card" data-t="sug.card">
            <span class="sug-head">${SUG_HEAD}</span><span class="sug-why">${SUG_WHY}</span>
            <div class="sug-btns"><button class="sug-eq" data-act="sug.take" data-arg="0" data-t="sug.take">Take it</button><button class="sug-eq" data-act="sug.keep" data-t="sug.keep">Keep my plan</button></div>
            ${S.sug_other ? `<div class="sug-orow" data-t="sug.orow"><span>${SUG_OTHER}</span><button data-act="sug.take" data-arg="1" data-t="sug.take1">Take it</button></div><div class="sug-orow"><span>${SUG_OTHER2}</span><button data-act="sug.take" data-arg="2" data-t="sug.take2">Take it</button></div>`
              : `<button class="sug-other" data-act="sug.other" data-t="sug.other">Other choice</button>`}
            <span class="sug-next">Next: the card closes tonight if you do not answer; your plan then stays as it is.</span>
            <span class="sug-foot">Training suggestion — not medical advice.</span></div>`
        : S.sug_state === 'taken' ? `<div class="sug-card" data-t="sug.changed"><div class="sug-changed"><span class="k-small"><b>Changed your plan: ${[SUG_HEAD, SUG_OTHER, SUG_OTHER2][S.sug_took]}</b> ·</span><button class="sug-undo" data-act="sug.todayundo" data-t="sug.undo">Undo</button></div>
            <span class="sug-next">Next: Undo stays here until midnight; after that you find it in Settings › Changes to the plan.</span></div>`
        : S.sug_state === 'kept' ? `<div class="sug-card" data-t="sug.kept"><span class="k-small"><b>You kept your plan</b> <span class="k-muted">· the card is closed; it is listed in Settings › Suggestions</span></span></div>` : ''}
      ${sugSession(S)}
`,
    /* Settings › Changes to the plan */
    'sug.changes': S => `
      ${K.back('Settings', 'sug.note')}
      <h1 class="k-h1">Changes to the plan</h1>
      <div class="sug-boxed" data-t="sug.chrow" style="${S.sug_undone ? 'opacity:.7' : ''}">
        <div class="sug-rowhead"><span class="sug-kind">CHANGED</span><span class="k-muted k-small">16 Sep 2026, 09:12</span><span class="k-sp"></span>
          ${S.sug_undone ? '<b class="k-small k-muted" data-t="sug.undone">Undone</b>' : '<button class="sug-chbtn" data-act="sug.chundo" data-t="sug.chundo">Undo</button>'}</div>
        <b class="k-small">Easy run + 4x20 s strides</b>
        <span class="k-muted k-small">Suggestion: ${SUG_HEAD}</span></div>`,
    /* A done session's page: Something hurts? and, after a press, the reply on the spot. */
    'sug.session': S => `
      ${K.back('Today', 'sug.note')}
      <h1 class="k-h1">Easy run + 4x20 s strides</h1>
      <span class="k-line">${K.done()}<b class="k-small">Done · 35m</b></span>
      ${S.sug_hurt ? `<div class="sug-reply" data-t="sug.hurtreply"><b>Noted: your knee.</b><span>If an easy run is coming up, the app may offer rowing instead of that run. It asks about your knee again tomorrow morning.</span></div>`
        : `<div class="sug-boxed" data-t="sug.hurts"><b class="k-small">Something hurts?</b><div class="sug-sel">
          ${['Calf', 'Achilles', 'Knee', 'Other', 'Nothing hurts'].map(w => `<button class="sug-ok" data-act="sug.hurt" data-arg="${w}" ${w === 'Knee' ? 'data-t="sug.knee"' : ''}>${w}</button>`).join('')}</div></div>`}`,
  },
  sheets: {
    'sug.plate': S => `<h3>Not well?</h3>
      <button class="sug-row" data-act="sug.stoprow" data-t="sug.stoprow"><b>Stop sign</b><span>Chest pain, unusual breathlessness, dizziness, a racing or uneven heartbeat. Opens the stop sign; nothing is paused until you tap its button.</span></button>
      <button class="sug-row" data-act="sug.illrow" data-t="sug.illrow"><b>I’m ill</b><span>A cold, fever or stomach bug. Opens the illness questions and the steps back.</span></button>
      <div class="k-foot">${K.btn('Done', 'sheet.close', { main: true })}</div>`,
    'sug.stop': S => `<h3>Stop sign</h3>
      <div class="sug-boxed"><span class="sug-stopt">Stop training now.</span>
        <span>Chest pain or pressure · unusual breathlessness · dizziness or fainting · a racing or uneven heartbeat.</span>
        <span>These need a doctor to look at them before you train again. If it is strong or does not pass, call 112.</span>
        ${S.sug_paused ? `<span class="k-muted k-small">Suggestions and reminders are paused since Wed 16 Sep.</span>
          <span class="k-muted k-small">They start again when you tap “A doctor has seen me”.</span>
          <span class="k-muted k-small">Tapped by mistake? You can take it back today.</span>
          <span class="k-line"><b class="k-small" data-t="sug.pausedword">Paused</b><button class="sug-ok" data-act="sug.doctor" data-t="sug.doctor">A doctor has seen me</button></span>`
        : `<span class="k-muted k-small" data-t="sug.before">Opening this page changes nothing.</span>
          <span class="k-muted k-small">If one of these signs is yours, tap “Pause suggestions”: the app then makes no training suggestions and sends no reminders.</span>
          <span class="k-muted k-small">The pause ends only when you tap “A doctor has seen me” on this page; a tap by mistake can be taken back the same day.</span>
          ${K.btn('Pause suggestions', 'sug.pause', { main: true, t: 'sug.pause' })}`}
        <span class="k-muted k-small"><i>Training app, not medical advice.</i></span>
        ${S.sug_paused ? '<button class="sug-quiet" data-act="sug.mistake" data-t="sug.mistake">I tapped this by mistake</button>' : ''}</div>
      <div class="k-foot">${K.btn('Done', 'sheet.close', { main: true, t: 'sug.stopdone' })}</div>`,
    'sug.ill': S => `<h3>I’m ill</h3>
      <div class="sug-boxed">
        ${S.sug_ill ? `<span data-t="sug.step">No training. Rest until you have felt completely well for 2 full days (48 hours).</span>
          <span class="k-line"><span class="k-small">I have felt well since</span><span class="k-chip">16 Sep 2026</span>${K.btn('Save', 'sug.note')}</span>
          <button class="sug-quiet" data-act="sug.illmistake" data-t="sug.illmistake">I tapped this by mistake</button>`
        : `<b class="k-small">Fever, or chest / body aches?</b>
          <div class="sug-sel"><button class="sug-ok" data-act="sug.ill" data-arg="fever" data-t="sug.yes">Yes</button><button class="sug-ok" data-act="sug.ill" data-arg="cold" data-t="sug.no">No, a cold above the neck</button></div>`}</div>
      ${S.sug_ill ? sugStairs : ''}
      <div class="k-foot">${K.btn('Done', 'sheet.close', { main: true })}</div>`,
    'sug.move': S => `<h3>Move</h3>
      <div class="k-card"><span class="k-line">${K.sport('run')}<b class="k-small">Easy run + 4x20 s strides</b></span></div>
      <span class="k-cap">Move it to</span>
      <div class="sug-sel">${K.select('sug_day', S, [['wed', 'Wed 16 Sep'], ['thu', 'Thu 17 Sep'], ['fri', 'Fri 18 Sep']], { t: 'sug.moveday' })}</div>
      ${S.sug_day === 'wed' ? '<span class="k-muted k-small">Pick a different day first.</span>' : ''}
      ${S.sug_day === 'fri' ? '<span class="k-muted k-small" data-t="sug.ownnote">Friday is your rest day.</span>' : ''}
      ${S.sug_day === 'thu' ? '<span class="k-muted k-small">That makes two hard days in a row.</span>' : ''}
      <div class="k-foot">${K.btn('Cancel', 'sheet.close')}${K.btn('Move the session', 'sug.movedo', { main: true, t: 'sug.movedo' })}</div>`,
    'sug.undoask': S => `<h3>Undo this change?</h3>
      <div class="k-foot">${K.btn('Keep it', 'sug.keepit')}${K.btn('Undo', 'sug.undoyes', { main: true, t: 'sug.undoyes' })}</div>`,
  },
  actions: {
    'sug.take'(arg, S) { S.sug_state = 'taken'; S.sug_took = Number(arg); },
    'sug.keep'(arg, S) { S.sug_state = 'kept'; },
    'sug.other'(arg, S) { S.sug_other = true; },
    'sug.todayundo'(arg, S) { S.sug_state = 'open'; S.sug_other = false; },
    'sug.chundo'(arg, S) { S.sheet = 'sug.undoask'; },
    'sug.keepit'(arg, S) { S.sheet = null; },
    'sug.undoyes'(arg, S) { S.sug_undone = true; S.sheet = null; },
    'sug.notwell'(arg, S) { S.sheet = 'sug.plate'; },
    'sug.stoprow'(arg, S) { S.sheet = 'sug.stop'; },
    'sug.openstop'(arg, S) { S.sheet = 'sug.stop'; },
    'sug.pause'(arg, S) { S.sug_paused = true; S.sug_state = 'none'; },
    'sug.doctor'(arg, S) { S.sug_paused = false; },
    'sug.mistake'(arg, S) { S.sug_paused = false; S.sheet = null; },
    'sug.illrow'(arg, S) { S.sheet = 'sug.ill'; },
    'sug.ill'(arg, S) { S.sug_ill = arg; },
    'sug.illmistake'(arg, S) { S.sug_ill = null; },
    'sug.hurt'(arg, S) { if (arg === 'Knee') S.sug_hurt = true; else toast('Press Knee to see what the app answers.'); },
    'sug.sore'(arg, S) { S.sug_sore = arg === 'no' ? 'no' : S.sug_soreday === 2 ? 'yes2' : 'yes1'; },
    'sug.movedo'(arg, S) { if (S.sug_day === 'wed') { toast('Pick a different day first.'); return; } S.sug_moved = true; S.sheet = null; toast('Moved. The grey line did not stop it.'); },
    'sug.note'() { toast('That page has its own chapter.'); },
  },
  steps: [
    { kind: 'look', head: 'A second opinion, never an order', shot: 'sug-01-card',
      text: 'Now and then a white card appears on Today, under the morning question. It comes from a fixed rule book, your plan’s rules: never a coach, never medical advice. A bold line says the change, a grey line starting <b>Why:</b> says the reason, and two buttons of the same size answer it: <b>Take it</b> and <b>Keep my plan</b>.',
      hint: 'Take it is solid blue, because it is the button that changes your plan. Under them: Other choice, the Next: line, and Training suggestion — not medical advice. If you have saved a key and switched Claude on, Claude may choose among the rule book’s options; it never makes up a new one. Only the iPhone makes cards.' },
    { kind: 'look', head: 'Other choice shows more ways', shot: 'sug-02-other',
      text: 'The blue words <b>Other choice</b>, under the two buttons, open up to two more rows in grey, each with its own blue <b>Take it</b>. Here they are “Wed run: 35 → 25 min, easy” and “Wed run swaps with Sat bike”. Each passed the same checks as the first line.',
      hint: 'One card a day at most, two in any seven days, none in race week, and most days none. A line starting Next: says the card closes tonight if you do not answer. The tiny grey words at the foot, Training suggestion — not medical advice., are on every card.' },
    { kind: 'try', head: 'See the other choice', target: 'sug.other',
      text: 'On the practice card, press the small blue word <b>Other choice</b>.',
      until: S => S.sug_other, ok: 'Two more ways to answer the same thing appear, each with its own Take it.',
      robot: [['act', 'sug.other']] },
    { kind: 'try', head: 'Take the suggestion', target: 'sug.take',
      text: 'Press <b>Take it</b> on the first line.',
      until: S => S.sug_state === 'taken', ok: 'The card gives way to one line: <b>Changed your plan: Wed run: 35 min → rest · Undo</b>, until midnight. Today’s run has become rest (your choice), like any change you make yourself.',
      robot: [['act', 'sug.take', '0']], real: 'Today › suggestion card',
      hint: 'Keep my plan leaves the line You kept your plan · the card is closed; it is listed in Settings › Suggestions.' },
    { kind: 'try', head: 'Find it again, and undo it', set: { screen: 'sug.changes', part: 'settings', sug_state: 'taken' }, target: S => S.sheet ? 'sug.undoyes' : 'sug.chundo',
      text: 'A taken suggestion is listed under Changes to the plan with its reason, starting <b>Suggestion:</b>. Press <b>Undo</b>, then <b>Undo</b> again to confirm.',
      until: S => S.sug_undone, ok: 'The row says Undone and the run is back. Undo works only while nobody has changed that session since; then the page says Changed again since.',
      robot: [['act', 'sug.chundo'], ['act', 'sug.undoyes']], real: 'Settings › Your plan › Changes to the plan',
      hint: 'The rule book remembers an undone card as Keep my plan.' },
    { kind: 'try', head: 'Open Not well? and the Stop sign', target: S => S.sheet === 'sug.plate' ? 'sug.stoprow' : 'sug.notwell',
      text: 'At the top of Today, in <b>How do you feel?</b>, the first face is <b>Unwell</b>, in red. Press it, then press <b>Stop sign</b>.',
      until: S => S.sheet === 'sug.stop', ok: 'The page opens. Since 2.49 opening it changes nothing: it says so in its first grey line.',
      robot: [['act', 'sug.notwell'], ['act', 'sug.stoprow']], real: 'Today › How do you feel? › Unwell › Stop sign' },
    { kind: 'look', head: 'The Stop sign page', shot: 'sug-03-stop',
      text: 'Red at the top: <b>Stop training now.</b>, the signs, and that they need a doctor; if it is strong or does not pass, call 112. Then in grey: <b>Opening this page changes nothing.</b> Only the green <b>Pause suggestions</b> stops suggestions and reminders, until you tap <b>A doctor has seen me</b>.',
      hint: 'Done at the top right closes the page and nothing has changed.' },
    { kind: 'try', head: 'Pause suggestions', set: { sheet: 'sug.stop' }, target: 'sug.pause',
      text: 'Under Stop training now., the signs and the call to 112, the page says what the button does before you press it: no training suggestions and no reminders, until a doctor has seen you. Press <b>Pause suggestions</b>.',
      until: S => S.sug_paused, ok: 'Paused. The page now says <b>Suggestions and reminders are paused since Wed 16 Sep.</b> Today’s open card is put away.',
      robot: [['act', 'sug.pause']], real: 'Stop sign › Pause suggestions',
      hint: 'On the same day the grey <b>I tapped this by mistake</b> takes it back.' },
    { kind: 'try', head: 'The only way out of a pause', set: { sug_paused: true, sug_state: 'none' }, target: S => S.sheet ? 'sug.doctor' : 'sug.ladderline',
      text: 'While paused, Today has no card and one line: <b>Suggestions are paused — Stop sign</b>, with an <b>Open</b> button. Press it, then <b>A doctor has seen me</b>.',
      until: S => !S.sug_paused, ok: 'The pause is over; cards and reminders may come again. No number and no waiting ends a pause, only this button.',
      robot: [['act', 'sug.openstop'], ['act', 'sug.doctor']], real: 'Today › Open › A doctor has seen me' },
    { kind: 'try', head: 'I’m ill, and the steps back', target: S => S.sheet === 'sug.ill' ? 'sug.yes' : S.sheet === 'sug.plate' ? 'sug.illrow' : 'sug.notwell',
      text: 'A cold never has to read the stop sign. Press the face <b>Unwell</b>, then <b>I’m ill</b>, and answer <b>Yes</b> to the fever question.',
      until: S => S.sug_ill === 'fever', ok: 'The page gives the first step, Rest, and draws The way back under it: Rest, Two easy days, Half and all easy, Three quarters, Back on your plan. When it has passed you pick the day in <b>I have felt well since</b> and press Save.',
      robot: [['act', 'sug.notwell'], ['act', 'sug.illrow'], ['act', 'sug.ill', 'fever']], real: 'Today › How do you feel? › Unwell › I’m ill',
      hint: 'No card comes while you are resting. On Today the same steps stand under the coral card or the green band; how long the later ones last follows your days away. The next chapter, Being ill, on Today, shows it.' },
    { kind: 'try', head: 'Something hurts?', set: { screen: 'sug.session' }, target: 'sug.knee',
      text: 'After you mark a session of today or yesterday done, its page asks <b>Something hurts?</b> once: Calf, Achilles, Knee, Other, Nothing hurts. Press <b>Knee</b>.',
      until: S => S.sug_hurt, ok: 'The answer comes on the spot: <b>Noted: your knee.</b> If an easy run is coming up, the app may offer rowing instead. It asks about your knee again tomorrow morning.',
      robot: [['act', 'sug.hurt', 'Knee']], real: 'Session page › Something hurts?',
      hint: 'Other says Noted. Your plan stays as it is. The app never says what is wrong.' },
    { kind: 'look', head: 'Something hurts, on the real page', shot: 'sug-06-hurts',
      text: 'The real session page with <b>Something hurts?</b> and its five answers, each a small button of its own. Calf, Achilles and Knee are the places that count.',
      hint: 'It is not under Unwell: it sits on the session’s page. The answers stay on the device where you tapped them.' },
    { kind: 'look', head: 'The answer, on the spot', shot: 'sug-09-noted',
      text: 'Right after you tap the knee, a card on the session page says <b>Noted: your knee.</b> If an easy run is coming up, the app may offer rowing instead of that run, and it asks about your knee again tomorrow morning.',
      hint: 'A part of the session page, under Not done after all.' },
    { kind: 'look', head: 'The next morning, on Today', shot: 'sug-08-sore',
      text: 'Under <b>How do you feel?</b>, a white card asks <b>Is your knee still sore?</b> with two buttons of the same size, <b>Yes</b> and <b>No</b>. It comes on the two mornings after you tapped the knee.',
      hint: 'Only on the device where you tapped.' },
    { kind: 'try', head: 'Is your knee still sore?', set: { sug_sore: 'ask', sug_soreday: 2, sug_state: 'none' }, target: 'sug.soreyes',
      text: 'On the two mornings after, Today asks <b>Is your knee still sore?</b> with Yes and No. This is the second morning, and yesterday you said Yes. Press <b>Yes</b>.',
      until: S => S.sug_sore === 'yes2', ok: 'Today says <b>Two days in a row: one for a physio.</b> A card may swap your next run for an easy spin of the same length, with a row as the other choice.',
      robot: [['act', 'sug.sore', 'yes']], real: 'Today › Is your knee still sore?',
      hint: 'No ends it: Good. No more questions about it; your plan stays as it is. The swap card comes at most once in 7 days.' },
    { kind: 'try', head: 'Go against the rule book', set: { sheet: 'sug.move' }, target: S => S.sug_day === 'wed' ? 'sug.moveday' : 'sug.movedo',
      text: 'Move today’s run to <b>Fri 18 Sep</b>, then press <b>Move the session</b>.',
      until: S => S.sug_moved, ok: 'One calm grey line said Friday is your rest day, and the move was made all the same. The rule book never blocks your own edit, never turns red and never asks a question.',
      robot: [['in', 'sug_day', 'fri'], ['act', 'sug.movedo']], real: 'Session page › Move',
      hint: 'The same line shows on the Change page, and on iPad and Mac when you drag a session to another day.' },
    { kind: 'look', head: 'Settings › Suggestions', shot: 'sug-07-settings-log',
      text: 'The page has one switch, <b>Suggest changes to my plan</b>, four answers as switches, and <b>What was suggested</b>: every card, newest first, with your answer in words (Taken, Kept my plan, No answer, Put away — the plan had changed, Taken, then undone). Cancel leaves it as it was; Save keeps it.',
      hint: 'The cards and your answers stay on the device where you tapped them.', real: 'Settings › Your plan › Suggestions' },
    { kind: 'check', head: 'You leave a card alone', text: 'A card is open on Today and you do not answer it all day. What happens to your plan?',
      answers: ['The suggestion is made for you at midnight', 'Nothing changes; the card closes at the end of the day of its first session and counts as Keep my plan', 'The card stays open until you answer'], right: 1,
      ok: 'Right. The app suggests, you decide: nothing in your plan changes until you press Take it.' },
    { kind: 'check', head: 'Opening the Stop sign', text: 'You open the Stop sign page to read it, then press Done. What happens?',
      answers: ['Suggestions and reminders are paused', 'Nothing: only Pause suggestions starts a pause', 'A doctor has to see you before the next card'], right: 1,
      ok: 'Right. Since 2.49 opening the page changes nothing. Only the green Pause suggestions starts a pause, and only A doctor has seen me ends it.' },
  ],
});
