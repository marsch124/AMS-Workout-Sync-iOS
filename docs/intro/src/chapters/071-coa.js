/* Chapter 7b — Coach (2.38 to 2.42). The Coach tab: a chat with Claude about your training, and the card "Change to your plan"
   that it may show. Words are the app's own (CoachView, ClaudeCoach starters / sentWords / neverChanges, the guide parts "The Coach"
   and "A change from the Coach"). All answers and figures are invented. */
const COA_STARTERS = ['How did my last two weeks go?', 'Am I recovering well enough for this week’s plan?', 'What should I focus on in Saturday’s long session?', 'Make this week lighter'];
const COA_ILL = /\b(ill|sick|fever|pain|hurt|injur|ache|chest|knee)/i;
const COA_DOCTOR = 'That is a question for a doctor. The app’s Stop sign page is under Not well, the first face at the top of Today.';
const COA_ANSWER = 'Most of the planned minutes were done and the mornings were steady. A lighter Thursday would keep Saturday’s long run safe.';
const COA_ROWS = [['Thu 17 Dec · Ride · 60 min · easy', 'Thu 17 Dec · Ride · 45 min · easy'], ['Sat 19 Dec · Run · 90 min · easy', 'Sat 19 Dec · Run · 75 min · easy']];
const COA_HEAD = 'A lighter Thursday and Saturday';
const COA_WHY = 'Sleep under 6 h three nights running, Body Battery 38 this morning';
const COA_WEEK = 'Week: 6h 57m → 6h 27m';
const coaMonth = S => `This month: ${(0.12 + 0.02 * S.coa_msgs.filter(m => m.who === 'bot' && !m.local).length).toFixed(2)} of 12 US dollars, all devices`;
const coaCard = S => {
  const top = `<h4>Change to your plan</h4><b class="coa-hl">${esc(COA_HEAD)}</b><span class="k-muted k-small" data-t="coa.why"><b>Why:</b> ${esc(COA_WHY)}</span>`;
  const rows = COA_ROWS.map(r => `<div class="coa-row"><span class="k-muted${S.coa_card === 'applied' ? ' coa-struck' : ''}">${esc(r[0])}</span><span class="coa-arrow">${icon('right')} <b>${esc(r[1])}</b></span></div>`).join('')
    + `<span class="coa-week" data-t="coa.week">${esc(COA_WEEK)}</span>`;
  if (S.coa_card === 'broken') return `<div class="coa-card" data-t="coa.card"><h4>Change to your plan</h4><b class="coa-hl">Move Thursday’s run to Friday</b>
      <div class="coa-row"><span class="k-muted">Thu 17 Dec · Run · 40 min · easy</span><span class="coa-arrow">${icon('right')} <b>Fri 18 Dec · Run · 40 min · easy</b></span></div>
      <span class="coa-off" data-t="coa.rule">Not allowed: Friday is your rest day.</span><div class="coa-bar">${K.btn('Close', 'coa.cancel', { t: 'coa.close' })}</div></div>`;
  if (S.coa_card === 'applied') return `<div class="coa-card" data-t="coa.card">${top}${rows}
      <div class="coa-ok">${K.done()}<span>Changed your plan</span><span class="k-sp"></span>${K.btn('Undo', 'coa.undo', { t: 'coa.undo' })}</div></div>`;
  if (S.coa_card === 'undone') return `<div class="coa-card" data-t="coa.card">${top}${rows}
      <span class="k-muted k-small">Undone — your plan is as it was.</span></div>`;
  if (S.coa_card === 'cancelled') return `<div class="coa-card" data-t="coa.card">${top}${rows}
      <span class="k-muted k-small">You kept your plan.</span></div>`;
  return `<div class="coa-card" data-t="coa.card">${top}${rows}
    <div class="coa-bar">${K.btn('Train as planned', 'coa.cancel', { t: 'coa.cancel' })}${K.btn('Change my plan', 'coa.apply', { main: true, t: 'coa.apply' })}</div></div>`;
};
CHAPTER({
  id: 'coa',
  title: 'Coach',
  icon: 'talk',
  needs: 'Your own Anthropic key and the Claude switch on in Settings › Connections › Claude. Without them the Coach tab says so and nothing is sent.',
  gives: 'A chat with Claude about your training, from your own plan, sessions and morning numbers. It may suggest a change to your plan on a card; nothing changes until you tap Change my plan, and one Undo puts it back.',
  start: () => ({ part: 'coach', screen: 'coa.chat', coa_msgs: [], coa_q: '', coa_card: 'none' }),
  screens: {
    'coa.chat': S => `
      <b class="coa-title">Coach</b>
      <div class="coa-head"><b>YOUR COACH</b><span>Ask about your training: how it went, how you recover, what to focus on. Claude answers from your plan, your sessions and notes, and Garmin’s morning numbers.</span></div>
      ${S.coa_msgs.length ? `${K.btn('New chat', 'coa.new', { t: 'coa.new' })}` : `
        <span class="k-muted k-small" data-t="coa.sent">With each question: the chat so far, this week and the next two of your plan, your done sessions of the last 6 weeks with your notes, your morning answers and Garmin’s morning numbers (sleep, HRV, resting pulse, Body Battery, stress) of the last 14 days. Never your name, photographs, session titles, tests or weight. When the Coach proposes a change to your plan, it shows a card: nothing changes until you tap Change my plan, and one Undo puts it back.</span>
        <b class="k-small" style="color:var(--pc)">Tap a question to start, or type your own below.</b>
        <div class="k-col" style="gap:5px">${COA_STARTERS.map((q, i) => `<button class="coa-chip" data-act="coa.starter" data-arg="${i}" data-t="coa.starter:${i}">${esc(q)}</button>`).join('')}</div>`}
      <div class="k-col" style="gap:6px">${S.coa_msgs.map(m => `<div class="coa-${m.who}" data-t="coa.${m.who}"><span>${esc(m.text)}</span>${m.local ? '<span class="k-muted k-small">Answered by the app. Nothing was sent.</span>' : ''}</div>`).join('')}
        ${S.coa_card !== 'none' ? coaCard(S) : ''}</div>
      ${K.input('coa_q', S, { ph: 'Ask your coach…', t: 'coa.field' })}
      <button class="k-btn k-main k-full" data-act="coa.send" data-t="coa.send"${S.coa_q.trim() ? '' : ' disabled'}><span>Send</span></button>
      <span class="k-muted coa-month" data-t="coa.month">${esc(coaMonth(S))}</span>`,
    'coa.today': S => `<h1 class="k-h1">Today</h1>
      <div class="coa-nw" data-t="coa.nextweek"><b class="k-h2">Next week</b>
        <div class="coa-nwcard"><span class="k-cap">Next week, tuned</span><span>Two easy sessions 10 min shorter, from how this week went.</span>
          <div class="coa-bar">${K.btn('Train as planned', 'coa.nwkeep')}${K.btn('Change my plan', 'coa.nwtake', { main: true })}</div></div>
        <div class="coa-nwcard" data-t="coa.nwcoach"><span class="k-cap">From the Coach’s Sunday check-in</span><span>${esc(COA_HEAD)}</span>
          ${K.btn('Read it in Coach', 'coa.nwread', { t: 'coa.nwread' })}</div></div>`,
    'coa.other': S => `<h1 class="k-h1">${esc(partName(S.part))}</h1><p class="k-muted">This part has its own chapter.</p>`,
  },
  actions: {
    tab(arg, S) { S.part = arg; S.screen = arg === 'coach' ? 'coa.chat' : 'coa.other'; },
    side(arg, S) { S.part = arg; S.screen = arg === 'coach' ? 'coa.chat' : 'coa.other'; },
    'coa.starter'(arg, S) { S.coa_msgs.push({ who: 'you', text: COA_STARTERS[+arg] }, { who: 'bot', text: COA_ANSWER }); },
    'coa.send'(arg, S) {
      const q = S.coa_q.trim(); if (!q) return;
      const local = COA_ILL.test(q);
      S.coa_msgs.push({ who: 'you', text: q }, { who: 'bot', text: local ? COA_DOCTOR : COA_ANSWER, local }); S.coa_q = '';
    },
    'coa.new'(arg, S) { S.coa_msgs = []; S.coa_card = 'none'; },
    'coa.cancel'(arg, S) { S.coa_card = S.coa_card === 'broken' ? 'none' : 'cancelled'; },
    'coa.apply'(arg, S) { S.coa_card = 'applied'; },
    'coa.undo'(arg, S) { S.coa_card = 'undone'; },
    'coa.nwkeep'() { toast('Train as planned closes the card; next week stays as planned.'); },
    'coa.nwtake'() { toast('Change my plan changes next week. The Coach’s card then says whether it still fits.'); },
    'coa.nwread'(arg, S) { S.part = 'coach'; S.screen = 'coa.chat'; S.coa_msgs = [{ who: 'bot', text: 'SUNDAY CHECK-IN: ' + COA_ANSWER }]; },
  },
  steps: [
    { kind: 'look', head: 'A chat about your training', shot: 'coa-01-chat',
      text: 'The <b>Coach</b> tab is a chat with Claude. At the top an indigo card says <b>YOUR COACH</b>, with <b>New chat</b> beside the title. Under it stand your questions and Claude’s answers; in an empty chat four starter questions stand there. At the foot: the field <b>Ask your coach…</b>, <b>Send</b> and the month’s count.',
      hint: 'It needs your key and the Claude switch in Settings › Connections › Claude. Without them the tab says so and offers a button that opens Settings › Connections › Claude.', real: 'the Coach tab' },
    { kind: 'look', head: 'What the Coach sees, and what not', set: { coa_msgs: [] }, target: 'coa.sent',
      text: 'With each question it sees your plan (this week and the next two), your done sessions of the last 6 weeks with your notes, your morning answers and your Garmin morning numbers of the last 14 days. Never your name, photographs, session titles, tests or weight.',
      hint: 'Notes include pain and niggle notes. The Garmin numbers are sleep, HRV, resting pulse, Body Battery and stress.' },
    { kind: 'try', head: 'Tap a starter question', text: 'Press <b>How did my last two weeks go?</b>.', target: 'coa.starter:0',
      until: S => S.coa_msgs.length > 0, ok: 'Your question and Claude’s answer stand in the chat. Here the answer is a fixed sample; the real one comes from your own plan and sessions.',
      robot: [['act', 'coa.starter', 0]] },
    { kind: 'try', head: 'Start again with New chat', text: 'Press <b>New chat</b>.', set: { coa_msgs: [{ who: 'you', text: COA_STARTERS[0] }, { who: 'bot', text: COA_ANSWER }] }, target: 'coa.new',
      until: S => S.coa_msgs.length === 0, ok: 'The chat is cleared and the starters are back. The Coach remembers the chat until then, so a short follow-up such as “and Saturday?” works.',
      robot: [['act', 'coa.new']] },
    { kind: 'try', head: 'A question about pain', text: 'Type <b>Is it fine to run when my knee hurts?</b> and press <b>Send</b>.', target: S => !S.coa_q ? 'coa.field' : 'coa.send',
      until: S => S.coa_msgs.some(m => m.local), ok: 'The app answers by itself with its own line about seeing a doctor. Nothing was sent to Claude and it costs nothing.',
      robot: [['in', 'coa_q', 'Is it fine to run when my knee hurts?'], ['act', 'coa.send']] },
    { kind: 'look', head: 'What the Coach costs', set: { coa_msgs: [{ who: 'you', text: COA_STARTERS[0] }, { who: 'bot', text: COA_ANSWER }] }, target: 'coa.month',
      text: 'The small line under the field counts the month, for example <b>This month: 0.14 of 12 US dollars, all devices</b>. One answer costs about 1 to 3 US cents.',
      hint: 'The 12 US dollars a month are for everything Claude does in the app, on your iPhone, iPad and Mac together. Settings › Connections › Claude shows what each device spent.' },
    { kind: 'look', head: 'A change to your plan', shot: 'coa-02-card',
      text: 'When a change would help, the Coach shows a card in the chat: <b>Change to your plan</b>, here <b>A third off one session this week</b>. Its <b>Why:</b> line, the session as it is, then an arrow and how it would be: <b>Sat 19 Sep · Bike · 45 min · Z2</b>. Under it <b>Week: 3h 40m → 3h 20m</b>, then <b>Train as planned</b> and <b>Change my plan</b>.',
      hint: 'Nothing changes until you tap Change my plan. A card may shorten, lengthen, make easier or harder, move, swap, drop to rest, bring an easy week forward, add a rest day, or add a new session such as Run (from the Coach).' },
    { kind: 'look', head: 'The Why line', set: { coa_card: 'card' }, target: 'coa.why',
      text: 'Under the headline a small grey line starting <b>Why:</b> names the numbers or notes that led to the change. If Claude gives no reason, there is no line.',
      hint: 'After the arrow the zone shows when the session is not easy, for example Thu 17 Dec · Run · 45 min · Z3–Z4.' },
    { kind: 'look', head: 'The week line', set: { coa_card: 'card' }, target: 'coa.week',
      text: 'When a card changes minutes, one small indigo line under the rows shows the plan week’s total before and after, in hours, for example <b>Week: 6h 57m → 6h 27m</b>. A card that touches two weeks shows both, for example <b>Week 12: 6h 57m → 6h 40m · Week 13: 6h 20m → 6h 37m</b>.',
      hint: 'It is plain words, so you need not add up the week yourself. A card that changes no minutes shows no line. The figures here are invented.' },
    { kind: 'look', head: 'The Coach learns from your choices', set: { coa_card: 'card' }, target: 'coa.card',
      text: 'The Coach sees your last 12 answers to its cards: changed, trained as planned, or changed and then undone. It then suggests more like the ones you took and fewer like the ones you turned down or undid.',
      hint: 'Nothing new shows on the screen. Only the kind of change and your answer are used, never session titles, notes or your name.' },
    { kind: 'look', head: 'The same chat on every device', set: { coa_msgs: [{ who: 'you', text: COA_STARTERS[0] }, { who: 'bot', text: COA_ANSWER }] }, target: 'coa.new',
      text: 'Since 2.42 the Coach chat shows on your iPhone, iPad and Mac through iCloud. Ask on one, read the answer on another. The first time 2.42 opens on a device, its old chat joins the shared one.',
      hint: 'The old copy stays on that device as a backup. A card you take, turn down or undo on one device shows the same on the others; the newest answer wins. A card taken elsewhere says Changed on your Mac.' },
    { kind: 'look', head: 'New chat clears every device', set: { coa_msgs: [{ who: 'you', text: COA_STARTERS[0] }, { who: 'bot', text: COA_ANSWER }] }, target: 'coa.new',
      text: '<b>New chat</b> now clears the chat on every device. Nothing is deleted: older messages are only hidden, so they never come back from another device. The Coach still learns from your past card answers.',
      hint: 'Undo on a card works on any device once the changed plan has reached it. Until then the card says: Undo shows here once the changed plan has reached this iPhone.' },
    { kind: 'look', head: 'The Sunday check-in', set: { coa_msgs: [{ who: 'bot', text: 'SUNDAY CHECK-IN: ' + COA_ANSWER }] },
      text: 'Each week, from Sunday 17:00, the Coach writes one message into the chat, headed <b>SUNDAY CHECK-IN</b>: what went well, what to watch, and what next week should focus on. At most one change card, for next week only.',
      hint: 'The iPhone writes it; an iPad or Mac waits until Monday 06:00 and normally just shows it. If you are not well or sore, the card can only make next week lighter. In a race or taper week there is no card.' },
    { kind: 'look', head: 'The dot, and Open in Coach', set: { coa_msgs: [{ who: 'bot', text: 'SUNDAY CHECK-IN: ' + COA_ANSWER }] },
      text: 'A small indigo dot on the Coach tab (the Coach row on iPad and Mac) means a check-in you have not read. Opening the Coach clears it on all devices. Today’s <b>Your week with Claude</b> card has <b>Open in Coach</b>.',
      hint: 'Settings › Connections › Claude has a switch, <b>Sunday check-in</b>, on by default and the same on all devices. At the monthly limit Today says: No Sunday check-in this week: this month’s Claude limit is reached.' },
    { kind: 'look', head: 'On Today: Next week, two cards', set: { part: 'today', screen: 'coa.today' }, target: 'coa.nextweek',
      text: 'On Sunday and Monday, Today has one heading, <b>Next week</b>. First the rules’ card, <b>Next week, tuned</b>; under it the Coach’s card, <b>FROM THE COACH’S SUNDAY CHECK-IN</b>, with <b>Read it in Coach</b>.',
      hint: 'Change one and the other says so, for example: Withdrawn: you changed next week with the Coach. A card that no longer fits cannot be taken. The Today chapter shows the pair in full.', real: 'Today, Sunday and Monday' },
    { kind: 'look', head: 'Ask the Coach from a session', set: { coa_msgs: [] },
      text: 'Each session’s page has <b>Ask the Coach</b>, while Claude is on. It opens the Coach with a strip, for example <b>About Run · Tue 8 Dec</b>, and ready questions such as <b>How should I do this one?</b>, <b>Make it lighter</b> and <b>Move it to another day</b>.',
      hint: 'A done session offers How did this go?. A missed or past one offers What does missing this one mean?, words only: a missed session is gone for ever, and the Coach never proposes making it up. Clear puts the strip away. Claude is told the day, sport, minutes and zone, never the title.' },
    { kind: 'check', head: 'Your keys on all your devices', text: 'You typed your Claude key on the Mac. How does it reach your iPhone?',
      answers: ['You paste it again on the iPhone', 'Through iCloud Keychain, so you type it once', 'It never does'], right: 1,
      ok: 'Right. The Claude key and the Garmin key reach your other devices through iCloud Keychain (Settings › your name › iCloud › Passwords and Keychain, switched on). A key saved before 2.41 moves over by itself the first time the app opens on that device, so open the app once on the Mac where you typed it.' },
    { kind: 'try', head: 'Press Change my plan', set: { coa_card: 'card' }, text: 'Press <b>Change my plan</b> on the card.', target: 'coa.apply',
      until: S => S.coa_card === 'applied', ok: 'The plan changes now: Thursday’s ride is 45 min and Saturday’s run 75 min. The card says Changed your plan.',
      robot: [['act', 'coa.apply']] },
    { kind: 'look', head: 'Changed your plan, with one Undo', shot: 'coa-03-applied',
      text: 'After <b>Change my plan</b> the old row is struck through, and the card ends in <b>Changed your plan</b> and one <b>Undo</b> button. The changes show everywhere your plan shows: Today, Sessions, Progress and the calendar.',
      hint: 'They are also listed in Settings › Changes to the plan, as Coach and the card’s headline.' },
    { kind: 'try', head: 'Press Undo', set: { coa_card: 'applied' }, text: 'Press <b>Undo</b>.', target: 'coa.undo',
      until: S => S.coa_card === 'undone', ok: 'The card says Undone — your plan is as it was. All its changes are put back at once. If you changed one of those sessions again in the meantime, Undo says so and changes nothing.',
      robot: [['act', 'coa.undo']] },
    { kind: 'look', head: 'When a rule says no', set: { coa_card: 'broken' }, target: 'coa.rule',
      text: 'If a change breaks a rule, for example a run on Friday, your rest day, or more minutes than the week was planned, the card says so in one plain orange line starting Not allowed. <b>Change my plan</b> is not offered; you can only <b>Close</b> the card.',
      hint: 'A week over its planned time says: Not allowed: That week would go over its planned time (… of … min). To add minutes the card must take the same from another session that week. It never touches a past day or a session that is done or marked missed.' },
    { kind: 'check', head: 'When does your plan change?', text: 'The Coach shows a card, Change to your plan. When does your plan change?',
      answers: ['As soon as the card appears', 'Only when you tap Change my plan, and Undo puts it back', 'When you tap Train as planned'], right: 1,
      ok: 'Right. Train as planned leaves the plan as it is; Change my plan makes the changes; Undo puts them back, unless the session was changed again since.' },
  ],
});
