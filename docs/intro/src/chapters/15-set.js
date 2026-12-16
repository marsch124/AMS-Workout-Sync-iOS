/* Chapter 15 — Settings and the guide, as 2.51 (140) has them. Settings from top to bottom (Away, My week shape, Reminders, Connections, Your plan is safe,
   then Your plan, Your zones, Extra workouts, Race and kit, Photos, Weather, the two neighbour apps, Colours and shapes, This app), Connections with its marks,
   How this works (The basics, Everything else, Signs in this app starting with Today), What's new and the version, the course row,
   Favourites settings (arranging by drag), and what the system can do with the app (Siri, Spotlight; D.12).
   Every word is the app's own (SettingsView, ConnectionsPage, Guide, GuideContent, FavouritesSettingsView, AppIntents, SystemWords). Figures are invented. */
const SET_ROWS = {
  away: ['Away', 'Off — for a trip: say what you will have there', 'Tell the app about a trip, so sessions you cannot do there are marked.', 'Reminders and away'],
  weekshape: ['My week shape', 'Long ride Sat · long run Sun · rest Mon', 'The days of your long ride, your long run and your rest day.', ''],
  reminders: ['Reminders', 'Off — evening, Sunday, missed session', 'Three notices made on your phone.', 'Reminders and away'],
  conn: ['Connections', '1 needs you', 'Everything the app reads from outside, one mark each, and when it last read it. Garmin, Claude, Apple Health, Calendar and Dropbox are set up from here.', 'this chapter, Garmin and Health, Claude'],
  safe: ['Your plan is safe', 'In iCloud · safety copy from today', 'Says whether your plan is kept outside this device, with proof; it opens the page Where your plan is kept.', 'Where your plan lives'],
  mobility: ['Mobility and strength', 'Mobility Mon · Wed · Fri, strength Tue · Thu, 30 min each', 'Adds mobility on Monday, Wednesday and Friday and strength on Tuesday and Thursday, 30 minutes each, to the plan.', ''],
  drills: ['Drill cards', '24 swim, strength and mobility cards — a drawing and three steps each', 'Cards with a drawing and three steps for swim drills, strength and mobility.', ''],
  favs: ['Favourite sessions', '3 saved — fill the New session page in one tap', 'The sessions you saved, in your order, arranged by drag; Save as favourite is on a session\u2019s page.', 'A session\u2019s page, and this chapter'],
  changes: ['Changes to the plan', '4 so far', 'Every change to the plan, each with its Undo.', 'Sessions, and The Plan page'],
  suggest: ['Suggestions', 'On — the app suggests, you decide', 'The rule book\u2019s suggestions on Today, on or off.', 'Suggestions and Not well?'],
  planmaker: ['Make a new plan', 'A draft of a new season beside your plan — you switch when you choose', 'Opens the page Plan maker. Once a draft exists the row reads Your new plan (draft). It shows only while your plan lives in this app.', 'The Plan page'],
  sleepneed: ['Sleep need', '6h a night — your setting', 'Your own sleep need, used by Body › Sleep debt. The page offers Garmin\u2019s estimate and 5h to 9h; it is the same on every device.', 'Body'],
  extras: ['1 logged', 'Walks, yoga, breathing — everything outside the plan, newest first', 'Every extra workout you logged, newest first.', 'Logging a session'],
  race: ['Race', 'Your plan for the day, fuel and kit list', 'Your race page.', 'Race day, shoes and bikes'],
  gear: ['Shoes and bikes', 'Kilometres on each, counted from your logged sessions', 'The kilometres on each pair and bike.', 'Race day, shoes and bikes'],
  photos: ['0 photos · 0.0 MB', 'On this phone only, and in the iPhone\u2019s own backup. Not in iCloud, not in Dropbox.', 'The photographs kept with sessions. Its page has Save all, which writes them into one zip, and Bring in a zip, which takes one back.', 'Logging a session'],
  weather: ['Weather and daylight on Today', 'For an outdoor session: the forecast and when it gets dark. Your place is asked only when Today first needs it, and only a rounded place, about 10 km wide, is sent.', 'A switch for the weather and daylight on Today. It is on until you switch it off.', 'Today'],
  neighbours: ['Today\u2019s session is shared', 'This app also tells Deck Mate and PARAGON today\u2019s session: its sport, length and whether it is done, and this week\u2019s hours. Nothing else.', 'Switches the sharing with your two neighbour apps.', 'Garmin and Health'],
  colours: ['Colours and shapes', 'The key to the week card. Also one tap away: tap the This week card on Today.', 'The key to the week card: solid done, lighter to do, hatched missed, dotted an extra outside the plan, a dash for a rest day, and the colour of each sport.', 'Today'],
};
const SET_GROUPS = {
  'set.l1': [['', ['away', 'weekshape', 'reminders', 'conn', 'safe']], ['Your plan', ['mobility', 'drills', 'favs', 'changes', 'suggest', 'planmaker']]],
  'set.l2': [['Your zones', ['sleepneed']], ['Extra workouts', ['extras']], ['Race and kit', ['race', 'gear']], ['Photos', ['photos']], ['Weather', ['weather']]],
  'set.l3': [['Your two neighbour apps', ['neighbours']], ['Colours and shapes', ['colours']]],
};
const SET_SIGNS = {
  tick: 'Green tick: done — on a session card, on a block of the week card, and on the Done button that marks it done. It means done and nothing else.',
  main: 'Full green Done · 45m under today\u2019s session: marks it done exactly as planned, in one tap.',
  week: 'Week line, such as 1h 15m of 3h 40m · 5m less than planned: done of planned, then less than, more than or as planned so far.',
  chev: 'Chevron with a word, such as Show sports or 3 more notes: it unfolds more in place; the chevron turns down while it is open.',
  sugg: 'Card marked SUGGESTION with a grey Why: line: a suggestion; nothing changes until you tap. The solid blue button changes your plan, the outlined one keeps it.',
  note: 'Orange exclamation circle: a gentle note; nothing is wrong. The same mark on Connections means not read lately, nothing for you to do.',
};
const SET_SIGNLIST = ['tick', 'main', 'week', 'chev', 'sugg', 'note'];
/* Settings › Connections (ConnectionsPage.swift, Connections.swift): name, mark, lines. Invented, as the page's own sample. */
const SET_CONN = [
  ['garmin', 'Garmin', 'note', ['Last read Sat 12 Dec', 'Garmin did not answer. The app tries again by itself.']],
  ['claude', 'Claude', 'needs', ['Last answered Tue 15 Dec', 'Your Anthropic account has no credit left. Add credit at Anthropic.']],
  ['icloud', 'iCloud · plan, diary and Coach chat between your devices', 'fine', ['Same on all devices, today 08:45']],
  ['health', 'Apple Health', 'fine', ['Last read today 07:51']],
  ['weather', 'Weather', 'off', ['Off. Switch it on in Settings › Weather.']],
  ['gym', 'Gym sessions from Workout Companion', 'fine', ['Last read Mon 14 Dec']],
  ['dropbox', 'Dropbox', 'off', ['Off. Tap this row to switch it on.']],
  ['calendar', 'Calendar · your Training calendar', 'fine', ['Last written today 07:12']],
  ['reminders', 'Reminders', 'fine', ['On']]];
const SET_CONN_GO = { garmin: 1, claude: 1, icloud: 1, health: 1, gym: 1, dropbox: 1, calendar: 1, reminders: 1 };
const setMark = m => m === 'fine' ? K.mark('ok') : m === 'needs' ? K.mark('fail') : m === 'note' ? `<span class="set-note">${icon('alert')}</span>` : '';
const setConnRows = S => SET_CONN.map(r => S.set_read && r[0] === 'garmin' ? ['garmin', 'Garmin', 'fine', ['Last read today 08:50']] : r);
const setConnSum = S => { const rows = setConnRows(S), n = rows.filter(r => r[2] === 'needs').length, o = rows.filter(r => r[2] === 'note').length;
  return n ? (n === 1 ? '1 needs you' : n + ' need you') : o ? o + ' not read lately. Nothing to do.' : 'All read fine'; };
const SET_FAVS = [
  { id: 'f1', sport: 'bike', what: 'Aerobic ride, steady Z2', sub: '1h 00m · Z2 · Bike' },
  { id: 'f2', sport: 'run', what: 'Easy run', sub: '40m · Z1–Z2 · Run' },
  { id: 'f3', sport: 'swim', what: 'Drills and 6 x 200', sub: '45m · Z2 · Swim' }];
const SET_FOUND = [
  ['Wed 16 Sep · Run · 35 min', 'Easy run + 4x20 s strides · To do'], ['Sat 19 Sep · Bike · 1 h 5 min', 'Steady aerobic ride · To do'],
  ['Sun 20 Sep · Run · 40 min', 'Easy run, flat route · To do'], ['Mon 14 Sep · Swim · 35 min', 'Technique: 8x50 drills + 6x100 easy · Done']];
const SET_PHRASES = [['What’s my session today in Triathlon', 'Today: Run, 35 min.'], ['What’s my session tomorrow in Triathlon', 'Tomorrow is a rest day.'],
  ['Log today’s run as done in Triathlon', 'Done: Run · 35 min'], ['How is my week in Triathlon', 'This week: 1 h 16 min done of 3 h 40 min planned.']];

CHAPTER({
  id: 'set',
  title: 'Settings and the guide',
  icon: 'strength',
  needs: 'Nothing. Settings is where every part of the app keeps its switches and lists.',
  gives: 'You know what each Settings row is for, where to read the guide and the version, and what Siri and Spotlight can do.',
  start: () => ({ part: 'settings', screen: 'set.l1', set_pick: '', set_seen: [], set_favs: structuredClone(SET_FAVS), set_rm: '', set_q: '', set_said: '', set_read: false, set_fold: false }),
  screens: {
    /* A part of the Settings list. Pressing a row says what is behind it. */
    'set.l1': S => setList(S, 'set.l1', true), 'set.l2': S => setList(S, 'set.l2', false), 'set.l3': S => setList(S, 'set.l3', false),
    'set.guide': S => `
      ${K.back('Settings', 'set.back')}
      <b class="set-title">How this works</b>
      <button class="k-nav set-course" data-act="set.course" data-t="set.course"><span class="k-navw"><span>Course: learn it with a practice screen</span></span></button>
      <span class="k-muted k-small">Every part of the app in one picture and a few lines. A number on a picture belongs to the line with the same number.</span>
      <span class="k-cap set-green">The basics</span>
      <p class="set-part">Today</p>
      <p class="set-part">A session\u2019s page</p>
      <p class="set-part">Logging a session</p>
      <p class="set-part">Suggestions and away</p>
      <p class="set-part">Not well</p>
      <p class="set-part" data-t="set.signsh">Signs in this app</p>
      <button class="k-nav" data-act="set.fold" data-t="set.fold"><span class="k-navw"><span>Everything else · 42 parts</span></span>${icon(S.set_fold ? 'down' : 'right')}</button>
      ${S.set_fold ? '<p class="set-part">What this app is</p><p class="set-part">Where the plan lives</p><p class="set-part">Where your plan is kept</p><span class="k-muted k-small">…and the rest of the 42 parts. It folds again at each visit.</span>' : ''}`,
    'set.signs': S => `
      ${K.back('Settings', 'set.back')}
      <p class="set-part">Signs in this app</p>
      <b class="k-small">On Today</b>
      <span class="k-small k-muted">Press each sign to read its one meaning.</span>
      ${SET_SIGNLIST.map(k => `<button class="set-sign ${S.set_seen.includes(k) ? 'set-on' : ''}" data-act="set.sign" data-arg="${k}" data-t="set.sign:${k}">${[
        `<span>${K.done()}</span><span class="k-small">The white tick in a green circle</span>`,
        `<span class="set-mainword">Done · 45m</span><span class="k-small">The full green button in the card</span>`,
        `<span class="set-weekword">1h 15m of 3h 40m</span><span class="k-small">The week line</span>`,
        `<span class="set-chevword">Show sports ${icon('right')}</span><span class="k-small">A chevron with a word</span>`,
        `<span class="set-suggword">SUGGESTION</span><span class="k-small">The small blue label on a card</span>`,
        `<span class="set-note">${icon('alert')}</span><span class="k-small">The orange exclamation circle</span>`][SET_SIGNLIST.indexOf(k)]}</button>`).join('')}
      ${S.set_said ? `<div class="k-card"><span class="k-small">${esc(SET_SIGNS[S.set_said])}</span></div>` : ''}
      <span class="k-muted k-small">${S.set_seen.length} of 6 read</span>
      <button class="k-nav" data-act="set.fold" data-t="set.signsmore"><span class="k-navw"><span>Signs on the other pages · 38</span></span>${icon('right')}</button>`,
    'set.new': S => `
      ${K.back('Settings', 'set.back')}
      <b class="set-title">What’s new</b>
      <div class="k-card"><b>2.51 (140)</b><span class="k-muted k-small">16 December 2026</span>
        <b class="k-small">Today, simpler still: one morning strip, Tomorrow in one line, and Next: only when it matters</b>
        <span class="k-small">Today · Morning strip: Changed. Before: five lines in two blocks, the weather under the session card, then the Garmin figures and a line Garmin · this morning. Now: one strip of three lines under the sessions: the weather, the light, and HRV · Sleep · Pulse · Battery.</span>
        <span class="k-small">Today · Tomorrow: Changed. Before: a TOMORROW tab and each of tomorrow\u2019s full session cards at the foot of Today. Now: one line on a pale blue ground, for example Tomorrow Run 35m; a tap unfolds the cards in place.</span></div>
      <div class="k-card"><b>2.50.1 (139)</b><span class="k-muted k-small">16 December 2026</span>
        <b class="k-small">Today is tighter: four rows that held one button each are gone, and the empty gap is fixed</b>
        <span class="k-small">Today · Done: Changed. Before: the green Done · 35m stood on its own row under today\u2019s session card. Now: it sits inside the card, in the bottom right corner beside 35m and Z2. Same one tap.</span>
        <span class="k-small">Today · Not well: Changed. Before: on the way back from an illness, the small Not well button had its own row. Now: it sits on the title row, at the right of Today.</span>
        <span class="k-small">Today · Extra minutes: Changed. Before: +31m extra under Show sports. Now: +31m in extra workouts, outside the plan.</span>
        <span class="k-small">Today · Empty gap: Fixed. Before: an empty suggestion box took room under How do you feel?, about two rows. Now: it takes no room when it has nothing to say.</span></div>
      <div class="k-card"><b>2.50 (138)</b><span class="k-muted k-small">15 December 2026</span>
        <b class="k-small">Simpler everywhere: six tabs, your session first, one week line, one note at a time, and More for the rest</b>
        <span class="k-small">Today · One note at a time: Changed. Before: up to 13 cards could stand on Today at once. Now: they stand under the week card, only the most important is open, and the others wait behind a chevron, for example 3 more notes.</span>
        <span class="k-small">Settings · Connections: Changed. Before: Garmin, Claude, Apple Health, Calendar and Dropbox each had a row on Settings. Now: you reach them from Connections, and Your plan is safe says whether your plan is kept outside this device.</span></div>
      <div class="k-card"><b>2.49.1 (132)</b><span class="k-muted k-small">14 December 2026</span>
        <b class="k-small">A missed main session is never offered again</b>
        <span class="k-small">Suggestions · Missed main session: Removed. Before: when you had missed two or three days with a starred main session in them, a card offered to do that session on a later day in place of an easy one (for example Tue bike → Thu). Now: this card never comes. A missed session is gone for ever.</span></div>
      <div class="k-card"><b>2.49 (131)</b><span class="k-muted k-small">14 December 2026</span>
        <b class="k-small">A way back that follows your days away, one Undo line, a Connections page and plainer words</b>
        <span class="k-small">Settings · Connections, Read all again: New. A button reads every source at once. The page itself starts nothing; it only shows what the app last knew.</span></div>
      <div class="k-card"><b>2.48.1 (130)</b><span class="k-muted k-small">14 December 2026</span>
        <b class="k-small">Upcoming starts today</b>
        <span class="k-small">The four numbers: Upcoming is now smaller and Missed larger by the same amount; All is unchanged.</span></div>
      <div class="k-card"><b>2.13 (89)</b><span class="k-muted k-small">26 November 2026</span>
        <b class="k-small">The gym folder now lives in your AMS Triathlon Training folder</b>
        <span class="k-small">Body and Settings › Garmin · Changed: the folder AMS Workout Companion app to Garmin no longer sits at the top of iCloud Drive. The card before the choice and Settings › Garmin › Gym sessions now say where it is: iCloud Drive › Documents › 03 Home › 02 IT › 01 SW › AMS Triathlon Training. The button is still Choose the folder.</span></div>
      <div class="k-card"><b>2.12 (88)</b><span class="k-muted k-small">26 November 2026</span>
        <b class="k-small">The gym folder has a new name, and the words around it say the Workout Companion app</b>
        <span class="k-small">Body and Settings › Garmin · Changed: the card before the choice says: Your gym sessions come from the Workout Companion app. Tap Choose folder and pick AMS Workout Companion app to Garmin in iCloud Drive — once. Settings › Garmin › Gym sessions says: From the Workout Companion app, as on your Garmin Board; In iCloud Drive: AMS Workout Companion app to Garmin; and the button Choose the folder. Once chosen, it shows that folder’s name.</span></div>
      <div class="k-card"><b>2.10 (86)</b><span class="k-muted k-small">26 November 2026</span>
        <b class="k-small">Colours on Body, a comment with How do you feel?, and clearer words for the gym folder</b>
        <span class="k-small">Body · Changed: every card has its own colour. Now: its name, bars and marks take that colour, on a pale ground of the same colour; the figures stay in the text colour, and a card’s opened page takes its colour too. Body Battery, the heading and the range buttons stay raspberry.</span>
        <span class="k-small">Today · New: a comment with How do you feel? Now: a press on a face keeps the face, and the card asks Anything to add? with a field, Save and Skip. The comment shows under the morning line in grey, in quotes; a press on it opens the card again. It is kept with your answer in your own iCloud, never in the plan, and it brings no advice.</span>
        <span class="k-small">Body · Changed: before the gym folder is chosen, the card says where the gym sessions come from and what to press, once.</span></div>
      <div class="k-card"><b>2.9 (85)</b><span class="k-muted k-small">26 November 2026</span>
        <b class="k-small">Body gets the Garmin Board’s missing cards: training load, fitness, gym sessions, workouts this month, sleep debt, weight, energy and water</b>
        <span class="k-small">Body · New: a part Training under the tiles. Now: under the tiles a small heading Training with four cards, in the look of the tiles. Where: Body, under the tiles.</span>
        <span class="k-small">Body · New: Sleep debt. Now: the 7 nights against what you need, seven slim bars each with a thin grey outline behind it for that night’s need, and a page with each night. Shown only: sleep never leads to a suggestion, and it is never red.</span></div>
      <div class="k-card"><b>2.8 (84)</b><span class="k-muted k-small">25 November 2026</span>
        <b class="k-small">Forty-one things you picked: Body in more depth, reminders, away mode, a race page, notes beside a log, Garmin on a done session, and Claude on your week</b>
        <span class="k-small">Today and reminders · New: Week so far. A card above Tomorrow: for each sport of the plan this week, the time done of the time planned (1h 20m of 2h 30m) with a slim bar. Done is the sport’s full colour, the rest pale.</span>
        <span class="k-small">Body · New: Share. A raspberry button near the foot of Body turns the page into one picture, in the look you see now, and hands it to the share sheet. It leaves the app only if you choose a place there.</span></div>
      <span class="k-muted k-small">Every version stays on this page, newest first.</span>`,
    /* Settings › Connections. */
    'set.conn': S => `
      ${K.back('Settings', 'set.back')}
      <b class="set-title">Connections</b>
      <span class="k-muted k-small">Everything the app reads from outside, and when it last did. Tap a row with › to set it up.</span>
      ${setConnRows(S).map(r => `<div class="k-card set-conn" data-t="set.conn:${r[0]}"><span class="k-line"><b class="k-small" style="flex:1">${esc(r[1])}</b>${SET_CONN_GO[r[0]] ? icon('right') : ''}</span>
        ${r[3].map((l, i) => `<span class="k-line k-small ${i && r[2] === 'needs' ? 'k-failtext' : 'k-muted'}">${i === 0 ? setMark(r[2]) : ''}<span>${esc(l)}</span></span>`).join('')}</div>`).join('')}
      <button class="k-btn k-main k-full" data-act="set.readall" data-t="set.readall"><span>Read all again</span></button>
      <span class="k-cap">The marks</span>
      <div class="k-card" data-t="set.marks">
        <span class="k-line k-small">${K.mark('ok')}<span>Read fine.</span></span>
        <span class="k-line k-small">${setMark('note')}<span>Not read lately, or a hiccup that passes. Nothing for you to do.</span></span>
        <span class="k-line k-small">${K.mark('fail')}<span>Cannot read. Needs you: the line says what to do.</span></span></div>`,
    /* Settings › Favourite sessions. */
    'set.fav': S => `
      <div class="k-top">${K.btn('Done', 'set.done', { quiet: true })}<b class="set-title">Favourite sessions</b><span class="k-sp"></span></div>
      <div class="set-blue"><b style="font-size:19px">${S.set_favs.length === 1 ? '1 favourite' : S.set_favs.length + ' favourites'}</b><span class="k-small">Kept for the New session page, and on all your devices.</span></div>
      <div class="k-card">${S.set_favs.map((f, i) => `<div class="k-dragrow set-fav" data-drag="set_favs" data-i="${i}">
        <button class="k-grip" data-grip aria-label="Drag to arrange" data-t="set.grip:${f.id}">${icon('grip')}</button>
        ${K.sport(f.sport, { size: 26 })}
        <span class="set-favw"><b class="k-small">${esc(f.what)}</b><span class="k-muted k-small">${esc(f.sub)}</span>
          <span class="set-btns">${K.btn('Rename', 'set.rename', { t: 'set.rename:' + f.id })}${K.btn('Remove', 'set.remove', { arg: f.id, danger: true, t: 'set.remove:' + f.id })}</span></span></div>`).join('')}</div>
      <span class="k-muted k-small">Drag the three lines to put your favourites in order. The first is shown first on the New session page.</span>`,
    /* What the system can do with the app. */
    'set.system': S => `
      <h1 class="k-h1">Siri and Spotlight</h1>
      <span class="k-cap">Siri</span>
      <div class="k-col" style="gap:5px">${SET_PHRASES.map((p, i) => `<button class="k-btn set-say" data-act="set.say" data-arg="${i}" data-t="set.say:${i}"><span>${esc(p[0])}</span></button>`).join('')}</div>
      ${S.set_said ? `<div class="k-card"><span class="k-cap">Siri says</span><b class="k-small">${esc(S.set_said)}</b></div>` : ''}
      <span class="k-cap">Spotlight</span>
      ${K.input('set_q', S, { ph: 'Search', t: 'set.search' })}
      ${S.set_q.trim().length > 1 ? SET_FOUND.filter(r => (r[0] + ' ' + r[1]).toLowerCase().includes(S.set_q.trim().toLowerCase()))
        .map((r, i) => `<button class="set-res" data-act="set.open" data-t="set.res:${i}"><b class="k-small">${esc(r[0])}</b><span class="k-muted k-small">${esc(r[1])}</span></button>`).join('') || '<span class="k-muted k-small">No session found.</span>' : '<span class="k-muted k-small">Type a sport, a weekday or a word of a title.</span>'}`,
  },
  sheets: {
    'set.removeq': S => `<h3>Remove this favourite?</h3><span>Sessions already in your plan stay as they are.</span>
      <div class="k-foot">${K.btn('Keep it', 'sheet.close')}${K.btn('Remove', 'set.removeok', { danger: true, t: 'set.removeok' })}</div>`,
  },
  actions: {
    'set.back'() { toast('Settings has its own page; here the ring shows the way.'); },
    'set.pick'(a, S) { S.set_pick = a; },
    'set.guide'(a, S) { S.screen = 'set.guide'; },
    'set.new'(a, S) { S.screen = 'set.new'; },
    'set.course'() { toast('The course opens in your browser, outside the app.'); },
    'set.fold'(a, S) { S.set_fold = !S.set_fold; },
    'set.sign'(a, S) { S.set_said = a; if (!S.set_seen.includes(a)) S.set_seen.push(a); },
    'set.done'() { toast('Done closes the page. Escape does the same on a Mac.'); },
    'set.rename'() { toast('Rename asks for a new name, then Save or Cancel.'); },
    'set.remove'(a, S) { S.set_rm = a; S.sheet = 'set.removeq'; },
    'set.removeok'(a, S) { S.set_favs = S.set_favs.filter(f => f.id !== S.set_rm); S.sheet = null; },
    'set.say'(a, S) { S.set_said = SET_PHRASES[Number(a)][1]; },
    'set.open'() { toast('A tap opens that session.'); },
    'set.conn'(a, S) { S.screen = 'set.conn'; },
    'set.readall'(a, S) { S.set_read = true; },
  },
  steps: [
    { kind: 'look', head: 'Settings, from the top', shot: 'set-01-top',
      text: 'The top has five rows: <b>Away</b>, <b>My week shape</b>, <b>Reminders</b>, <b>Connections</b> and <b>Your plan is safe</b>. Under them comes the heading <b>Your plan</b>: <b>Mobility and strength</b>, <b>Drill cards</b>, <b>Favourite sessions</b>, <b>Changes to the plan</b>, <b>Suggestions</b> and <b>Make a new plan</b>.',
      hint: 'Garmin, Claude, Apple Health, Calendar and Dropbox have no rows here any more: they are inside Connections. Your plan is safe is taught in Where your plan lives.', real: 'Settings, the last tab on the bar' },
    { kind: 'try', head: 'Press a row to learn what it is', text: 'Press <b>Your plan is safe</b>. Under the list, a card says what is behind the row and which chapter teaches it.',
      set: { screen: 'set.l1' }, target: 'set.row:safe', until: S => S.set_pick === 'safe',
      ok: 'It says whether your plan is kept outside this device, with proof, and opens the page Where your plan is kept. Where your plan lives teaches it.', robot: [['act', 'set.pick', 'safe']] },
    { kind: 'look', head: 'Zones, extra workouts, race, photos', shot: 'set-02-middle',
      text: 'Further down, each under its own heading: <b>Your zones</b> (your LTHR, CSS and weight) with <b>Sleep need</b>, <b>Extra workouts</b> (for example 1 logged), <b>Race and kit</b> with <b>Race</b> and <b>Shoes and bikes</b>, and <b>Photos</b>: on this phone only, not in iCloud and not in Dropbox. Its page has <b>Save all</b> and <b>Bring in a zip</b>.',
      hint: 'Taught in Tests, zones and steadiness; Body; Logging a session; Race day, shoes and bikes. Just above Your zones a grey line may speak of going back to Excel; it shows only for a plan that lives in the app.' },
    { kind: 'look', head: 'Weather, neighbours, colours', shot: 'set-06-foot',
      text: '<b>Weather and daylight on Today</b> is a switch, on until you switch it off. <b>Your two neighbour apps</b> says <b>Today\u2019s session is shared</b>. <b>Colours and shapes</b> shows the key to the week card (Done, To do, Missed, Extra, Rest day, and each sport\u2019s colour), also one tap away: tap the This week card on Today.',
      hint: 'Taught in Today and Garmin and Health.' },
    { kind: 'look', head: 'Connections: everything read from outside', shot: 'set-08-connections',
      text: 'Settings › Connections: everything the app reads from outside, and when it last did. <b>Tap a row with › to set it up.</b> Here Garmin has an orange circle, <b>Last read Sat 12 Dec</b>, and tries again by itself. Claude has a red dot and says what to do. iCloud and Apple Health have a green dot. Weather is <b>Off</b>.',
      hint: 'The picture shows five rows; the real page goes on with Gym sessions, Dropbox, Calendar and Reminders, and Notes on an iPhone. Garmin, Claude, Apple Health, Calendar and Dropbox are set up here. Off rows say Tap this row to switch it on. Under the rows: the green <b>Read all again</b>, then <b>The marks</b>.', real: 'Settings › Connections' },
    { kind: 'try', head: 'Open Connections and read all again', set: { screen: 'set.l1' },
      text: 'Under Reminders, the row <b>Connections</b> says how things stand: here <b>1 needs you</b>. Press it, then press <b>Read all again</b> at the foot of the rows.',
      target: S => S.screen === 'set.conn' ? 'set.readall' : 'set.row:conn', until: S => S.set_read,
      ok: 'Every source is read once more. Garmin now says Last read today 08:50 with a green dot. Claude still has its red dot: only you can add credit.',
      hint: 'Opening the page reads nothing; it shows what the app last knew. Only Read all again asks every source at once.',
      robot: [['act', 'set.conn'], ['act', 'set.readall']], real: 'Settings › Connections' },
    { kind: 'look', head: 'The marks, one meaning each', set: { screen: 'set.conn' }, target: 'set.marks',
      text: 'Under the button, <b>The marks</b>: a green dot is read fine; the orange circle with an exclamation mark is not read lately or a hiccup that passes, nothing for you to do; a red dot needs you, and the red line says what to do. <b>Off</b> in words means switched off, with where to switch it on.',
      hint: 'The Settings row reads All read fine, 1 needs you, or 2 not read lately. Nothing to do. When Garmin was not read for over a day, one of Today\u2019s notes says Garmin not read since Saturday. Tap to see why.; the tap opens this page in a sheet with Done.' },
    { kind: 'check', head: 'An orange circle on Garmin', text: 'Connections shows the orange circle with an exclamation mark on the Garmin row. What do you do?',
      answers: ['Type the Garmin key again at once', 'Nothing: it is not read lately, and the app reads again by itself', 'Switch Garmin off'], right: 1,
      ok: 'Right. Orange means nothing for you to do; the line says what the app does next. Only a red dot needs you, and its line says what to do.' },
    { kind: 'look', head: 'The foot of Settings',
      text: 'Under the heading <b>This app</b>: <b>How this works</b>, <b>The course</b> and <b>What\u2019s new</b>. The course has no arrow: it opens in your browser, outside the app, and its line says so. What\u2019s new reads the version under its name, here AMS Triathlon Training 2.51 (140).',
      hint: 'On an iPad and a Mac the word Keys at the foot of the side list shows every key.', real: 'Settings, at the foot' },
    { kind: 'try', head: 'Open How this works', text: 'Press <b>How this works</b>.', set: { screen: 'set.l3' }, target: 'set.row:guide', until: S => S.screen === 'set.guide',
      ok: 'The first row is the course. Then comes The basics, six parts, each with a picture of the real screen and a few short lines; the last is Signs in this app. A row Everything else · 42 parts opens the rest in place.', robot: [['act', 'set.guide']] },
    { kind: 'try', head: 'Open Everything else', text: 'Press <b>Everything else · 42 parts</b>.', set: { screen: 'set.guide' }, target: 'set.fold', until: S => S.set_fold,
      ok: 'The other parts unfold in place. They fold again each time you open the guide, so The basics stay short.', robot: [['act', 'set.fold']] },
    { kind: 'try', head: 'Read six signs', text: 'Signs in this app starts with the signs on Today. Press each of the six: the tick, the Done button, the week line, the chevron with a word, the SUGGESTION label and the orange circle.',
      set: { screen: 'set.signs' }, target: S => SET_SIGNLIST.filter(x => !S.set_seen.includes(x)).map(x => 'set.sign:' + x)[0] || 'set.sign:tick',
      until: S => S.set_seen.length === 6, ok: 'Each sign means one thing in the whole app. The tick means done and nothing else. Signs on the other pages opens the rest in place.',
      robot: SET_SIGNLIST.map(k => ['act', 'set.sign', k]),
      real: 'How this works › Signs in this app' },
    { kind: 'try', head: 'See what is new', text: 'Press <b>What’s new</b>. Every version stands there, newest first.', set: { screen: 'set.l3' }, target: 'set.row:new', until: S => S.screen === 'set.new',
      ok: 'The newest entry, 2.51 (140), 16 December 2026, says every new, changed and fixed thing, in plain words: what was there before and what is there now.', robot: [['act', 'set.new']] },
    { kind: 'look', head: 'Your favourite sessions', shot: 'set-04-favourites',
      text: 'Settings \u203a Your plan \u203a Favourite sessions. A blue card counts them (here 3 favourites, kept for the New session page and on all your devices). Each row has three lines at the left, the session\u2019s mark, its name, length, zone and sport, and the small buttons <b>Rename</b> and <b>Remove</b>.',
      hint: 'Done is at the top left.', real: 'Settings \u203a Your plan \u203a Favourite sessions' },
    { kind: 'try', head: 'Arrange your favourites', text: 'Put your finger on the three lines at the left of <b>Drills and 6 x 200</b>, drag up over the first row and let go.',
      hint: 'Arranging is always drag and drop.', set: { screen: 'set.fav' }, target: 'set.grip:f3', until: S => S.set_favs[0].id === 'f3',
      ok: 'The first favourite is shown first on the New session page. The order follows you to your other devices.', robot: [['drag', 'set_favs', 2, 0]], real: 'Settings › Your plan › Favourite sessions' },
    { kind: 'try', head: 'Remove a favourite', text: 'Press <b>Remove</b> under <b>Easy run</b>, then <b>Remove</b> again to confirm. <b>Keep it</b> would leave it.',
      set: { screen: 'set.fav' }, target: S => S.sheet ? 'set.removeok' : 'set.remove:f2', until: S => !S.set_favs.some(f => f.id === 'f2'),
      ok: 'The favourite is gone. Sessions already in your plan stay as they are.', robot: [['act', 'set.remove', 'f2'], ['act', 'set.removeok']] },
    { kind: 'try', head: 'Siri and Spotlight', text: 'Press <b>How is my week in Triathlon</b>, then type <b>run</b> in the search field. Which phrases and results show depends on your device, and Siri needs the phone unlocked.',
      set: { screen: 'set.system' }, target: S => !S.set_said ? 'set.say:3' : 'set.search', until: S => S.set_said !== '' && S.set_q.toLowerCase().includes('run'),
      ok: 'Siri answers in one sentence. Spotlight lists sessions of the next 14 days to do and of the last 14 days done; a tap opens that session. Both are made on your device and changed by nothing you say.',
      robot: [['act', 'set.say', 3], ['in', 'set_q', 'run']], real: 'Siri and Spotlight, outside the app' },
    { kind: 'check', head: 'Log today’s run by voice', text: 'You say <b>Log today’s run as done in Triathlon</b>. When does it log anything?',
      answers: ['Even with the phone locked, for every run today', 'Phone unlocked, and exactly one run today that is still open and has a length', 'Only on an iPad'], right: 1,
      ok: 'Right. With none, two, one already done or missed, or no length, it logs nothing, changes nothing and says why.' },
  ],
});
function setList(S, id, withHead) {
  const picked = S.set_pick ? SET_ROWS[S.set_pick] : null;
  const row = key => {
    const r = SET_ROWS[key];
    if (key === 'conn') return K.nav(r[0], 'set.conn', { sub: setConnSum(S), t: 'set.row:conn' });
    if (key === 'weather') return `<div class="k-card"><b class="k-small">${esc(r[0])}</b><span class="k-muted k-small">${esc(r[1])}</span></div>`;
    return K.nav(r[0], 'set.pick', { arg: key, sub: r[1], t: 'set.row:' + key });
  };
  const extra = id === 'set.l3' ? `<span class="k-cap">This app</span>${K.nav('How this works', 'set.guide', { sub: 'Every part of the app in a picture and a few lines', t: 'set.row:guide' })}
      <button class="k-nav" data-act="set.course" data-t="set.row:course"><span class="k-navw"><span>The course</span><small>Learn the app step by step with practice screens · opens in your browser</small></span></button>
      ${K.nav('What’s new', 'set.new', { sub: 'AMS Triathlon Training 2.51 (140)', t: 'set.row:new' })}` : '';
  return `${withHead ? '<h1 class="k-h1">Settings</h1>' : ''}
    ${picked ? `<div class="k-band k-ok" data-t="set.card">${icon('info')}<span class="k-small"><b>${esc(picked[0])}</b> — ${esc(picked[2])} ${picked[3] ? 'Taught in: ' + esc(picked[3]) + '.' : ''}</span></div>` : ''}
    ${SET_GROUPS[id].map(([g, keys]) => `${g ? `<span class="k-cap">${esc(g)}</span>` : ''}${keys.map(row).join('')}`).join('')}${extra}`;
}
