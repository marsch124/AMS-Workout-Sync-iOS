/* Chapter 6c — Home Screen actions (2.24): press and hold the app's icon on the iPhone or the iPad.
   Sources: HomeActions (Core), QuickActions (App), the specification's 2.24 section. Unchanged in 2.50: the four actions and their links; amsworkoutsync://sessions now lands on Sessions (iPhone) or Plan on List (iPad). The practice session is the invented plan's Wednesday run. */
CHAPTER({
  id: 'hsa',
  title: 'Home Screen actions',
  icon: 'triathlon',
  needs: 'Nothing, except that you have opened the app once after the update. The menu is made by the app.',
  gives: 'You can reach today’s session, Done as planned, the Sessions tab and Body with one press and hold on the icon.',
  start: () => ({ device: 'phone', part: 'today', screen: 'hsa.home', hsa_menu: false, hsa_done: false, hsa_opened: '' }),
  screens: {
    'hsa.home': S => `<p class="k-muted k-small">Home Screen of the practice iPhone</p>
      <div class="hsa-grid">${['Mail', 'Maps', 'Notes', 'Clock', 'Photos', 'Weather', 'Files'].map(n => `<span class="hsa-app"><i></i><small>${n}</small></span>`).join('')}
        <button class="hsa-app hsa-ours" data-act="hsa.press" data-t="hsa.icon"><i>${icon('triathlon')}</i><small>Triathlon</small></button></div>
      ${S.hsa_menu ? `<div class="hsa-menu">
        <button class="hsa-item" data-act="hsa.pick" data-arg="today" data-t="hsa.item:today"><span class="k-col"><b>Today’s run</b><small>35 min · Easy run + 4x20 s strides</small></span>${K.sport('run', { size: 22 })}</button>
        <button class="hsa-item" data-act="hsa.pick" data-arg="done" data-t="hsa.item:done"><span class="k-col"><b>Mark run done</b><small>35 min, as planned</small></span>${icon('check')}</button>
        <button class="hsa-item" data-act="hsa.pick" data-arg="sessions" data-t="hsa.item:sessions"><span class="k-col"><b>Sessions</b><small>Tomorrow: Run, 45 min</small></span></button>
        <button class="hsa-item" data-act="hsa.pick" data-arg="body" data-t="hsa.item:body"><span class="k-col"><b>Body</b><small>Body Battery and sleep from Garmin</small></span></button>
        <span class="hsa-sys">Edit Home Screen · Share App · Remove App</span></div>` : ''}`,
    'hsa.session': S => `<h1 class="k-h1">Today</h1>
      <span class="k-line">${K.sport('run', { size: 40 })}<span class="k-col"><span class="k-sportword k-sp-run">Run</span><span class="k-muted">Wednesday 16 September</span></span></span>
      <b class="hsa-title">Easy run + 4x20 s strides</b><span class="k-line">${K.chip('35m')}${K.chip('Z2')}</span>
      ${S.hsa_done ? `<div class="k-band k-ok" data-t="hsa.logged">${K.done()}<span>Done · 35m</span></div><div class="hsa-act" data-t="hsa.line"><span><b>Marked done: Wed run, 35m</b> <span class="k-muted">·</span></span><button class="hsa-undo" data-act="hsa.undo">Undo</button></div>` : '<span class="k-muted k-small">To do.</span>'}`,
    'hsa.other': S => `<h1 class="k-h1">${esc(S.hsa_opened)}</h1><p class="k-muted">The icon’s action opened this page.</p>`,
  },
  actions: {
    'hsa.press'(a, S) { S.hsa_menu = true; },
    'hsa.undo'(a, S) { S.hsa_done = false; },
    'hsa.pick'(a, S) {
      S.hsa_menu = false;
      if (a === 'today') S.screen = 'hsa.session';
      else if (a === 'done') { S.hsa_done = true; S.screen = 'hsa.session'; }
      else { S.hsa_opened = a === 'sessions' ? 'Sessions' : 'Body'; S.screen = 'hsa.other'; }
    },
  },
  steps: [
    { kind: 'look', head: 'Press and hold the icon', set: { hsa_menu: false }, target: 'hsa.icon', only: 'iPhone and iPad',
      text: 'On the Home Screen of an iPhone or an iPad, press and hold the app’s icon. Before 2.24 only the system’s own items showed. Now up to four actions of the app stand above them. The Mac has no Home Screen, so nothing changes there.',
      hint: 'After the update the actions appear once you have opened the app once.', real: 'The Home Screen, on the app’s icon (2.24)' },
    { kind: 'try', head: 'Open the menu', text: 'Press the icon <b>Triathlon</b>. The practice copy cannot hold; a press does the same.', target: 'hsa.icon', only: 'iPhone and iPad',
      until: S => S.hsa_menu, ok: 'Four actions stand above the system’s own items: Edit Home Screen, Share App and Remove App.', robot: [['act', 'hsa.press']] },
    { kind: 'look', head: 'The first action: today’s session', set: { hsa_menu: true }, target: 'hsa.item:today', only: 'iPhone and iPad',
      text: 'It is called <b>Today’s run</b>, or Today’s swim, bike, strength or mobility, after the first session of today that is to do. The grey line gives the length and the title. When that session is done the line reads Done, when it was marked missed it reads Missed. A tap opens its page.',
      hint: 'On a rest day the action is called Today and the line reads Rest day; with nothing planned it reads Nothing planned, and a tap opens Today.' },
    { kind: 'look', head: 'Mark run done', set: { hsa_menu: true }, target: 'hsa.item:done', only: 'iPhone and iPad',
      text: 'The second action marks today’s session done as planned and opens its page, where one line offers Undo. Its grey line gives the length, like <b>35 min, as planned</b>. It shows only when that is possible now: the session is today, not done, not missed, not a rest day, has a planned length, and this device may log.',
      hint: 'It uses the same safe rule as the key in Deck Mate.' },
    { kind: 'try', head: 'Mark the run done', set: { hsa_menu: true }, target: 'hsa.item:done', text: 'Press <b>Mark run done</b>.', only: 'iPhone and iPad',
      until: S => S.hsa_done, ok: 'Today’s run is done as planned, 35m, and its page is open with the line <b>Marked done: Wed run, 35m</b> and <b>Undo</b> for the rest of the day. The tick beside Mark done in the menu is grey, because the system draws it.',
      robot: [['act', 'hsa.pick', 'done']] },
    { kind: 'look', head: 'Sessions and Body', set: { hsa_menu: true }, target: ['hsa.item:sessions', 'hsa.item:body'], only: 'iPhone and iPad',
      text: '<b>Sessions</b> opens the Sessions tab (on an iPad, the Plan row, on List). Its grey line says what tomorrow holds, like Tomorrow: Run, 45 min, or Tomorrow: Rest day; with nothing planned tomorrow it has no second line. <b>Body</b> opens the Body page, with the line Body Battery and sleep from Garmin.' },
    { kind: 'look', head: 'Where the Sessions action lands', shot: 'lst-01-sessions', only: 'iPhone and iPad',
      text: 'The action opens the Sessions page, shown here with an invented plan: the heading, the small word buttons <b>Print</b>, <b>Table</b> and <b>+ Session</b>, the search box, the lists <b>Upcoming</b> and <b>Done</b> with <b>More ▾</b> beside them (it holds Missed and All), and then the sessions by day.',
      hint: 'On an iPad the same link opens the Plan row, on List. The picture shows the top of the page.' },
    { kind: 'look', head: 'The menu keeps itself up to date', set: { hsa_menu: true }, only: 'iPhone and iPad',
      text: 'The menu is renewed by itself whenever the app opens, the plan changes, a session is marked done, and at midnight. So it is right after a session you marked done on another device, once the app opens.',
      hint: 'It is made from the same note that tells Deck Mate and PARAGON today’s session.' },
    { kind: 'check', head: 'A rest day', only: 'iPhone and iPad', text: 'Today is a rest day. What does the first action say?',
      answers: ['Today’s run', 'Today, with the grey line Rest day', 'The menu is empty'], right: 1,
      ok: 'Right. Mark done does not show on a rest day; Sessions and Body still do.' },
    { kind: 'check', head: 'Already done', only: 'iPhone and iPad', text: 'You marked today’s run done already. Which actions stand above the system items?',
      answers: ['Today’s run with the line Done, Sessions and Body; no Mark done', 'The same four as before', 'Only Body'], right: 0,
      ok: 'Right. Mark done shows only while the session is to do.' },
  ],
});
