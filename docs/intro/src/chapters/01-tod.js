/* Chapter 1 — Today, as it is in 2.51. Everything on the first page, top to bottom. All words are the app's own (TodayView, Today250,
   FeelViews, TodayWeather, MorningNumbersView, ExtraViews, SundayCardView, Core WeekLine250 and TodayCard250, TodayActions, TodayNext,
   WeekPace, SinceYesterday, GarminOldLine); the plan is the invented one (Wednesday 16 September).
   Order: the session card (Done in its corner), the morning strip (weather of the first outdoor session, light, Garmin's figures),
   How do you feel?, the week card (Key and + Extra workout on its title row, Show sports at its foot), then the notes one at a time,
   then Tomorrow in one line that unfolds (TomorrowLine251). */
ICON['tod-unwell'] = 'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17 M9 8.5v2.4 M15 8.5v2.4 M7.8 15.8q1.05-1.5 2.1 0t2.1 0t2.1 0t2.1 0';
ICON['tod-bad'] = 'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17 M8 16.4c.9-1.6 2.2-2.4 4-2.4s3.1.8 4 2.4 M9 8.5v2.4 M15 8.5v2.4';
ICON['tod-tired'] = 'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17 M7.6 10h2.6 M13.8 10h2.6 M8.7 16c1-.8 2.1-1.2 3.3-1.2s2.3.4 3.3 1.2';
ICON['tod-ok'] = 'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17 M9 8.5v2.4 M15 8.5v2.4 M8.4 15.4h7.2';
ICON['tod-good'] = 'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17 M9 8.5v2.4 M15 8.5v2.4 M8 14.2c.9 1.7 2.3 2.6 4 2.6s3.1-.9 4-2.6';
ICON['tod-great'] = 'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17 M9 7.8v2.8 M15 7.8v2.8 M7.2 13.3h9.6c-.4 2.7-2.2 4.3-4.8 4.3s-4.4-1.6-4.8-4.3z';

const TOD_FEELS = [['unwell', 'Not well'], ['bad', 'Bad'], ['tired', 'Tired'], ['ok', 'OK'], ['good', 'Good'], ['great', 'Great']];
const todFeelWord = f => f === 'ok' ? 'OK' : String(f).toLowerCase();

/* One column of the week card: blocks from the bottom up. [colour, height, kind, tick] */
const todBlock = ([c, h, kind, tick]) => `<span class="tod-b ${kind ? 'tod-' + kind : ''}" style="--c:var(--sp-${c});height:${h}px">${tick ? `<i>${icon('check')}</i>` : ''}</span>`;
const TOD_WEEK = [
  [['swim', 24, '', true]], [['bike', 40, '', true], ['rest', 22, 'dot', true]], [['run', 24, 'todo']], [], [['rest', 3, 'restday']],
  [['bike', 50, 'todo']], [['run', 30, 'todo']],
];
/* 2.50: ONE week card. Title row: This week, Key, and at the right + Extra workout (2.50.1). One line under it. At its foot Show sports. */
const todSports = `<div class="tod-sports">${[['bike', 'Bike', '42m of 1h 50m', 38], ['run', 'Run', '0m of 1h 15m', 0], ['swim', 'Swim', '33m of 35m', 94]].map(([s, n, f, p]) =>
      `<span class="tod-srow" style="--c:var(--sp-${s});--ink:var(--ink-${s})"><span class="k-line">${icon(s)}<b>${n}</b><span class="k-muted k-small">${f}</span></span>
        <span class="tod-sbar"><i style="width:${p}%"></i></span></span>`).join('')}</div>`;
const todWeek = S => `<div class="k-card tod-card tod-wk" data-t="tod.week">
    <div class="tod-weekhead"><b>This week</b><button class="tod-key" data-act="tod.key" data-t="tod.keybtn">${S.tod_key ? 'Hide key' : 'Key'}</button><span class="tod-sp"></span>
      <button class="tod-pill" data-act="tod.extraopen" data-t="tod.extra">${icon('plus')}Extra workout</button></div>
    <span class="k-fig k-muted" data-t="tod.weekline">1h 15m of 3h 40m · 5m less than planned</span>
    <div class="tod-cols">${TOD_WEEK.map(col => `<div class="tod-col">${col.length && col[0][2] === 'restday' ? '<span class="tod-rest"></span>' : col.map(todBlock).join('')}</div>`).join('')}</div>
    <div class="tod-days">${['M', 'T', '<b>W</b>', 'T', 'F', 'S', 'S'].map(d => `<span>${d}</span>`).join('')}</div>
    ${S.tod_sports ? `<div class="tod-unfold" data-t="tod.sportsrows">${S.tod_act === 'done' || S.tod_act === 'typed' ? '' : '<span class="tod-fold1" data-t="tod.plannedtoday">35m planned today</span>'}
      <span class="tod-fold1 tod-amber" data-t="tod.extrawords">+31m in extra workouts, outside the plan</span>${todSports}</div>` : ''}
    <button class="tod-more" data-act="tod.sports" data-t="tod.sports">${icon(S.tod_sports ? 'up' : 'down')}${S.tod_sports ? 'Hide sports' : 'Show sports'}</button>
    ${S.tod_key ? `<div class="tod-keyrow" data-t="tod.keyrows">
      <span><i class="tod-swatch" style="--c:var(--sp-run)"></i>Done</span><span><i class="tod-swatch tod-todo" style="--c:var(--sp-run)"></i>To do</span><span><i class="tod-swatch tod-missed" style="--c:var(--sp-run)"></i>Missed</span>
      <span><i class="tod-swatch tod-dot" style="--c:var(--sp-rest)"></i>Extra, outside the plan</span><span><i class="tod-swatch" style="--c:var(--sp-rest);height:3px"></i>Rest day</span></div>` : ''}
  </div>`;

/* 2.50.1: Done sits inside the card, in its bottom right corner, beside the pills. */
const todSession = (S, label = 'Run', title = 'Easy run + 4x20 s strides', why = true, chips = ['35m', 'Z2'], sport = 'run', act = true, t = 'tod.ses', done = false, doneBtn = false) =>
  `<div class="k-card tod-card" ${act ? `data-act="tod.open" data-t="${t}" role="button"` : ''}>
    <span class="k-line">${done ? K.done() : K.sport(sport)}<span class="k-col tod-words"><span class="k-sportword k-sp-${sport}">${label}</span>
      <b class="tod-title">${esc(title)}</b>${why ? '<span class="k-muted k-small">Why: easy aerobic — builds your base without costing much.</span>' : ''}
      <span class="k-line">${chips.map(c => K.chip(c)).join('')}${doneBtn ? `<button class="tod-donebtn" data-act="tod.done" data-t="tod.done">${icon('check')}Done · 35m</button>` : ''}</span></span></span></div>`;

/* 2.51: the morning strip's first lines — the weather of today's first outdoor session, then the light. */
const todWeather = `<span class="k-muted k-small" data-t="tod.weather">10° · feels 6° · breezy 5 m/s · rain likely 15–16<br>Light until 19:05</span>`;

const todExtraCard = x => `<button class="k-card tod-card" data-act="tod.note" data-t="tod.extracard">
    <span class="k-line"><span class="k-sport k-sp-rest">${icon('walk')}</span><span class="k-col tod-words"><span class="tod-ex">EXTRA · WALK</span>
    <b class="tod-title">${esc(x.what || 'Walk')}</b><span class="k-line">${K.chip(dur(x.min))}${x.train ? `<span class="k-chip">${icon('counts')}Counts as training</span>` : ''}</span></span></span></button>`;

/* 2.51: Garmin's line in the strip names Pulse and Battery; numbers from this morning carry no dot line. */
const todGarmin = `<button class="tod-g" data-act="tod.plate" data-t="tod.garmin">
    <span class="tod-gline"><span>HRV </span><b>64</b><span class="k-oktext"> (+3)</span> · <span>Sleep </span><b>7h 20m</b> · <span>Pulse </span><b>47</b><span class="k-oktext"> (−2)</span> · <span>Battery </span><b>71</b></span></button>`;

/* 2.49: one line for what you just did (TodayActions). Undo only where it would do exactly what the line says. */
const TOD_ACTS = {
  done: ['Marked done: Wed run, 35m', null],
  typed: ['Marked done: Wed run, 40m', 'to take it back, open the session and tap “Not done after all”'],
  missed: ['Marked missed: Wed run', 'to change it, open the session and tap “Log it after all”'],
};
const todAct = S => !TOD_ACTS[S.tod_act] ? '' : `<div class="tod-act" data-t="tod.act"><span><b>${TOD_ACTS[S.tod_act][0]}</b> <span class="k-muted">·${TOD_ACTS[S.tod_act][1] ? ' ' + TOD_ACTS[S.tod_act][1] : ''}</span></span>${TOD_ACTS[S.tod_act][1] ? '' : '<button class="tod-undo" data-act="tod.undo" data-t="tod.undo">Undo</button>'}</div>`;

/* The notes (2.50, TodayCard250): only the most important one that shows is open; the others wait behind "2 more notes".
   Order: Since yesterday, Next week's sessions (Sunday), Earlier days not marked, Garmin not read. */
const todSince = `<div class="k-card tod-since" data-t="tod.since">
    <div class="tod-weekhead"><span class="k-col" style="gap:0;flex:1"><span class="tod-sincecap">SINCE YESTERDAY</span><span class="k-muted k-small">What happened without a tap on this device.</span></span>
      <button class="tod-key tod-plan" data-act="tod.sinceclose" data-t="tod.sinceclose">Close</button></div>
    <span class="k-small">Ticked from Garmin: Tue bike, 42m.</span>
    <span class="k-small">A suggestion closed without your answer, so your plan stayed as it was: Thu run: 40 → 30 min, easy.</span>
    <span class="tod-next">Next: this list goes when you tap Close, or by itself at midnight.</span></div>`;
const todSunday = `<div class="tod-sun" data-t="tod.sunday"><div class="tod-sunhead"><div class="k-line"><span class="k-small"><b>NEXT WEEK</b></span><button data-act="tod.close" data-t="tod.close">Close</button></div>
      <span><span class="tod-sunbig">6</span> <b>sessions</b> &nbsp; <b>4h 55m</b></span></div>
    ${[['Mon', 'swim', 'Easy swim, steady', '40m'], ['Tue', 'bike', 'Steady aerobic ride', '1h 00m'], ['Wed', 'run', 'Easy run', '35m']].map(([d, s, t, l]) =>
      `<div class="tod-sunrow"><span class="tod-sunday">${d}</span>${K.sport(s)}<span class="k-col" style="gap:0"><b class="k-small">${t}</b><span class="k-muted k-small">${l}</span></span></div>`).join('')}
      <span class="tod-next tod-sunnext">Next: this card closes by itself on Mon 21 Sep at 08:00; the sessions are in your plan either way.</span></div>`;
const todEarlier = `<span class="tod-grey" data-t="tod.behind">Earlier days, not marked</span>
  <span class="tod-next" data-t="tod.earlynext">Next: open each one and tap Done if you did it, Missed if not; left alone, the oldest leaves this list on Thu 17 Sep.</span>
  <div class="k-card"><span class="k-line">${K.sport('swim')}<span class="k-col tod-words"><span class="k-sportword k-sp-swim">Swim</span>
    <b class="tod-title">Easy technique: 4x50 drill, then 6x50 smooth</b><span class="k-line">${K.chip('Wed 9 Sep')}${K.chip('30m')}${K.chip('Z1-Z2')}</span></span></span></div>`;
const todGarminOld = `<button class="tod-line tod-gold" data-act="tod.note" data-t="tod.gold">Garmin not read since Saturday. Tap to see why.</button>`;
const todNotes = S => {
  const all = [[S.tod_since, todSince], [S.tod_sunday, todSunday], [S.tod_earlier, todEarlier], [S.tod_gold, todGarminOld]].filter(n => n[0]);
  if (!all.length) return '';
  const wait = all.length - 1, open = S.tod_notes_open && wait > 0;
  return `<div class="tod-notes" data-t="tod.notes">${all[0][1]}${open ? all.slice(1).map(n => n[1]).join('') : ''}
    ${wait > 0 ? `<button class="tod-more" data-act="${open ? 'tod.fewer' : 'tod.more'}" data-t="${open ? 'tod.fewer' : 'tod.more'}">${icon(open ? 'up' : 'down')}${open ? 'Show fewer' : wait === 1 ? '1 more note' : wait + ' more notes'}</button>` : ''}</div>`;
};
/* 2.51: Tomorrow is one line on its pale blue ground; a press unfolds the card in place, a second press folds it. */
const todTomorrow = S => `<div class="tod-tom">
    <button class="tod-tomline" data-act="tod.tom" data-t="tod.tomorrow"><b>Tomorrow</b><span class="k-muted">Bike 1h</span><span class="tod-sp"></span>${icon(S.tod_tom ? 'up' : 'down')}</button>
    ${S.tod_tom ? todSession(S, 'Bike', 'Steady aerobic ride, flat to rolling', false, ['1h 00m', 'Z2'], 'bike', true, 'tod.tomses') : ''}</div>`;

CHAPTER({
  id: 'tod',
  title: 'Today',
  icon: 'today',
  needs: 'One press when you have done today’s session, and one in the morning if you want to say how you feel. Nothing else: Today fills itself from your plan.',
  gives: 'The whole day on one page: today’s session with its Done, how you feel, the week in one line, and one note at a time.',
  start: () => ({ device: 'phone', part: 'today', screen: 'tod.today', sheet: null,
    tod_feel: null, tod_noting: false, tod_unf: false, tod_from: null, tod_key: false, tod_sports: false, tod_extras: [], tod_garmin_line: false, tod_plateseen: false,
    tod_note: '', tod_what: '', tod_dur: '', tod_count: 'no', tod_tried: false, tod_back: false,
    tod_act: null, tod_since: false, tod_sunday: false, tod_earlier: false, tod_gold: false, tod_notes_open: false, tod_tom: false }),
  screens: {
    /* Today in the app's order: title, the session card with its Done, extras, the Marked done line, the morning strip (weather,
       an answer from another app, the Garmin line), the morning question, the one week card, the notes, then Tomorrow. */
    'tod.today': S => {
      const finished = S.tod_act === 'done' || S.tod_act === 'typed';
      const folded = !!S.tod_feel && !S.tod_noting && !S.tod_unf, slim = !!S.tod_feel && !S.tod_noting && S.tod_unf;
      return `
      <div class="tod-toprow"><h1 class="k-h1">Today</h1></div>
      ${todSession(S, undefined, undefined, true, finished ? [S.tod_act === 'typed' ? '40m' : '35m', 'Z2'] : undefined, 'run', true, 'tod.ses', finished, !finished && S.tod_act !== 'missed')}
      ${S.tod_extras.length ? `<span class="tod-grey">Extra, outside the plan</span>${S.tod_extras.map(todExtraCard).join('')}` : ''}
      ${todAct(S)}
      ${todWeather}
      ${S.tod_from && S.tod_feel ? `<span class="tod-line" data-t="tod.line">Feeling <b>${todFeelWord(S.tod_feel)}</b> — from ${esc(S.tod_from)}</span>
        <span class="k-line"><span class="k-muted k-small" data-t="tod.fromnote">Answered in ${esc(S.tod_from)} — change it there.</span><button class="tod-unwellbtn" data-act="tod.feel" data-arg="unwell" data-t="tod.unwellhere">Not well</button></span>` : ''}
      ${S.tod_garmin_line ? todGarmin : ''}
      ${!S.tod_from ? (folded ? `<button class="k-card tod-fold" data-act="tod.change" data-t="tod.change">${icon('tod-' + S.tod_feel)}<b>Feeling ${todFeelWord(S.tod_feel)}</b>${S.tod_note ? `<span class="k-muted k-small tod-q">“${esc(S.tod_note)}”</span>` : ''}<span class="tod-chg">Change</span></button>`
        : `<div class="k-card ${slim ? 'tod-slim' : ''}" data-t="tod.ask">${slim ? '' : '<b class="k-small">How do you feel?</b>'}
        <div class="tod-faces">${slim ? '<b class="k-small tod-q">How do you feel?</b>' : ''}${TOD_FEELS.map(([id, w]) => `<button class="tod-face tod-f-${id} ${S.tod_feel === id ? 'tod-on' : ''}" data-act="tod.feel" data-arg="${id}" data-t="tod.f:${id}" title="${w}" aria-label="${w}">${icon('tod-' + id)}${slim ? '' : `<span>${w}</span>`}</button>`).join('')}</div>
        ${S.tod_noting && S.tod_feel ? `<b class="k-small">Anything to add?</b>${K.input('tod_note', S, { ph: 'A few words, like slept badly or sore legs', t: 'tod.notefield' })}
          <div class="tod-noterow">${K.btn('Skip', 'tod.skip', { t: 'tod.skip' })}${K.btn('Save', 'tod.savenote', { main: true, t: 'tod.savenote' })}</div>` : ''}
        ${slim && S.tod_note ? `<button class="tod-comment" data-act="tod.reopen" data-t="tod.comment">“${esc(S.tod_note)}”</button>` : ''}</div>`) : ''}
      ${todWeek(S)}
      ${todNotes(S)}`;
    },
    /* A session's own page, opened from the card. */
    'tod.session': S => `
      ${K.back('Today', 'tod.back', { t: 'tod.back' })}
      <span class="k-line">${K.sport('run', { size: 40 })}<span class="k-col tod-words"><span class="k-sportword k-sp-run">Run</span><span class="k-muted">Wednesday 16 September</span></span></span>
      <b class="tod-title">Easy run + 4x20 s strides</b>
      <span class="k-muted k-small">Why: easy aerobic — builds your base without costing much.</span>
      <span class="k-line">${K.chip('35m')}${K.chip('Z2')}</span>
      <p class="k-muted k-small">Logging a session has its own chapter.</p>`,
    /* Further down Today, scrolled: the notes under the week card, then Tomorrow. */
    'tod.lower': S => `${todNotes(S)}${todTomorrow(S)}`,
  },
  sheets: {
    'tod.notwell': S => `<h3>Not well</h3>
      <button class="tod-nwrow tod-nwred" data-act="tod.note" data-t="tod.stopsign"><b>Stop sign</b><span>Chest pain, unusual breathlessness, dizziness, a racing or uneven heartbeat. Opens the stop sign; nothing is paused until you tap its button.</span></button>
      <button class="tod-nwrow" data-act="tod.note"><b>Illness</b><span>A cold, fever or stomach bug. Opens the illness questions and the steps back.</span></button>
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
  },
  actions: {
    'tod.feel'(arg, S) { S.tod_feel = arg; S.tod_unf = false; if (arg === 'unwell') { S.tod_noting = false; S.sheet = 'tod.notwell'; } else S.tod_noting = true; },
    'tod.savenote'(arg, S) { S.tod_note = String(S.tod_note).trim(); S.tod_noting = false; S.tod_unf = false; },
    'tod.skip'(arg, S) { S.tod_noting = false; S.tod_unf = false; },
    'tod.change'(arg, S) { S.tod_unf = true; },
    'tod.reopen'(arg, S) { S.tod_noting = true; },
    'key'(key, S) { if (key === 'Escape' && S.tod_noting) { S.tod_noting = false; S.tod_unf = false; } },
    'tod.key'(arg, S, el) { S.tod_key = !S.tod_key; },
    'tod.sports'(arg, S) { S.tod_sports = !S.tod_sports; },
    'tod.done'(arg, S) { S.tod_act = 'done'; },
    'tod.open'(arg, S) { S.screen = 'tod.session'; S.tod_back = false; },
    'tod.back'(arg, S) { S.screen = 'tod.today'; S.tod_back = true; },
    'tod.close'(arg, S) { S.tod_sunday = false; },
    'tod.more'(arg, S) { S.tod_notes_open = true; },
    'tod.fewer'(arg, S) { S.tod_notes_open = false; },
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
    'tod.tom'(arg, S) { S.tod_tom = !S.tod_tom; },
    'tod.note'() { toast('This one has its own chapter. Here, follow the yellow ring.'); },
  },
  steps: [
    { kind: 'look', head: 'Today, from the top down', shot: 'tod-01-morning',
      text: 'Today is the page the app opens on. First today’s session as a card, with its green <b>Done</b> in the corner. Under it the grey morning strip: the weather and the light. Then <b>How do you feel?</b> (a thin line once answered) and one card, <b>This week</b>.',
      hint: 'With a Garmin key the strip has a third line, the night’s figures. Under the week card come the notes, one at a time, and at the foot Tomorrow in one line. You never have to do anything here.' },
    { kind: 'try', head: 'Mark today’s run done', target: 'tod.done', set: { tod_feel: 'good' },
      text: 'The green <b>Done · 35m</b> sits inside the card, at its bottom right, beside the length and the zone. Press it.',
      until: S => S.tod_act === 'done', ok: 'The run now has the green tick and the button is gone. One line says <b>Marked done: Wed run, 35m</b>, with <b>Undo</b>. It is the same one tap as Done on the session’s own page.',
      robot: [['act', 'tod.done']], real: 'Today, the session card',
      hint: 'A press anywhere else on the card opens the session. No Done button when the session is done or missed, has no length, or while you rest after an illness. With photos in the card’s corner it stands under the card.' },
    { kind: 'try', head: 'Take back a one-tap Done', set: { tod_feel: 'good', tod_act: 'done' }, target: 'tod.undo',
      text: 'Under the session card the line <b>Marked done: Wed run, 35m</b> has <b>Undo</b>. Press it.',
      until: S => !S.tod_act, ok: 'The line is gone and the run is to do again: the green Done is back and the 35 minutes are taken off.',
      robot: [['act', 'tod.undo']], real: 'Today, and the session’s own page',
      hint: 'Each line stays for the rest of the day, on this device only. A newer tap on the same session takes the older line’s place.' },
    { kind: 'look', head: 'When there is no Undo', shot: 'tod-11-undo',
      text: 'One line per thing you did today. <b>Marked done</b> and <b>Moved</b> have <b>Undo</b>. <b>Marked missed: Mon swim</b> has none: <b>to change it, open the session and tap “Log it after all”</b>. <b>You kept your plan</b> says the card is closed and listed in Settings › Suggestions.',
      hint: 'Undo comes only when it would do just what the line says. After you typed your own time, the line says: to take it back, open the session and tap “Not done after all”.' },
    { kind: 'look', head: 'The morning strip starts with the weather', shot: 'tod-02-session-weather',
      text: 'Under the Run card, the strip gives the forecast for the hours of today’s first outdoor session (or of daylight, if the plan has no start time), and when it gets dark: here “10° · feels 6° · breezy 5 m/s · rain likely 15–16” and “Light until 19:05”. One strip for the day, not a line under each session.',
      hint: 'No weather for a pool swim, strength, a rest day or while you rest after an illness. The first time, iOS asks to use your place; say no, or have no network, and the lines are not there. Settings › Weather switches them off.' },
    { kind: 'try', head: 'Answer the morning question', target: 'tod.f:good',
      text: 'Under the morning strip a card asks <b>How do you feel?</b> Press <b>Good</b>.',
      until: S => S.tod_feel === 'good', ok: 'The face stays, framed and filled pale in its own light green, and the card stays open with a new question, Anything to add? You can leave it for the next step.', robot: [['act', 'tod.feel', 'good']],
      real: 'Today, How do you feel?', hint: 'Six faces, each in its own colour: Not well, Bad, Tired, OK, Good, Great. A press on another face later replaces the answer. It is never written into the plan. With suggestions on, two poor mornings in a row (Bad or Tired) can bring a card; there is no score.' },
    { kind: 'try', head: 'Not well opens its own page', target: 'tod.f:unwell',
      text: 'The first face is <b>Not well</b>, in red, with a wavy mouth. Press it.',
      until: S => S.tod_feel === 'unwell' && S.sheet === 'tod.notwell', ok: 'Not well is kept as today’s answer, and a page <b>Not well</b> opens with two rows: <b>Stop sign</b> first, in red, and <b>Illness</b>.',
      robot: [['act', 'tod.feel', 'unwell']], real: 'Today › How do you feel? › Not well',
      hint: 'The next chapters take the two rows one by one. While you come back from an illness, a small Not well button also stands on the title row, at the right of Today.' },
    { kind: 'try', head: 'Add a few words to your answer', set: { tod_feel: 'good', tod_noting: true }, target: S => S.tod_noting ? (S.tod_note ? 'tod.savenote' : 'tod.notefield') : 'tod.change',
      text: 'After a face, the card asks <b>Anything to add?</b> Type a few words, like “slept badly”, and press <b>Save</b>. <b>Skip</b> leaves it empty; on a Mac, Escape does the same.',
      until: S => !S.tod_noting && S.tod_note === 'slept badly', ok: 'The card folds to one thin line: your face, <b>Feeling good</b>, the start of your words in quotes, and <b>Change</b> at the right.',
      robot: [['in', 'tod_note', 'slept badly'], ['act', 'tod.savenote']], real: 'Today › How do you feel?',
      hint: 'The words are kept with your answer in your own iCloud, never in the plan. The app gives no advice about them.' },
    { kind: 'try', head: 'Change the answer', set: { tod_feel: 'good', tod_note: 'slept badly' }, target: 'tod.change',
      text: 'Press the thin line, or <b>Change</b> on it.',
      until: S => S.tod_unf, ok: 'The question and six small faces stand on one row, with your words under them. A press on another face replaces today’s answer; a press on your words opens the field again.',
      robot: [['act', 'tod.change']], real: 'Today › Feeling … › Change' },
    { kind: 'look', head: 'The week, in one line', shot: 'tod-03-week-so-far',
      text: 'The card <b>This week</b> has one line: the time done of the time planned, then how that stands: <b>1h 15m of 3h 40m · 5m less than planned</b>. It can also say <b>more than planned</b>, or <b>as planned</b> within 5 minutes. With nothing planned: <b>Nothing planned this week</b>.',
      hint: 'Today’s run counts only once you mark it done or missed. From 30 minutes less than planned, a grey line ends the card: Next: mark done what you did; missed time is gone, and a new week starts on Monday. Here, 5 minutes short, it is not there.' },
    { kind: 'try', head: 'Open the key under This week', target: 'tod.keybtn', set: { tod_feel: 'good' },
      text: 'The card draws the week: a column a day, a block a session. Press <b>Key</b>, at the right of the name, to see what the blocks mean.',
      until: S => S.tod_key, ok: 'Solid = done, lighter = to do, then missed; dotted = an extra outside the plan, a flat line = a rest day. The key also says what the line means and lists the colours.',
      robot: [['act', 'tod.key']], real: 'Today › This week › Key',
      hint: 'Only the Key button opens it now; a press elsewhere on the card does not.' },
    { kind: 'try', head: 'Show sports', target: 'tod.sports', set: { tod_feel: 'good' },
      text: 'At the foot of the card stands <b>Show sports</b> with a small arrow. Press it.',
      until: S => S.tod_sports, ok: 'Under a thin line: <b>35m planned today</b>, then in amber <b>+31m in extra workouts, outside the plan</b>, then each sport’s time done of planned: Bike 42m of 1h 50m, Run 0m of 1h 15m, Swim 33m of 35m. <b>Hide sports</b> folds it again.',
      robot: [['act', 'tod.sports']], real: 'Today › This week › Show sports',
      hint: 'Your iPhone remembers whether it is open. The amber line is the time of the extra workouts you added this week that count as training; it never goes into what is planned.' },
    { kind: 'look', head: 'Since yesterday, on the real page', shot: 'tod-12-since',
      text: '<b>SINCE YESTERDAY</b> is a note under the week card: “What happened without a tap on this device.” Here two ticks, from Garmin and from Workout Companion, a suggestion that closed without your answer, a way-back step that ended, a change from another device, and the Coach’s Sunday check-in.',
      hint: 'At most six lines, then “and 2 more”. Its Next: line says the list goes when you tap Close, or by itself at midnight. It comes once a day, on the first opening.' },
    { kind: 'look', head: 'One note at a time', set: { tod_feel: 'good', tod_since: true, tod_sunday: true, tod_earlier: true }, target: 'tod.more',
      text: 'Under the week card only the most important note is open, here <b>SINCE YESTERDAY</b>. The others wait behind one green line: <b>2 more notes</b>. Most important first: Still sore?, a suggestion, the race, Since yesterday, Next week, Your week with Claude, a new block, earlier days, new zones, Garmin not read, shoes past the limit.',
      hint: 'The illness card is not a note: it stands at the top of Today and is never folded.' },
    { kind: 'try', head: 'Open the other notes', set: { screen: 'tod.lower', tod_feel: 'good', tod_since: true, tod_sunday: true, tod_earlier: true }, target: S => S.tod_notes_open ? 'tod.fewer' : 'tod.more',
      text: 'Press <b>2 more notes</b>.',
      until: S => S.tod_notes_open, ok: 'The other notes open in place: <b>NEXT WEEK</b>, a blue card with the sessions of the week to come, then <b>Earlier days, not marked</b>. The line now says <b>Show fewer</b>; it folds them again.',
      robot: [['act', 'tod.more']], real: 'Today, under the week card',
      hint: 'Next week’s card comes from Sunday evening until Monday 08:00, if you switched it on in Settings › Reminders. Earlier days lists sessions of the last 7 days with no answer: open one and tap Done or Missed; a session left alone counts as missed.' },
    { kind: 'look', head: 'The foot of Today', shot: 'tod-07-foot',
      text: 'At the foot, on a pale blue ground: one line, <b>Tomorrow</b>, with tomorrow’s sessions and their lengths, here <b>Run 35m</b>; two sessions read like Strength 30m · Run 45m, a rest day shows its name. The small arrow at the right says it unfolds.',
      hint: 'The + Extra workout button is not down here: it sits at the right of the week card’s title row. There is no Not well? at the foot either; the way in is the first face of How do you feel?.' },
    { kind: 'try', head: 'Unfold tomorrow', set: { screen: 'tod.lower', tod_feel: 'good' }, target: 'tod.tomorrow',
      text: 'The line <b>Tomorrow · Bike 1h</b> stands at the foot. Press it.',
      until: S => S.tod_tom, ok: 'Tomorrow’s card opens in place: Bike, Steady aerobic ride, flat to rolling, 1h 00m. A second press folds it again, and each device remembers which way you left it.',
      robot: [['act', 'tod.tom']], real: 'Today, at the foot' },
    { kind: 'try', head: 'Add an extra workout', set: { tod_feel: 'good' }, target: S => S.sheet ? (!S.tod_what ? 'tod.what' : !S.tod_dur ? 'tod.dur' : 'tod.save') : 'tod.extra',
      text: 'On the title row of <b>This week</b>, press <b>+ Extra workout</b>, say what it was (“Dog walk”), type <b>35</b> for the minutes, and press <b>Save</b>.',
      until: S => S.tod_extras.length === 1, ok: 'Back on Today, a card under “Extra, outside the plan” shows the walk with its 35m. It sits outside the plan: the plan does not change.',
      robot: [['act', 'tod.extraopen'], ['in', 'tod_what', 'Dog walk'], ['in', 'tod_dur', '35'], ['act', 'tod.save']],
      real: 'Today › Extra workout',
      hint: 'Press Save with nothing typed and a red line asks for at least a duration, or a word about what it was.' },
    { kind: 'try', head: 'Garmin’s numbers from this morning', set: { tod_feel: 'good', tod_garmin_line: true }, target: S => S.sheet ? 'tod.platedone' : 'tod.garmin', only: 'a device with a Garmin key saved',
      text: 'With a Garmin key saved (Settings › Connections › Garmin), the last line of the morning strip gives <b>HRV</b>, <b>Sleep</b>, <b>Pulse</b> and <b>Battery</b>. HRV and Pulse have how far they sit from your own normal in brackets. Press the line.',
      until: S => !!S.tod_plateseen, ok: 'A small plate shows each number with your own normal, and says the numbers are shown only and never change your plan. Done closes it.',
      robot: [['act', 'tod.plate'], ['act', 'tod.plateclose']],
      hint: 'The plate lists HRV overnight, Sleep last night, Resting pulse, Body Battery on waking and Stress yesterday. Pull Today down to read the plan again.' },
    { kind: 'look', head: 'When Garmin’s numbers are old', shot: 'tod-13-garmin-old', only: 'a device with a Garmin key saved',
      text: 'Numbers from this morning need no mark. Older ones get a grey dot and <b>Garmin · older numbers from …</b> under the figures. When Garmin was not read for over a day, one of the notes says so: here <b>Garmin not read since Monday. Tap to see why.</b> A press opens Connections.',
      hint: 'In the picture the notes are opened: the earlier days above it, the shoes card under it.' },
    { kind: 'check', head: 'You answered in another app', set: { tod_from: 'Magic Morning', tod_feel: 'good' },
      text: 'You answered the morning question in Magic Morning. You open Today. What does it show?',
      answers: ['The question again, to be answered a second time', 'A grey line “Feeling good — from Magic Morning” and no question; you change it in Magic Morning', 'Nothing about your answer at all'], right: 1,
      ok: 'Right. The answer is taken over, the question is not asked twice, and the grey words under it say where to change it. A small Not well button stays one press away. The iPad and the Mac say the same.' },
    { kind: 'check', head: 'Undo after you typed your time', set: { tod_feel: 'good', tod_act: 'typed' },
      text: 'You opened Log details and typed 40 minutes. Today says <b>Marked done: Wed run, 40m</b>. How do you take it back?',
      answers: ['Press Undo on Today', 'Open the session and tap Not done after all', 'Wait until midnight'], right: 1,
      ok: 'Right. Undo only takes back a one-tap Done. A log with your own figures goes back with Not done after all on its page.' },
  ],
});
