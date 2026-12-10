/* Chapter 7b — Coach (2.38 to 2.42). The Coach tab: a chat with Claude about your training, and the card "Change to your plan"
   that it may show. Words are the app's own (CoachView, ClaudeCoach starters / sentWords / neverChanges, the guide parts "The Coach"
   and "A change from the Coach"). All answers and figures are invented. */
const COA_STARTERS = ['How did my last two weeks go?', 'Am I recovering well enough for this week’s plan?', 'What should I focus on in Saturday’s long session?', 'Make this week lighter'];
const COA_ILL = /\b(ill|sick|fever|pain|hurt|injur|ache|chest|knee)/i;
const COA_DOCTOR = 'That is a question for a doctor. The app’s Stop sign page is under Unwell, the first face at the top of Today.';
const COA_ANSWER = 'Most of the planned minutes were done and the mornings were steady. A lighter Thursday would keep Saturday’s long run safe.';
const COA_ROWS = [['Thu', 'Easy ride', '1h 00m', '45m'], ['Sat', 'Long run', '1h 30m', '1h 15m']];
const COA_WHY = 'Why: Sleep under 6 h three nights running, Body Battery 38 this morning';
const coaMonth = S => `This month: ${(0.12 + 0.02 * S.coa_msgs.filter(m => m.who === 'bot' && !m.local).length).toFixed(2)} US dollars of 12.00 · ${S.coa_msgs.filter(m => m.who === 'bot' && !m.local).length} answers`;
const coaCard = S => {
  const why = `<span class="k-muted k-small" data-t="coa.why">${esc(COA_WHY)}</span>`;
  const rows = COA_ROWS.map(r => `<div class="coa-row"><b>${r[0]} · ${r[1]}</b><span class="coa-arrow">${esc(r[2])} ${icon('right')} ${esc(r[3])}</span></div>`).join('');
  if (S.coa_card === 'broken') return `<div class="coa-card" data-t="coa.card"><h4>Change to your plan</h4>
      <div class="coa-row"><b>Fri · Easy run</b><span class="coa-arrow">Fri ${icon('right')} Sat</span></div>
      <span class="coa-off" data-t="coa.rule">Not allowed: Friday is your rest day.</span><div class="coa-bar">${K.btn('Close', 'coa.cancel', { t: 'coa.close' })}</div></div>`;
  if (S.coa_card === 'applied') return `<div class="coa-card" data-t="coa.card"><h4>Change to your plan</h4>${why}${rows}
      <div class="coa-ok">${K.done()}<span>Applied</span></div><div class="coa-bar">${K.btn('Undo', 'coa.undo', { t: 'coa.undo' })}</div></div>`;
  if (S.coa_card === 'undone') return `<div class="coa-card" data-t="coa.card"><h4>Change to your plan</h4>${why}${rows}
      <span class="k-muted k-small">Put back. Your plan is as it was.</span></div>`;
  if (S.coa_card === 'cancelled') return `<div class="coa-card" data-t="coa.card"><h4>Change to your plan</h4>${why}${rows}
      <span class="k-muted k-small">Cancelled. Nothing changed.</span></div>`;
  return `<div class="coa-card" data-t="coa.card"><h4>Change to your plan</h4>${why}${rows}
    <div class="coa-bar">${K.btn('Cancel', 'coa.cancel', { t: 'coa.cancel' })}${K.btn('Apply', 'coa.apply', { main: true, t: 'coa.apply' })}</div></div>`;
};
CHAPTER({
  id: 'coa',
  title: 'Coach',
  icon: 'talk',
  needs: 'Your own Anthropic key and the Claude switch on in Settings › Claude. Without them the Coach tab says so and nothing is sent.',
  gives: 'A chat with Claude about your training, from your own plan, sessions and morning numbers. It may suggest a change to your plan on a card; nothing changes until you press Apply, and one Undo puts it back.',
  start: () => ({ part: 'coach', screen: 'coa.chat', coa_msgs: [], coa_q: '', coa_card: 'none' }),
  screens: {
    'coa.chat': S => `
      <b class="coa-title">Coach</b>
      <div class="coa-head"><b>YOUR COACH</b><span>Ask about your training: how it went, how you recover, what to focus on. Claude answers from your plan, your sessions and notes, and Garmin’s morning numbers.</span></div>
      ${S.coa_msgs.length ? `${K.btn('New chat', 'coa.new', { t: 'coa.new' })}` : `
        <span class="k-muted k-small" data-t="coa.sent">With each question: the chat so far, this week and the next two of your plan, your done sessions of the last 6 weeks with your notes, your morning answers and Garmin’s morning numbers (sleep, HRV, resting pulse, Body Battery, stress) of the last 14 days. Never your name, photographs, session titles, tests or weight. When the Coach proposes a change to your plan, it shows a card: nothing changes until you tap Apply, and one Undo puts it back.</span>
        <b class="k-small" style="color:var(--pc)">Tap a question to start, or type your own below.</b>
        <div class="k-col" style="gap:5px">${COA_STARTERS.map((q, i) => `<button class="coa-chip" data-act="coa.starter" data-arg="${i}" data-t="coa.starter:${i}">${esc(q)}</button>`).join('')}</div>`}
      <div class="k-col" style="gap:6px">${S.coa_msgs.map(m => `<div class="coa-${m.who}" data-t="coa.${m.who}"><span>${esc(m.text)}</span>${m.local ? '<span class="k-muted k-small">Answered by the app. Nothing was sent.</span>' : ''}</div>`).join('')}
        ${S.coa_card !== 'none' ? coaCard(S) : ''}</div>
      ${K.input('coa_q', S, { ph: 'Ask your coach…', t: 'coa.field' })}
      <button class="k-btn k-main k-full" data-act="coa.send" data-t="coa.send"${S.coa_q.trim() ? '' : ' disabled'}><span>Send</span></button>
      <span class="k-muted coa-month" data-t="coa.month">${esc(coaMonth(S))}</span>`,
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
  },
  steps: [
    { kind: 'look', head: 'A chat about your training', shot: 'coa-01-chat',
      text: 'The <b>Coach</b> tab is a chat with Claude. At the top an indigo card says <b>YOUR COACH</b>. Below it stand four starter questions, and at the foot the field <b>Ask your coach…</b> with <b>Send</b>.',
      hint: 'It needs your key and the Claude switch in Settings › Claude. Without them the tab says so and offers a button that opens Settings › Claude.', real: 'the Coach tab' },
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
      text: 'The small line under the field counts the month: <b>This month</b>, what Claude cost, <b>of 12.00</b> US dollars, and the number of answers. One answer costs about 1 to 3 US cents.',
      hint: 'Since 2.38 the limit for everything Claude does in the app is 12 US dollars a month; before it was 5.' },
    { kind: 'look', head: 'A change to your plan', shot: 'coa-02-card',
      text: 'When a change would help, the Coach shows a card in the chat: <b>Change to your plan</b>. One row for each session: the day and session, then the minutes before, an arrow and the minutes after. Under them stand <b>Cancel</b> and <b>Apply</b>.',
      hint: 'Nothing changes until you press Apply. A card may shorten, lengthen, make easier or harder, move, swap, drop to rest, bring an easy week forward, add a rest day, or add a new session such as Run (from the Coach).' },
    { kind: 'look', head: 'The Why line', set: { coa_card: 'card' }, target: 'coa.why',
      text: 'Under the headline a small grey line starting <b>Why:</b> names the numbers or notes that led to the change. If Claude gives no reason, there is no line.',
      hint: 'After the arrow the zone shows when the session is not easy, for example Thu 17 Dec · Run · 45 min · Z3–Z4.' },
    { kind: 'look', head: 'The week line', set: { coa_card: 'card' }, target: 'coa.card',
      text: 'When a card changes minutes, one small indigo line under the rows shows the plan week’s total before and after, for example <b>Week: 417 → 417 min</b>. A card that touches two weeks shows both, for example <b>Week 12: 417 → 400 min · Week 13: 380 → 397 min</b>.',
      hint: 'It is plain words, so you need not add up the week yourself. A card that changes no minutes shows no line. The figures here are invented.' },
    { kind: 'look', head: 'The Coach learns from your choices', set: { coa_card: 'card' }, target: 'coa.card',
      text: 'The Coach sees your last 12 answers to its cards: applied and kept, cancelled, or applied and then undone. It then suggests more like the ones you kept and fewer like the ones you cancelled or undid.',
      hint: 'Nothing new shows on the screen. Only the kind of change and your answer are used, never session titles, notes or your name.' },
    { kind: 'look', head: 'The same chat on every device', set: { coa_msgs: [{ who: 'you', text: COA_STARTERS[0] }, { who: 'bot', text: COA_ANSWER }] }, target: 'coa.new',
      text: 'Since 2.42 the Coach chat shows on your iPhone, iPad and Mac through iCloud. Ask on one, read the answer on another. The first time 2.42 opens on a device, its old chat joins the shared one.',
      hint: 'The old copy stays on that device as a backup. A card you apply, cancel or undo on one device shows the same on the others; the newest action wins.' },
    { kind: 'look', head: 'New chat clears every device', set: { coa_msgs: [{ who: 'you', text: COA_STARTERS[0] }, { who: 'bot', text: COA_ANSWER }] }, target: 'coa.new',
      text: '<b>New chat</b> now clears the chat on every device. Nothing is deleted: older messages are only hidden, so they never come back from another device. The Coach still learns from your past card answers.',
      hint: 'Undo on a card works on any device once the changed plan has reached it. Until then the card says: Undo shows here once the changed plan has reached this iPhone.' },
    { kind: 'look', head: 'The Sunday check-in', set: { coa_msgs: [{ who: 'bot', text: 'SUNDAY CHECK-IN: ' + COA_ANSWER }] },
      text: 'Each week, from Sunday 17:00, the Coach writes one message into the chat, headed <b>SUNDAY CHECK-IN</b>: what went well, what to watch, and what next week should focus on. At most one change card, for next week only.',
      hint: 'The iPhone writes it; an iPad or Mac waits until Monday 06:00 and normally just shows it. If you are Unwell or sore, the card can only make next week lighter. In a race or taper week there is no card.' },
    { kind: 'look', head: 'The dot, and Open in Coach', set: { coa_msgs: [{ who: 'bot', text: 'SUNDAY CHECK-IN: ' + COA_ANSWER }] },
      text: 'A small indigo dot on the Coach tab (the Coach row on iPad and Mac) means a check-in you have not read. Opening the Coach clears it on all devices. Today’s <b>Your week with Claude</b> card has <b>Open in Coach</b>.',
      hint: 'Settings › Claude has a switch, <b>Sunday check-in</b>, on by default and the same on all devices. At the monthly limit Today says: No Sunday check-in this week: this month’s Claude limit is reached.' },
    { kind: 'look', head: 'Ask the Coach from a session', set: { coa_msgs: [] },
      text: 'Each session’s page has <b>Ask the Coach</b>, while Claude is on. It opens the Coach with a strip, for example <b>About Run · Tue 8 Dec</b>, and ready questions such as <b>How should I do this one?</b>, <b>Make it lighter</b> and <b>Move it to another day</b>.',
      hint: 'A done session offers How did this go?. A missed or past one offers Should I make this one up?, words only. Clear puts the strip away. Claude is told the day, sport, minutes and zone, never the title.' },
    { kind: 'check', head: 'Your keys on all your devices', text: 'You typed your Claude key on the Mac. How does it reach your iPhone?',
      answers: ['You paste it again on the iPhone', 'Through iCloud Keychain, so you type it once', 'It never does'], right: 1,
      ok: 'Right. The Claude key and the Garmin key reach your other devices through iCloud Keychain (Settings › your name › iCloud › Passwords and Keychain, switched on). A key saved before 2.41 moves over by itself the first time the app opens on that device, so open the app once on the Mac where you typed it.' },
    { kind: 'try', head: 'Press Apply', set: { coa_card: 'card' }, text: 'Press <b>Apply</b> on the card.', target: 'coa.apply',
      until: S => S.coa_card === 'applied', ok: 'The plan changes now: Thursday’s ride is 45m and Saturday’s run 1h 15m. The card says Applied.',
      robot: [['act', 'coa.apply']] },
    { kind: 'look', head: 'Applied, with one Undo', shot: 'coa-03-applied',
      text: 'After <b>Apply</b> the card shows a green tick and <b>Applied</b>, and one <b>Undo</b> button. The changes show everywhere your plan shows: Today, Sessions, At a glance and the calendar.',
      hint: 'They are also listed in Settings › Plan changes, with the reason “Coach:” and the Coach’s headline.' },
    { kind: 'try', head: 'Press Undo', set: { coa_card: 'applied' }, text: 'Press <b>Undo</b>.', target: 'coa.undo',
      until: S => S.coa_card === 'undone', ok: 'All the card’s changes are put back at once. If you changed one of those sessions again in the meantime, Undo says so and changes nothing.',
      robot: [['act', 'coa.undo']] },
    { kind: 'look', head: 'When a rule says no', set: { coa_card: 'broken' }, target: 'coa.rule',
      text: 'If a change breaks a rule, for example a run on Friday, your rest day, or more minutes than the week was planned, the card says so in one plain orange line. <b>Apply</b> is not offered; you can only close the card.',
      hint: 'A week over its planned time says: Not allowed: that week would go over its planned time (… of … min). To add minutes the card must take the same from another session that week. It never touches a past day or a session you logged or marked missed.' },
    { kind: 'check', head: 'When does your plan change?', text: 'The Coach shows a card, Change to your plan. When does your plan change?',
      answers: ['As soon as the card appears', 'Only when you press Apply, and Undo puts it back', 'When you press Cancel'], right: 1,
      ok: 'Right. Cancel leaves the plan as it is; Apply makes the changes; Undo puts them back, unless the session was changed again since.' },
  ],
});
