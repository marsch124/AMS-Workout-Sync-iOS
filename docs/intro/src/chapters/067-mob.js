/* Chapter 6c — Mobility and strength (2.14 to 2.17). Sources: MobilityStrengthView (page, week rows, Change N weeks, Cancel, Done, the result line,
   the entry in Changes to the plan), SettingsView (the row), Neighbours / NeighbourDoneLine (the grey Ticked from … lines, Log it),
   NeighbourRules.tickedLine, LoadViews (the two grey count lines), SPECIFICATION "New in 2.14 … 2.17". Every figure is invented. */
const MOB_WEEKS = [['Week 13 · Mon 21 Sep', 'Mobility Mon · Wed · Fri', 'Strength Mon → Tue · Wed → Thu', '4h 30m → 5h 30m'],
  ['Week 14 · Mon 28 Sep', 'Mobility Mon · Wed · Fri', 'Strength Mon → Tue · Wed → Thu', '4h 45m → 5h 45m'],
  ['Week 15 · Mon 5 Oct', 'Mobility Mon · Wed · Fri', 'Strength Mon → Tue · + Thu', '3h 40m → 5h 25m']];
const MOB_TICKS = [['morning', 'Tue 15 Sep', 'mobility', 'Mobility: hips, hamstrings, calves, upper back', '25m', 'Ticked from Magic Morning', 'Magic Morning noted 25 minutes of stretching, so the session took those minutes.'],
  ['workouts', 'Mon 14 Sep', 'strength', 'Strength: gym session', '35m', 'Ticked from Workout Companion', 'Workout Companion noted a finished workout on this iPhone.'],
  ['garmin', 'Thu 10 Sep', 'strength', 'Strength: gym session', '40m', 'Ticked from Garmin', 'Your watch recorded a strength activity of 10 minutes or more.']];
const mobWeeks = () => `<div class="k-card" data-t="mob.weeks">${MOB_WEEKS.map(w => `<div class="mob-wk"><b class="k-small">${esc(w[0])}</b><span class="mob-mob">${esc(w[1])}</span><span class="mob-str">${esc(w[2])}</span><span class="mob-grey">${esc(w[3])}</span></div>`).join('')}</div>`;
CHAPTER({
  id: 'mob',
  title: 'Mobility and strength',
  icon: 'mobility',
  needs: 'A plan that lives in the app. For ticking by itself: Magic Morning for mobility, Workout Companion (iPhone) for strength, or a Garmin key.',
  gives: 'You can put 30 minutes of mobility on Monday, Wednesday and Friday and strength on Tuesday and Thursday into your plan in one press, undo it in one press, and have the sessions tick themselves.',
  start: () => ({ device: 'phone', part: 'settings', screen: 'mob.settings', mob_cancel: false, mob_done: false, mob_undone: false, mob_seen: [], mob_open: '' }),
  screens: {
    'mob.settings': S => `<h1 class="k-h1">Settings</h1><span class="mob-cap">Your plan</span>
      <div class="k-card">${K.nav('Mobility and strength', 'mob.open', { t: 'mob.row', sub: 'Mobility Mon · Wed · Fri, strength Tue · Thu, 30 min each' })}${K.nav('Drill cards', 'mob.other')}${K.nav('Favourite sessions', 'mob.other')}${K.nav('Changes to the plan', 'mob.changes', { t: 'mob.chrow', sub: S.mob_done && !S.mob_undone ? '1 so far' : '0 so far' })}</div>`,
    'mob.page': S => `<div class="mob-top">${K.btn(S.mob_done ? 'Done' : 'Cancel', S.mob_done ? 'mob.finish' : 'mob.cancel', { quiet: true, t: 'mob.cancel' })}<b>Mobility and strength</b><span></span></div>
      <span class="mob-grey" style="font-size:12px">Mobility every Monday, Wednesday and Friday, strength every Tuesday and Thursday — 30 min each, from tomorrow to your race. Your plan’s own strength sessions move to Tuesday and Thursday with their exercises; a week with only one gets a second on Thursday. Race week keeps mobility only.</span>
      ${S.mob_done ? `<span class="mob-ok" data-t="mob.result">Done: 9 mobility sessions added, 5 strength sessions moved, 1 added. Undo it all under Changes to the plan.</span>` : mobWeeks()}
      ${S.mob_done ? '' : `<div style="margin-top:4px">${K.btn('Change 3 weeks', 'mob.change', { main: true, t: 'mob.change' })}</div>`}`,
    'mob.changes': S => `${K.back('Settings', 'mob.back', { t: 'mob.back' })}<h1 class="k-h1">Changes to the plan</h1>
      ${S.mob_done ? `<div class="k-card" data-t="mob.entry"><span class="k-line"><b class="k-small" style="color:var(--i-plan)">CHANGED</b><span class="k-muted k-small">16 Sep, 09:10</span>${S.mob_undone ? '<span class="k-muted k-small">Undone</span>' : `<button class="mob-undo" data-act="mob.undo" data-t="mob.undo">Undo</button>`}</span>
        <b>Mobility and strength days</b><span class="mob-grey">10 sessions added, 5 moved</span></div>` : '<p class="k-muted">No changes yet. Open a session, tap More, then Change.</p>'}`,
    'mob.sess': S => `<h1 class="k-h1">Ticked sessions</h1><span class="mob-grey">Press a session to read the grey line that shows under it on Today and on its own page.</span>
      ${MOB_TICKS.map(t => `<button class="mob-row" data-act="mob.seen" data-arg="${t[0]}" data-t="mob.t-${t[0]}"><span class="k-line">${K.sport(t[2])}<span class="k-col"><span class="k-muted k-small">${t[1]}</span><b>${esc(t[3])}</b>${K.chip(t[4])}</span>${K.done()}</span>
        <span class="mob-grey">${esc(t[5])}</span>${S.mob_seen.includes(t[0]) ? `<span class="k-small">${esc(t[6])}</span>` : ''}</button>`).join('')}`,
    'mob.offer': S => `<h1 class="k-h1">Today</h1><div class="mob-row">
      <span class="k-line">${K.sport('strength')}<span class="k-col"><span class="k-muted k-small">Wed 16 Sep</span><b>Strength: gym session</b></span></span>
      <span class="k-line"><span class="mob-grey" data-t="mob.offerline">Done in Workout Companion at 07:40 · 35 min</span><button class="mob-small" data-act="mob.note" data-t="mob.logit">Log it</button></span></div>`,
    'mob.prog': S => `<h1 class="k-h1">Progress</h1><div class="k-card mob-load" data-t="mob.load"><b>Load</b><span class="mob-grey">Stretching: 4 of the last 7 mornings</span>
      <span class="mob-grey" data-t="mob.mobline">Mobility: 3 from Magic Morning · 1 by hand</span><span class="mob-grey" data-t="mob.strline">Strength: 3 of 4 this month</span></div>`,
  },
  sheets: {
    'mob.ask': S => `<h3>Undo this change?</h3><p class="k-muted">The mobility sessions and the added strength sessions are taken out again, and the moved strength sessions go back to their days. What you have logged since stays.</p>
      <div class="k-foot">${K.btn('Keep it', 'mob.keep', { t: 'mob.keep' })}${K.btn('Undo', 'mob.yes', { main: true, t: 'mob.yes' })}</div>`,
  },
  actions: {
    'mob.open'(a, S) { S.screen = 'mob.page'; },
    'mob.cancel'(a, S) { S.mob_cancel = true; S.screen = 'mob.settings'; },
    'mob.change'(a, S) { S.mob_done = true; },
    'mob.finish'(a, S) { S.screen = 'mob.settings'; },
    'mob.changes'(a, S) { S.screen = 'mob.changes'; },
    'mob.back'(a, S) { S.screen = 'mob.settings'; },
    'mob.undo'(a, S) { S.sheet = 'mob.ask'; },
    'mob.keep'(a, S) { S.sheet = null; },
    'mob.yes'(a, S) { S.mob_undone = true; S.sheet = null; },
    'mob.seen'(a, S) { if (!S.mob_seen.includes(a)) S.mob_seen.push(a); },
    'mob.note'() { toast('Log it is the fallback: it logs the session with the note’s minutes.'); },
    'mob.other'() { toast('This row has its own chapter.'); },
  },
  steps: [
    { kind: 'look', head: 'A row in Settings',
      text: 'In Settings, under the heading <b>Your plan</b>, stands the row <b>Mobility and strength</b>, the first of them. Its grey line reads “Mobility Mon · Wed · Fri, strength Tue · Thu, 30 min each”.',
      hint: 'It puts 30 minutes of mobility and strength into your plan, week by week, from tomorrow to the race.', real: 'Settings › Your plan' },
    { kind: 'try', head: 'Open the page', target: 'mob.row', text: 'Press <b>Mobility and strength</b>.', until: S => S.screen === 'mob.page',
      ok: 'The page opens, with <b>Cancel</b> at the top left. On a Mac, Escape is Cancel.', robot: [['act', 'mob.open']] },
    { kind: 'look', head: 'The page itself', shot: 'mob-01-page',
      text: 'The page has <b>Cancel</b> at the top left and its words below: mobility every Monday, Wednesday and Friday, strength every Tuesday and Thursday, 30 minutes each, from tomorrow to your race. When there is nothing to change it says so, as here (“There are no weeks ahead in the plan to change.”), and has no button.' },
    { kind: 'look', head: 'Week by week, what will change', set: { screen: 'mob.page' }, target: 'mob.weeks',
      text: 'Each week has a row: <b>Mobility Mon · Wed · Fri</b>, then <b>Strength Mon → Tue · Wed → Thu</b> (or <b>+ Thu</b> for a second session added), and the week’s time before → after. The arrow means moved; the plus means added.',
      hint: 'Mobility is easy, so Friday stays a rest day. Race week keeps mobility only.' },
    { kind: 'try', head: 'Cancel changes nothing', set: { screen: 'mob.page' }, target: 'mob.cancel', text: 'Press <b>Cancel</b>.', until: S => S.mob_cancel,
      ok: 'The page closes and your plan is exactly as it was. Nothing changes until the one full-colour button is pressed.', robot: [['act', 'mob.cancel']] },
    { kind: 'try', head: 'Change the weeks', set: { screen: 'mob.page' }, target: 'mob.change', text: 'Press <b>Change 3 weeks</b>. The number is the real count of weeks.',
      until: S => S.mob_done, ok: 'A green line says what was done. The button is gone, and Cancel has become <b>Done</b>.', robot: [['act', 'mob.change']] },
    { kind: 'try', head: 'One Undo for all of it', set: { screen: 'mob.changes', mob_done: true }, target: S => S.sheet ? 'mob.yes' : 'mob.undo',
      text: 'In <b>Changes to the plan</b> the whole change is one entry. Press <b>Undo</b>, and answer the question with <b>Undo</b>.', until: S => S.mob_undone,
      ok: 'Mobility and the added strength sessions are taken out, and moved strength goes back to its days. What you logged since stays.', robot: [['act', 'mob.undo'], ['act', 'mob.yes']] },
    { kind: 'look', head: 'Never touched', set: { screen: 'mob.page' }, target: 'mob.weeks',
      text: 'The change starts tomorrow, never today. A day you have logged or marked missed is never changed, and a day that already holds mobility gets no second one. Weeks with no strength in your plan get none.',
      hint: 'Nothing is added after the race. The change reaches your iPad and Mac through iCloud.' },
    { kind: 'try', head: 'Where a tick came from', set: { part: 'today', screen: 'mob.sess' }, target: S => ['morning', 'workouts', 'garmin'].filter(k => !S.mob_seen.includes(k)).map(k => 'mob.t-' + k)[0] || 'mob.t-morning',
      text: 'These sessions ticked themselves. Press each one and read the grey line under it.', until: S => ['morning', 'workouts', 'garmin'].every(k => S.mob_seen.includes(k)),
      ok: 'Mobility ticks from Magic Morning, strength from Workout Companion (on the iPhone) or from Garmin. The green tick still means done.', robot: [['act', 'mob.seen', 'morning'], ['act', 'mob.seen', 'workouts'], ['act', 'mob.seen', 'garmin']] },
    { kind: 'look', head: 'A strength session ticked by itself', shot: 'mob-02-ticked',
      text: 'On Today a planned strength session has its green tick and, under its card, the grey line <b>Ticked from Garmin</b>. The same grey line says <b>Ticked from Magic Morning</b> or <b>Ticked from Workout Companion</b> when the tick came from there.',
      hint: 'The next morning the card Since yesterday on Today lists such ticks too, for example Ticked from Garmin: Thu strength, 40m.' },
    { kind: 'look', head: 'The rules of ticking', set: { part: 'today', screen: 'mob.sess' },
      text: 'Only today and up to 14 days back, never a day ahead. Garmin counts a strength activity of 10 minutes or more, on any device with a Garmin key, at most every 10 minutes. A session you logged, missed or have waiting is left alone.',
      hint: 'On the iPhone, Workout Companion goes first; Garmin then finds the session done.' },
    { kind: 'look', head: 'The fallback: Log it', set: { part: 'today', screen: 'mob.offer' }, target: 'mob.logit',
      text: 'When a strength session cannot tick by itself, the grey line says <b>Done in Workout Companion at 07:40 · 35 min</b> and a small green <b>Log it</b> waits for your press.',
      hint: 'This is the rare case: normally nothing is left to press.' },
    { kind: 'look', head: 'The two lines in the Load card', shot: 'mob-03-counts',
      text: 'On Progress, near the foot of the Load card, two grey lines count: <b>Mobility: 1 from Magic Morning · 0 by hand</b> and <b>Strength: 1 of 1 this month</b>. The numbers are invented. They count; they never judge.' },
    { kind: 'look', head: 'Two grey lines on Progress', set: { part: 'progress', screen: 'mob.prog' }, target: 'mob.load',
      text: 'In the Load card on Progress stand two grey notes: <b>Mobility: 3 from Magic Morning · 1 by hand</b> and <b>Strength: 3 of 4 this month</b>. They count; they never judge, and nothing reacts to them.' },
    { kind: 'look', head: 'Taking a tick back sticks', set: { part: 'today', screen: 'mob.sess' },
      text: 'To take a tick back, open the session, press <b>More</b> and then <b>Not done after all</b>; it asks first. Its logged time is removed; your note stays. Garmin, Workout Companion and Magic Morning do not tick that session again.',
      hint: 'You can also open the session and change its log, as with any done session.' },
    { kind: 'check', head: 'What does the count include?', set: { part: 'progress', screen: 'mob.prog' }, text: 'Which sessions are in <b>Mobility: 3 from Magic Morning · 1 by hand</b>?',
      answers: ['Every logged mobility session; a missed one is not counted', 'Only the ones Magic Morning ticked', 'Planned and missed ones too'], right: 0,
      ok: 'Right. “By hand” means logged any other way. Missed sessions are not counted.' },
    { kind: 'check', head: 'You press Change, then Undo', text: 'You pressed <b>Change 3 weeks</b>, logged a mobility session on Monday, then pressed Undo. What happens to that log?',
      answers: ['It is taken out with the rest', 'It stays: what you logged since stays', 'The whole Undo is refused'], right: 1,
      ok: 'Right. Undo takes out the sessions the change made, but what you logged since stays.' },
  ],
});
