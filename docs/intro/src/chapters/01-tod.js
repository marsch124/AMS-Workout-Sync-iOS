/* Chapter 1 — Today. Everything on the first page, top to bottom. All words are the app's own (TodayView, FeelViews,
   TodayWeather, WeekSoFarStrip, MorningNumbersView, ExtraViews, SundayCardView; 2.49: TodayActions, TodayNext, WeekPace, SinceYesterday,
   ConnectionsPage GarminOldLine); the plan is the invented one (Wednesday 16 September). */
ICON['tod-unwell'] = 'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17 M9 8.5v2.4 M15 8.5v2.4 M7.8 15.8q1.05-1.5 2.1 0t2.1 0t2.1 0t2.1 0';
ICON['tod-bad'] = 'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17 M8 16.4c.9-1.6 2.2-2.4 4-2.4s3.1.8 4 2.4 M9 8.5v2.4 M15 8.5v2.4';
ICON['tod-tired'] = 'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17 M7.6 10h2.6 M13.8 10h2.6 M8.7 16c1-.8 2.1-1.2 3.3-1.2s2.3.4 3.3 1.2';
ICON['tod-ok'] = 'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17 M9 8.5v2.4 M15 8.5v2.4 M8.4 15.4h7.2';
ICON['tod-good'] = 'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17 M9 8.5v2.4 M15 8.5v2.4 M8 14.2c.9 1.7 2.3 2.6 4 2.6s3.1-.9 4-2.6';
ICON['tod-great'] = 'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17 M9 7.8v2.8 M15 7.8v2.8 M7.2 13.3h9.6c-.4 2.7-2.2 4.3-4.8 4.3s-4.4-1.6-4.8-4.3z';

const TOD_FEELS = [['unwell', 'Unwell'], ['bad', 'Bad'], ['tired', 'Tired'], ['ok', 'OK'], ['good', 'Good'], ['great', 'Great']];
const todFeelWord = f => f === 'ok' ? 'OK' : String(f).toLowerCase();

/* One column of the week card: blocks from the bottom up. [colour, height, kind, tick] */
const todBlock = ([c, h, kind, tick]) => `<span class="tod-b ${kind ? 'tod-' + kind : ''}" style="--c:var(--sp-${c});height:${h}px">${tick ? `<i>${icon('check')}</i>` : ''}</span>`;
const TOD_WEEK = [
  [['swim', 24, '', true]], [['bike', 40, '', true], ['rest', 22, 'dot', true]], [['run', 24, 'todo']], [], [['rest', 3, 'restday']],
  [['bike', 50, 'todo']], [['run', 30, 'todo']],
];
const todWeek = S => `<div class="k-card tod-card" data-act="tod.key" data-t="tod.week">
    <div class="tod-weekhead"><b>This week</b><button class="tod-key" data-act="tod.key" data-t="tod.keybtn">${S.tod_key ? 'Hide key' : 'Key'}</button></div>
    <span class="k-fig k-muted">1h 15m of 3h 40m</span>${K.bar(34, { pace: 36 })}
    <span class="tod-pace" data-t="tod.pace"><b>34 %</b> · 5m less than planned<br>35m planned today</span>
    <div class="tod-cols">${TOD_WEEK.map(col => `<div class="tod-col">${col.length && col[0][2] === 'restday' ? '<span class="tod-rest"></span>' : col.map(todBlock).join('')}</div>`).join('')}</div>
    <div class="tod-days">${['M', 'T', '<b>W</b>', 'T', 'F', 'S', 'S'].map(d => `<span>${d}</span>`).join('')}</div>
    ${S.tod_key ? `<div class="tod-keyrow" data-t="tod.keyrows">
      <span><i class="tod-swatch" style="--c:var(--sp-run)"></i>Done</span><span><i class="tod-swatch tod-todo" style="--c:var(--sp-run)"></i>To do</span><span><i class="tod-swatch tod-missed" style="--c:var(--sp-run)"></i>Missed</span>
      <span><i class="tod-swatch tod-dot" style="--c:var(--sp-rest)"></i>Extra, outside the plan</span><span><i class="tod-swatch" style="--c:var(--sp-rest);height:3px"></i>Rest day</span></div>` : ''}
    <span class="tod-next" data-t="tod.weeknext">Next: mark done anything you did; time you missed is gone, and a new week starts on Mon 21 Sep.</span>
  </div>`;

const todSession = (S, label = 'Run', title = 'Easy run + 4x20 s strides', why = true, chips = ['35m', 'Z2'], sport = 'run', act = true, t = 'tod.ses', done = false) =>
  `<${act ? 'button' : 'div'} class="k-card tod-card" ${act ? `data-act="tod.open" data-t="${t}"` : ''}>
    <span class="k-line">${done ? K.done() : K.sport(sport)}<span class="k-col tod-words"><span class="k-sportword k-sp-${sport}">${label}</span>
      <b class="tod-title">${esc(title)}</b>${why ? '<span class="k-muted k-small">Why: easy aerobic — builds your base without costing much.</span>' : ''}
      <span class="k-line">${chips.map(c => K.chip(c)).join('')}</span></span></span></${act ? 'button' : 'div'}>`;

const todWeather = `<span class="k-muted k-small" data-t="tod.weather">10° · feels 6° · breezy 5 m/s · rain likely 15–16<br>Light until 19:05</span>`;

const todSoFar = `<div class="k-card" data-t="tod.sofar"><span class="tod-head">WEEK SO FAR</span>
    ${[['bike', 'Bike', '42m of 1h 50m', 38], ['run', 'Run', '0m of 1h 15m', 0], ['swim', 'Swim', '33m of 35m', 94]].map(([s, n, f, p]) =>
      `<span class="tod-srow" style="--c:var(--sp-${s});--ink:var(--ink-${s})"><span class="k-line">${icon(s)}<b>${n}</b><span class="k-muted k-small">${f}</span></span>
        <span class="tod-sbar"><i style="width:${p}%"></i></span></span>`).join('')}</div>`;

const todExtraCard = x => `<button class="k-card tod-card" data-act="tod.note" data-t="tod.extracard">
    <span class="k-line"><span class="k-sport k-sp-rest">${icon('walk')}</span><span class="k-col tod-words"><span class="tod-ex">EXTRA · WALK</span>
    <b class="tod-title">${esc(x.what || 'Walk')}</b><span class="k-line">${K.chip(dur(x.min))}${x.train ? `<span class="k-chip">${icon('counts')}Counts as training</span>` : ''}</span></span></span></button>`;

const todGarmin = `<button class="tod-g" data-act="tod.plate" data-t="tod.garmin">
    <span class="tod-gline"><span>HRV </span><b>64</b><span class="k-oktext"> (+3)</span> · <span>Sleep </span><b>7h 20m</b> · <span>Resting pulse </span><b>47</b><span class="k-oktext"> (−2)</span> · <span>Body Battery </span><b>71</b></span>
    <span class="tod-gdot"><i></i>Garmin · this morning, read 07:12</span></button>`;

/* 2.49: one line for what you just did (TodayActions). Undo only where it would do exactly what the line says. */
const TOD_ACTS = {
  done: ['Marked done: Wed run, 35m', null],
  typed: ['Marked done: Wed run, 40m', 'to take it back, open the session and tap “Not done after all”'],
  missed: ['Marked missed: Wed run', 'to change it, open the session and tap “Log it after all”'],
};
const todAct = S => !TOD_ACTS[S.tod_act] ? '' : `<div class="tod-act" data-t="tod.act"><span><b>${TOD_ACTS[S.tod_act][0]}</b> <span class="k-muted">·${TOD_ACTS[S.tod_act][1] ? ' ' + TOD_ACTS[S.tod_act][1] : ''}</span></span>${TOD_ACTS[S.tod_act][1] ? '' : '<button class="tod-undo" data-act="tod.undo" data-t="tod.undo">Undo</button>'}</div>`;

/* 2.49: Since yesterday — what the app did by itself, on the first opening of the day, on this device. */
const todSince = S => !S.tod_since ? '' : `<div class="k-card tod-since" data-t="tod.since">
    <div class="tod-weekhead"><span class="k-col" style="gap:0;flex:1"><span class="tod-sincecap">SINCE YESTERDAY</span><span class="k-muted k-small">What happened without a tap on this device.</span></span>
      <button class="tod-key tod-plan" data-act="tod.sinceclose" data-t="tod.sinceclose">Close</button></div>
    <span class="k-small">Ticked from Garmin: Tue bike, 42m.</span>
    <span class="k-small">A suggestion closed without your answer, so your plan stayed as it was: Thu run: 40 → 30 min, easy.</span>
    <span class="tod-next">Next: this list goes when you tap Close, or by itself at midnight.</span></div>`;

/* 2.49: Garmin switched on but not read for over 24 hours. */
const todGarminOld = `<button class="tod-line tod-gold" data-act="tod.conn" data-t="tod.gold">Garmin not read since Saturday. Tap to see why.</button>`;

CHAPTER({
  id: 'tod',
  title: 'Today',
  icon: 'today',
  needs: 'One tap in the morning if you want to say how you feel. Nothing else: Today fills itself from your plan.',
  gives: 'The whole day on one page: how you feel, the week so far, today’s session with its weather, what you missed, and tomorrow.',
  start: () => ({ device: 'phone', part: 'today', screen: 'tod.today', sheet: null,
    tod_feel: null, tod_changing: false, tod_from: null, tod_key: false, tod_extras: [], tod_garmin_line: false, tod_plateseen: false,
    tod_note: '', tod_noting: false, tod_what: '', tod_dur: '', tod_count: 'no', tod_tried: false, tod_sunday: true, tod_back: false,
    tod_act: null, tod_since: false, tod_gold: false, tod_connseen: false }),
  screens: {
    /* The top of Today, in the app's order: heading, morning line, the question, the week card, today's session and its weather,
       extras, the Garmin line, Week so far. */
    'tod.today': S => {
      const slim = !!S.tod_feel && !S.tod_noting;
      return `
      <div class="tod-toprow"><h1 class="k-h1">Today</h1></div>
      ${todSince(S)}
      ${S.tod_from && S.tod_feel ? `<span class="tod-line" data-t="tod.line">Feeling <b>${todFeelWord(S.tod_feel)}</b> — from ${esc(S.tod_from)}</span>
        <span class="k-line"><span class="k-muted k-small" data-t="tod.fromnote">Answered in ${esc(S.tod_from)} — change it there.</span><button class="tod-unwellbtn" data-act="tod.feel" data-arg="unwell" data-t="tod.unwellhere">Unwell</button></span>`
        : ''}
      ${S.tod_garmin_line ? todGarmin : ''}
      ${S.tod_gold ? todGarminOld : ''}
      ${!S.tod_from ? `<div class="k-card ${slim ? 'tod-slim' : ''}" data-t="tod.ask">${slim ? '' : '<b class="k-small">How do you feel?</b>'}
        <div class="tod-faces">${slim ? '<b class="k-small tod-q">How do you feel?</b>' : ''}${TOD_FEELS.map(([id, w]) => `<button class="tod-face tod-f-${id} ${S.tod_feel === id ? 'tod-on' : ''}" data-act="tod.feel" data-arg="${id}" data-t="tod.f:${id}" title="${w}" aria-label="${w}">${icon('tod-' + id)}${slim ? '' : `<span>${w}</span>`}</button>`).join('')}</div>
        ${S.tod_noting && S.tod_feel ? `<b class="k-small">Anything to add?</b>${K.input('tod_note', S, { ph: 'A few words, like slept badly or sore legs', t: 'tod.notefield' })}
          <div class="tod-noterow">${K.btn('Skip', 'tod.skip', { t: 'tod.skip' })}${K.btn('Save', 'tod.savenote', { main: true, t: 'tod.savenote' })}</div>` : ''}
        ${S.tod_feel && !S.tod_noting && S.tod_note ? `<button class="tod-comment" data-act="tod.reopen" data-t="tod.comment">“${esc(S.tod_note)}”</button>` : ''}</div>` : ''}
      ${todAct(S)}
      ${todWeek(S)}
      ${todSession(S, undefined, undefined, true, S.tod_act === 'done' || S.tod_act === 'typed' ? [S.tod_act === 'typed' ? '40m' : '35m', 'Z2'] : undefined, 'run', true, 'tod.ses', S.tod_act === 'done' || S.tod_act === 'typed')}
      ${todWeather}
      ${S.tod_extras.length ? `<span class="tod-grey">Extra, outside the plan</span>${S.tod_extras.map(todExtraCard).join('')}` : ''}
      ${todSoFar}`;
    },
    /* A session's own page, opened from the card. */
    'tod.session': S => `
      ${K.back('Today', 'tod.back', { t: 'tod.back' })}
      <span class="k-line">${K.sport('run', { size: 40 })}<span class="k-col tod-words"><span class="k-sportword k-sp-run">Run</span><span class="k-muted">Wednesday 16 September</span></span></span>
      <b class="tod-title">Easy run + 4x20 s strides</b>
      <span class="k-muted k-small">Why: easy aerobic — builds your base without costing much.</span>
      <span class="k-line">${K.chip('35m')}${K.chip('Z2')}</span>
      <p class="k-muted k-small">Logging a session has its own chapter.</p>`,
    /* Further down Today: the Sunday card, earlier days, the Extra workout pill, Week so far, then tomorrow. */
    'tod.lower': S => `
      ${S.tod_sunday ? `<div class="tod-sun" data-t="tod.sunday"><div class="tod-sunhead"><div class="k-line"><span class="k-small"><b>NEXT WEEK</b></span><button data-act="tod.close" data-t="tod.close">Close</button></div>
          <span><span class="tod-sunbig">6</span> <b>sessions</b> &nbsp; <b>4h 55m</b></span></div>
        ${[['Mon', 'swim', 'Easy swim, steady', '40m'], ['Tue', 'bike', 'Steady aerobic ride', '1h 00m'], ['Wed', 'run', 'Easy run', '35m']].map(([d, s, t, l]) =>
          `<div class="tod-sunrow"><span class="tod-sunday">${d}</span>${K.sport(s)}<span class="k-col" style="gap:0"><b class="k-small">${t}</b><span class="k-muted k-small">${l}</span></span></div>`).join('')}
          <span class="tod-next tod-sunnext">Next: this card closes by itself on Mon 21 Sep at 08:00; the sessions are in your plan either way.</span></div>` : ''}
      <span class="tod-grey" data-t="tod.behind">Earlier days, not marked</span>
      <span class="tod-next" data-t="tod.earlynext">Next: open each one and tap Done if you did it, Missed if not; left alone, the oldest leaves this list on Thu 17 Sep.</span>
      <div class="k-card"><span class="k-line">${K.sport('swim')}<span class="k-col tod-words"><span class="k-sportword k-sp-swim">Swim</span>
        <b class="tod-title">Easy technique: 4x50 drill, then 6x50 smooth</b><span class="k-line">${K.chip('Wed 9 Sep')}${K.chip('30m')}${K.chip('Z1-Z2')}</span></span></span></div>
      <div class="tod-toprow" style="justify-content:flex-end"><button class="tod-pill" data-act="tod.extraopen" data-t="tod.extra">${icon('plus')}Extra workout</button></div>
      ${todSoFar}
      <div class="tod-toprow"><span class="tod-tomtab" data-t="tod.tomorrow">TOMORROW</span></div>
      <div class="tod-tom" style="margin-top:-6px">${todSession(S, 'Bike', 'Steady aerobic ride, flat to rolling', false, ['1h 00m', 'Z2'], 'bike', true, 'tod.tomses')}</div>`,
  },
  sheets: {
    'tod.notwell': S => `<h3>Not well?</h3>
      <button class="tod-nwrow" data-act="tod.note"><b>Stop sign</b><span>Chest pain, unusual breathlessness, dizziness, a racing or uneven heartbeat. Opens the stop sign; nothing is paused until you tap its button.</span></button>
      <button class="tod-nwrow" data-act="tod.note"><b>I’m ill</b><span>A cold, fever or stomach bug. Opens the illness questions and the steps back.</span></button>
      <div class="k-foot">${K.btn('Done', 'sheet.close', { main: true })}</div>`,
    'tod.extraform': S => `<h3>Extra workout</h3>
      <div class="k-field"><label>What kind of thing</label><span class="k-chip">${icon('walk')}Walk</span></div>
      <div class="k-field"><label for="in-tod_what">What it was</label>${K.input('tod_what', S, { ph: 'e.g. Dog walk along the river', t: 'tod.what' })}</div>
      <div class="k-field"><label for="in-tod_dur">Duration</label>${K.input('tod_dur', S, { ph: 'e.g. 35', num: true, w: 80, t: 'tod.dur' })}</div>
      <span class="k-muted k-small">Just a number means minutes. Or 1:15, 1h20, 90min.</span>
      <div class="k-field"><label>Counts as training?</label>${K.seg([['no', 'No'], ['yes', 'Yes']], S.tod_count, 'tod.count', 'tod.countseg')}</div>
      <span class="k-muted k-small">${S.tod_count === 'yes' ? 'Yes — count it as training' : 'No — it does not add load'}</span>
      ${S.tod_tried && !S.tod_what && !S.tod_dur ? `<div class="k-band k-fail">${icon('alert')}<span>Give it at least a duration — "35", or 1:15 — or a word about what it was.</span></div>` : ''}
      <div class="k-foot">${K.btn('Cancel', 'sheet.close')}${K.btn('Save', 'tod.save', { main: true, t: 'tod.save' })}</div>`,
    'tod.plate': S => `<h3>Garmin, this morning</h3>
      <span class="tod-gdot"><i></i>From this morning · read 07:12 from Garmin</span>
      <div class="tod-plate k-list">
        ${[['HRV overnight', '64 ms', '(+3)', 'Normal 61 over 13 days'], ['Sleep last night', '7h 20m', '', 'Normal 7h 06m over 13 days'], ['Resting pulse', '47 bpm', '(−2)', 'Normal 49 over 13 days'],
          ['Body Battery on waking', '71', '', 'Normal 68 over 9 days'], ['Stress yesterday', '28', '', 'Normal 31 over 13 days']].map(([n, v, d, norm]) =>
          `<div class="k-card"><span class="k-line"><span class="k-muted">${n}</span><b class="k-fig">${v}</b><span class="k-oktext k-small">${d}</span></span><span class="k-muted k-small">${norm}</span></div>`).join('')}
      </div>
      <span class="k-muted k-small">Shown only. These numbers never change your plan.</span>
      <div class="k-foot">${K.btn('Done', 'tod.plateclose', { t: 'tod.platedone', main: true })}</div>`,
    'tod.conn': S => `<h3>Connections</h3>
      <span class="k-muted k-small">Everything the app reads from outside, and when it last did.</span>
      <div class="k-card"><span class="k-line"><span class="tod-warn">${icon('alert')}</span><b>Garmin</b></span>
        <span class="k-muted k-small">Last read Mon 14 Sep</span><span class="k-muted k-small">Not read for over a day. The app reads again by itself.</span></div>
      <span class="k-muted k-small">The other sources follow on the same page. Connections has its own chapter.</span>
      <div class="k-foot">${K.btn('Done', 'tod.connclose', { t: 'tod.conndone', main: true })}</div>`,
  },
  actions: {
    'tod.feel'(arg, S) { S.tod_feel = arg; S.tod_changing = false; if (arg === 'unwell') { S.tod_noting = false; S.sheet = 'tod.notwell'; } else S.tod_noting = true; },
    'tod.savenote'(arg, S) { S.tod_note = String(S.tod_note).trim(); S.tod_noting = false; },
    'tod.skip'(arg, S) { S.tod_noting = false; },
    'tod.reopen'(arg, S) { S.tod_noting = true; },
    'key'(key, S) { if (key === 'Escape' && S.tod_noting) S.tod_noting = false; },
    'tod.key'(arg, S, el) { S.tod_key = !S.tod_key; },
    'tod.open'(arg, S) { S.screen = 'tod.session'; S.tod_back = false; },
    'tod.back'(arg, S) { S.screen = 'tod.today'; S.tod_back = true; },
    'tod.close'(arg, S) { S.tod_sunday = false; },
    'tod.extraopen'(arg, S) { S.sheet = 'tod.extraform'; },
    'tod.count'(arg, S) { S.tod_count = arg; },
    'tod.save'(arg, S) {
      S.tod_tried = true;
      const m = /^(\d+)(?::(\d+))?/.exec(String(S.tod_dur).trim());
      const minutes = m ? (m[2] !== undefined ? Number(m[1]) * 60 + Number(m[2]) : Number(m[1])) : 0;
      if (!minutes && !String(S.tod_what).trim()) return;
      S.tod_extras.push({ what: String(S.tod_what).trim(), min: minutes, train: S.tod_count === 'yes' });
      S.sheet = null; S.screen = 'tod.today';
    },
    'tod.plate'(arg, S) { S.sheet = 'tod.plate'; },
    'tod.plateclose'(arg, S) { S.sheet = null; S.tod_plateseen = true; },
    'tod.undo'(arg, S) { S.tod_act = null; },
    'tod.sinceclose'(arg, S) { S.tod_since = false; },
    'tod.conn'(arg, S) { S.sheet = 'tod.conn'; S.tod_connseen = true; },
    'tod.connclose'(arg, S) { S.sheet = null; },
    'tod.note'() { toast('This one has its own chapter. Here, follow the yellow ring.'); },
  },
  steps: [
    { kind: 'look', head: 'Today, from the top down', shot: 'tod-01-morning',
      text: 'Today is the page the app opens on. At the top: the heading, the white card <b>How do you feel?</b> with six faces, the first one red, then the <b>This week</b> card, today’s run and, under it, one grey line of weather.',
      hint: 'The week card says <b>0 % · 1h 20m less than planned</b> and, apart from it, <b>35m planned today</b>. Its grey Next: line says what to do. You never have to do anything here.' },
    { kind: 'try', head: 'Answer the morning question', target: 'tod.f:good',
      text: 'Under the heading a card asks <b>How do you feel?</b> Press <b>Good</b>.',
      until: S => S.tod_feel === 'good', ok: 'The face stays, framed and filled pale in its own light green, and the card stays open with a new question, Anything to add? You can leave it for the next step.', robot: [['act', 'tod.feel', 'good']],
      real: 'Today, top', hint: 'Six faces, each in its own colour: Unwell, Bad, Tired, OK, Good, Great. Answered once a day: a press on another face later replaces it. It is never written into the plan. With suggestions on, two poor mornings in a row (Bad or Tired) can bring a card; there is no score.' },
    { kind: 'try', head: 'Unwell opens Not well?', target: 'tod.f:unwell',
      text: 'The first face is <b>Unwell</b>, in red, with a wavy mouth. Press it.',
      until: S => S.tod_feel === 'unwell' && S.sheet === 'tod.notwell', ok: 'Unwell is kept as today’s answer, and the page <b>Not well?</b> opens with two rows, Stop sign and I’m ill. Unwell is always one press away, on the small row too.',
      robot: [['act', 'tod.feel', 'unwell']], real: 'Today › How do you feel? › Unwell',
      hint: 'The next chapter takes the two rows one by one. The slim row then shows Unwell framed.' },
    { kind: 'try', head: 'Add a few words to your answer', set: { tod_feel: 'good', tod_noting: true }, target: S => S.tod_noting ? (S.tod_note ? 'tod.savenote' : 'tod.notefield') : 'tod.comment',
      text: 'After a face, the card asks <b>Anything to add?</b> Type a few words, like “slept badly”, and press <b>Save</b>. <b>Skip</b> leaves it empty; on a Mac, Escape does the same.',
      until: S => !S.tod_noting && S.tod_note === 'slept badly', ok: 'The card shrinks to one slim row of small faces without words, and under it inside the card the words show in grey, in quotes. Press them and the field opens again.',
      robot: [['in', 'tod_note', 'slept badly'], ['act', 'tod.savenote']], real: 'Today › How do you feel?',
      hint: 'The words are kept with your answer in your own iCloud, never in the plan. The app gives no advice about them.' },
    { kind: 'try', head: 'Open the key under This week', target: 'tod.keybtn', set: { tod_feel: 'good' },
      text: 'The card draws the week: a column a day, a block a session. Press <b>Key</b> to see what the blocks mean.',
      until: S => S.tod_key, ok: 'Solid = done, lighter = to do, then missed; dotted = an extra outside the plan, a flat line = a rest day. Pressing the card does the same.',
      robot: [['act', 'tod.key']], real: 'Today › This week › Key',
      hint: 'The grey notch on the bar is where the plan expects your week to stand now.' },
    { kind: 'look', head: 'How the week stands', shot: 'tod-03-week-so-far',
      text: 'At the top right of <b>This week</b>: the share done, <b>34 %</b>, and <b>5m less than planned</b> (or <b>more than planned</b>, or <b>on track</b> within 5 minutes). Today’s run counts only once you mark it done or missed, so <b>35m planned today</b> stands apart.',
      hint: 'When the week is less than planned, a grey line ends the card: what to do, and that time you missed is gone. A new week starts on Monday.' },
    { kind: 'look', head: 'The weather line under a run', shot: 'tod-02-session-weather',
      text: 'Right under the Run card, one grey line gives the forecast for the hours of the run (or of daylight, if the plan has no start time), and when it gets dark: here “10° · feels 6° · breezy 5 m/s · rain likely 15–16” and “Light until 19:05”. It shows only for an outdoor session, never for a pool swim, strength or a rest day.',
      hint: 'The first time, iOS asks to use your place while the app is open. Say no, or have no network, and the line is simply not there. Settings › Weather switches it off.' },
    { kind: 'look', head: 'Week so far, per sport', shot: 'tod-05-lower',
      text: 'The card <b>WEEK SO FAR</b> lists each sport the plan has this week: its mark, its name, and the time done of the time planned right beside it, like “Bike 42m of 1h 50m”. The slim bar is the sport’s full colour where it is done and pale where it is to come. Just above the card stands the small <b>+ Extra workout</b> pill.',
      hint: 'Extras that count as training add to the done time of their own sport, never to what is planned.' },
    { kind: 'try', head: 'Take back a one-tap Done', set: { tod_feel: 'good', tod_act: 'done' }, target: 'tod.undo',
      text: 'You pressed <b>Done · 35m</b> on the run. Above the week card one line now says <b>Marked done: Wed run, 35m</b>, with <b>Undo</b>. Press <b>Undo</b>.',
      until: S => !S.tod_act, ok: 'The line is gone and the run is to do again: the 35 minutes are taken off.',
      robot: [['act', 'tod.undo']], real: 'Today, and the session’s own page',
      hint: 'Each line stays for the rest of the day, on this device only. A newer tap on the same session takes the older line’s place.' },
    { kind: 'look', head: 'When there is no Undo', shot: 'tod-11-undo',
      text: 'One line per thing you did today, under How do you feel? <b>Marked done</b> and <b>Moved</b> have <b>Undo</b>. <b>Marked missed: Mon swim</b> has none: <b>to change it, open the session and tap “Log it after all”</b>. <b>You kept your plan</b> says the card is closed and listed in Settings › Suggestions.',
      hint: 'Undo comes only when it would do just what the line says. After you typed your own time, the line says: to take it back, open the session and tap “Not done after all”.' },
    { kind: 'look', head: 'Since yesterday, on the real page', shot: 'tod-12-since',
      text: 'At the very top, <b>SINCE YESTERDAY</b>: “What happened without a tap on this device.” Here two ticks, from Garmin and from Workout Companion, a suggestion that closed without your answer, a way-back step that ended, a change from another device, and the Coach’s Sunday check-in.',
      hint: 'At most six lines, then “and 2 more”. Its Next: line says the list goes when you tap Close, or by itself at midnight.' },
    { kind: 'try', head: 'Since yesterday', set: { tod_feel: 'good', tod_since: true }, target: 'tod.sinceclose',
      text: 'The first time you open Today each day, a small card <b>SINCE YESTERDAY</b> lists what the app did by itself: here a tick from Garmin and a card that closed without your answer. Read it, then press <b>Close</b>.',
      until: S => !S.tod_since, ok: 'The card is put away for today. With nothing to list, it does not come at all.',
      robot: [['act', 'tod.sinceclose']], real: 'Today, top',
      hint: 'It is kept per device: what you saw happen on the iPhone still shows once on the iPad.' },
    { kind: 'look', head: 'Sunday evening: next week', set: { screen: 'tod.lower', tod_feel: 'good' }, target: 'tod.sunday',
      text: 'If you switched it on in Settings › Reminders, a blue card <b>NEXT WEEK</b> appears from Sunday evening until Monday morning: the number of sessions and their time, then a row for each with its weekday, sport mark, title and length.',
      hint: 'Its last line says it closes by itself on Monday at 08:00. <b>Close</b>, at the top right, puts it away sooner.' },
    { kind: 'look', head: 'Earlier days, not marked', set: { screen: 'tod.lower', tod_feel: 'good', tod_sunday: false }, target: ['tod.behind', 'tod.earlynext'],
      text: 'Sessions of the last seven days with no answer stand under <b>EARLIER DAYS, NOT MARKED</b>, each with its day as the first chip, like “Wed 9 Sep”. A grey <b>Next:</b> line says what to do and on which day the oldest leaves the list. A session left unmarked counts as missed.',
      hint: 'You can still open one and tap Done if you did it. Before 2.49 this list was called Behind you, not recorded.' },
    { kind: 'look', head: 'The foot of Today', shot: 'tod-07-foot',
      text: 'Near the foot: the small <b>+ Extra workout</b> pill on a line of its own at the right, directly above the <b>WEEK SO FAR</b> card. Here it is the last thing on Today; when tomorrow has a session, the <b>TOMORROW</b> block follows under it.',
      hint: 'Since 2.35 there is no Not well? at the foot. The way in is the face Unwell at the top. A session’s own page still has the grey pill at its foot.' },
    { kind: 'try', head: 'Add an extra workout', set: { screen: 'tod.lower', tod_feel: 'good' }, target: S => S.sheet ? (!S.tod_what ? 'tod.what' : !S.tod_dur ? 'tod.dur' : 'tod.save') : 'tod.extra',
      text: 'Above the <b>WEEK SO FAR</b> card stands a small <b>Extra workout</b> pill. Press it, say what it was (“Dog walk”), type <b>35</b> for the minutes, and press <b>Save</b>.',
      until: S => S.tod_extras.length === 1, ok: 'Back on Today, a card under “Extra, outside the plan” shows the walk with its 35m. It sits outside the plan: the plan does not change.',
      robot: [['act', 'tod.extraopen'], ['in', 'tod_what', 'Dog walk'], ['in', 'tod_dur', '35'], ['act', 'tod.save']],
      real: 'Today › Extra workout',
      hint: 'Press Save with nothing typed and a red line asks for at least a duration, or a word about what it was.' },
    { kind: 'try', head: 'Garmin’s numbers from this morning', set: { tod_feel: 'good', tod_garmin_line: true }, target: S => S.sheet ? 'tod.platedone' : 'tod.garmin', only: 'a device with a Garmin key saved',
      text: 'With a Garmin key saved (Settings › Garmin), a grey line under the heading gives HRV, Sleep, Resting pulse and Body Battery. HRV and Resting pulse have how far they sit from your own normal in brackets. Press the line.',
      until: S => !!S.tod_plateseen, ok: 'A small plate shows each number with your own normal, and says the numbers are shown only and never change your plan. Done closes it.',
      robot: [['act', 'tod.plate'], ['act', 'tod.plateclose']],
      hint: 'The plate lists HRV overnight, Sleep last night, Resting pulse, Body Battery on waking and Stress yesterday. Pull Today down to read the plan again.' },
    { kind: 'look', head: 'Garmin’s line under the heading', shot: 'tod-13-garmin-old', only: 'a device with a Garmin key saved',
      text: 'Under <b>Today</b>: HRV, Sleep, Resting pulse and Body Battery, then a small line with the Garmin dot. When Garmin was not read for over a day, one more grey line says so: here <b>Garmin not read since Saturday. Tap to see why.</b>',
      hint: 'The picture mixes invented states to show both lines at once.' },
    { kind: 'try', head: 'Garmin not read for a day', set: { tod_feel: 'good', tod_gold: true }, target: S => S.sheet ? 'tod.conndone' : 'tod.gold', only: 'a device with a Garmin key saved',
      text: 'When Garmin is on but was not read for over a day, a grey line under the heading says so, like <b>Garmin not read since Saturday. Tap to see why.</b> Press it.',
      until: S => S.tod_connseen && !S.sheet, ok: 'Connections opened, with Garmin’s last good read and the reason in one line. Done brings you back to Today.',
      robot: [['act', 'tod.conn'], ['act', 'tod.connclose']], real: 'Today › the Garmin line › Settings › Connections' },
    { kind: 'check', head: 'You answered in another app', set: { tod_from: 'Magic Morning', tod_feel: 'good' },
      text: 'You answered the morning question in Magic Morning. You open Today. What does it show?',
      answers: ['The question again, to be answered a second time', 'A grey line “Feeling good — from Magic Morning” and no question; you change it in Magic Morning', 'Nothing about your answer at all'], right: 1,
      ok: 'Right. The answer is taken over, the question is not asked twice, and the grey words under it say where to change it. The iPad and the Mac say the same.' },
    { kind: 'check', head: 'Undo after you typed your time', set: { tod_feel: 'good', tod_act: 'typed' },
      text: 'You opened Log details and typed 40 minutes. Today says <b>Marked done: Wed run, 40m</b>. How do you take it back?',
      answers: ['Press Undo on Today', 'Open the session and tap Not done after all', 'Wait until midnight'], right: 1,
      ok: 'Right. Undo only takes back a one-tap Done. A log with your own figures goes back with Not done after all on its page.' },
  ],
});
