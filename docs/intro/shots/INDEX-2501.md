# INDEX-2501: course pictures retaken on 2.50.1 (139)

One line per picture: name · what is on it · switches used (shot.sh adds AMSWS_FILE=plan.xlsx unless named, AMSWS_TODAY=2026-09-16, AMSWS_RESET=1, AMSWS_HOME=app; wrapper adds AMSWS_FAKE_WEATHER=1; phone 1170 px, iPad 2064 px originals) · SAME / CHANGED / GONE / FAILED.
2.51 (140) retake, 16 Dec: every Today picture retaken on 2.51 on own simulators "Course 251 phone" / "Course 251 pad" (scripts shots-raw/c251-*.sh); those lines end RETAKEN 2.51. nxt-04/05 show the Your zones page and were kept.
Descriptions marked (head) are the chapter's heading for the picture, not read off the screen word for word.

bod-01-top · (head) Your watch’s numbers, on one page · AMSWS_TAB=body AMSWS_FAKE_GARMIN=1 · SAME
bod-02-tiles · (head) Six tiles · AMSWS_TAB=body AMSWS_FAKE_GARMIN=1 AMSWS_BODY_SHIFT=420 · SAME
bod-04-peek-sleep · (head) A tile’s days in numbers · AMSWS_TAB=body AMSWS_FAKE_GARMIN=1 AMSWS_BODY_PEEK=sleep · SAME
bod-06-workout · (head) The run’s page, opened from Body · AMSWS_TAB=body AMSWS_FAKE_GARMIN=1 AMSWS_BODY_WORKOUT=0 · SAME
bod-07-workout-b · (head) The plate, and what opens first · AMSWS_TAB=body AMSWS_FAKE_GARMIN=1 AMSWS_BODY_WORKOUT=1 · SAME
bod-08-range-4w · (head) The page on 4 weeks · AMSWS_TAB=body AMSWS_FAKE_GARMIN=1 AMSWS_BODY_RANGE=4w AMSWS_BODY_SHIFT=420 · SAME
bod-11-empty · (head) No key, or no numbers yet · AMSWS_TAB=body · SAME
bod-12-training · (head) Under the tiles: Training · AMSWS_TAB=body AMSWS_FAKE_GARMIN=1 AMSWS_BODY_SHIFT=700 · SAME
bod-13-load-sheet · (head) Twelve weeks of load · AMSWS_TAB=body AMSWS_FAKE_GARMIN=1 AMSWS_BODY_SHEET=load · SAME
bod-14-month · (head) Workouts this month · AMSWS_TAB=body AMSWS_FAKE_GARMIN=1 AMSWS_BODY_SHIFT=1250 · SAME
bod-16-health · (head) Health: four more cards · AMSWS_TAB=body AMSWS_FAKE_GARMIN=1 AMSWS_BODY_SHIFT=1850 · SAME
bod-18-weight-sheet · (head) Weight: every weigh-in · AMSWS_TAB=body AMSWS_FAKE_GARMIN=1 AMSWS_BODY_SHEET=weight · SAME
bod-19-gym-nofolder · (head) Before the gym folder is chosen · AMSWS_TAB=body AMSWS_FAKE_GARMIN=1 AMSWS_BODY_SHIFT=700 AMSWS_GYM_NO_FOLDER=1 · SAME
bod-92-pad · iPad Body: 'Body' 'BODY BATTERY', 7 days / 4 weeks / 12 weeks · iPad: AMSWS_SIDE=body AMSWS_FAKE_GARMIN=1 · SAME
cla-02-page-nokey · (head) Claude is built in, and optional · AMSWS_CLAUDE_PAGE=1 · SAME
cla-03-card-picked · same as rem-05 (no 'Picked by Claude' line shows: claude-on not set) · AMSWS_TAB=today AMSWS_TODAY=2026-09-14 AMSWS_AWAY=nopool AMSWS_SUGGEST=card AMSWS_FAKE_CLAUDE=1 AMSWS_NOTES=3 AMSWS_FEEL=4 AMSWS_TODAY_OFFSET=370 WAIT=12 · RETAKEN 2.51 (140), own sim, 16 Dec
cla-04-cannot-choose · as rem-05 plus 'Claude could not choose: Anthropic no longer accepts your key. Settings → Claude.'; 'Tomorrow  Bike 45m' · AMSWS_TAB=today AMSWS_TODAY=2026-09-14 AMSWS_AWAY=nopool AMSWS_SUGGEST=card AMSWS_FAKE_CLAUDE=1 AMSWS_CLAUDE_TROUBLE=key AMSWS_NOTES=3 AMSWS_FEEL=4 AMSWS_TODAY_OFFSET=370 WAIT=12 · RETAKEN 2.51 (140), own sim, 16 Dec
cla-06-week-written · Today Sun 20 Sep scrolled: 'This week' '0m of 3h 40m · 3h less than planned' with Next: line; green 'YOUR WEEK WITH CLAUDE' 'What made the long ride feel harder than planned?' and five lines · AMSWS_TODAY=2026-09-20 AMSWS_FAKE_CLAUDE=1 AMSWS_CLAUDE_REVIEW=1 AMSWS_TAB=today AMSWS_TODAY_OFFSET=300 · RETAKEN 2.51 (140), own sim, 16 Dec
cla-08-ask-answer · (head) A question with its answer · AMSWS_FAKE_CLAUDE=1 AMSWS_CLAUDE_ASK=1 · SAME
cla-09-ask-button · Plan week with 'Ask about your plan' button · AMSWS_FAKE_CLAUDE=1 AMSWS_ASK_BUTTON=1 AMSWS_TAB=plan · SAME
coa-01-chat · (head) A chat about your training · AMSWS_TAB=coach AMSWS_COACH=chat AMSWS_FAKE_CLAUDE=1 · SAME
coa-02-card · (head) A change to your plan · AMSWS_TAB=coach AMSWS_COACH=card AMSWS_FAKE_CLAUDE=1 · SAME
coa-03-applied · (head) Changed your plan, with one Undo · AMSWS_TAB=coach AMSWS_COACH=applied AMSWS_FAKE_CLAUDE=1 · SAME
gar-01-page-saved · (head) Where the numbers come from · AMSWS_GARMIN_PAGE=1 AMSWS_FAKE_GARMIN=1 · SAME
gar-02-page-nokey · (head) The page before a key is set · AMSWS_GARMIN_PAGE=1 · SAME
gar-03-today-numbers · Today: run card, strip of three lines '10° · feels 6° · breezy 5 m/s · rain likely 15–16' / 'Light until 19:05' / 'HRV 64 (+3) · Sleep 7h 20m · Pulse 47 (−2) · Battery 71' (no dot line), How do you feel?, This week · AMSWS_FAKE_GARMIN=1 AMSWS_TAB=today · RETAKEN 2.51 (140), own sim, 16 Dec
gar-04-plate · 'Garmin, this morning', dot 'From this morning · read 07:12 from Garmin', cards HRV overnight 64 ms (+3) / Sleep last night 7h 20m / Resting pulse 47 bpm (−2) / Body Battery on waking 71 / Stress yesterday 28, each 'Normal … over … days'; 'Your watch last sent its numbers to Garmin at 07:05.' 'Shown only. These numbers never change your plan.' 'Done' · AMSWS_MORNING_PLATE=1 AMSWS_FAKE_GARMIN=1 · RETAKEN 2.51 (140), own sim, 16 Dec
gar-06-health-logform · (head) Fill from Garmin, and the heart · AMSWS_FAKE_HEALTH=1 AMSWS_LOGFORM=1 AMSWS_SESSION=2026-09-16 · SAME
gar-07-gym-choose · (head) Gym sessions: choose a folder once · AMSWS_TAB=settings AMSWS_GARMIN_PAGE=1 AMSWS_FAKE_GARMIN=1 AMSWS_GYM_NO_FOLDER=1 · SAME
gar-08-gym-chosen · (head) Once the folder is chosen · AMSWS_TAB=settings AMSWS_GARMIN_PAGE=1 AMSWS_FAKE_GARMIN=1 · SAME
gla-01-glance · iPad Progress: 'Progress', 'Hours, week by week', tiles Race/Fitness/Load/Routes/Done/Bests/Month, 'Phases', 'Is it working?' (Glance tab is gone) · iPad: AMSWS_SIDE=progress AMSWS_FILE=season.xlsx AMSWS_FAKE_DONE=1 AMSWS_TODAY=2026-11-30 · CHANGED (Glance tab gone: At a glance now lives in Progress; six-tab/sidebar)
hom-01-icloud-page · (head) iCloud keeps every device in step · AMSWS_CLOUD_PAGE=1 AMSWS_TAB=settings · SAME
hom-02-waiting · iPad: 'Your training plan' 'Plan from your iPhone' 'Opening it now.' · iPad: AMSWS_WAITING=none AMSWS_FILE=/nonexistent.xlsx · SAME
hom-03-waiting-ready · iPad: 'Your training plan' 'Your plan lives on your iPhone. Open Triathlon there once — it puts the plan in iCloud.' · iPad: AMSWS_WAITING=ready AMSWS_FILE=/nonexistent.xlsx · SAME
hom-04-movein · (head) The proof, as the app shows it · AMSWS_MOVEIN=1 · SAME
hom-05-safety · (head) Safety copies · AMSWS_SAFETY=1 · SAME
hom-06-icloud-waiting · (head) Same on all devices, only when true · AMSWS_CLOUD_PAGE=1 AMSWS_TAB=settings AMSWS_FAKE_CLOUD=$CL1 AMSWS_CLOUD_UPLOAD=waiting · SAME
hom-07-icloud-full · (head) When only you can set it right · AMSWS_CLOUD_PAGE=1 AMSWS_TAB=settings AMSWS_FAKE_CLOUD=$CL2 AMSWS_CLOUD_UPLOAD=full · SAME
hsa-01-sessions · crop (780 wide) of Sessions top: 'Sessions', 'Print' 'Table' '+ Session', 'Search sessions', 'Upcoming 3' 'Done 1' 'More ▾', WEDNESDAY 16 SEPTEMBER run, FRIDAY 18 SEPTEMBER 'REST DAY - full day off' · AMSWS_TAB=plan, raw cropped y 170–1700 · RETAKEN 2.51 (140), own sim, 16 Dec
ill-01-long · Today: 'Not well' on title row; band 'Back from illness · step 3 of 5' 'Half and all easy · day 3 of 13' 'Sun 27 Sep step 4 starts by itself: Three quarters'; orange note 'You were away 26 days. … until their last day, Fri 9 Oct. Before then, make a new plan from where you are now: Settings, Your plan, Make a new plan.'; run card 'Easy only'; weather strip; faces; This week · AMSWS_TAB=today AMSWS_LADDER=long · RETAKEN 2.51 (140), own sim, 16 Dec
ill-02-notright · Today: band 'Back from illness · step 5 of 7' (seven bars, invented state) 'Half and all easy · day 1 of 3' 'Sat 19 Sep step 6 starts by itself: Three quarters'; bold line 'You said today you are not right yet. 3 days of half the minutes and all easy again, until Fri 18 Sep. Then Three quarters goes on until Wed 23 Sep.'; run card 'Easy only'; weather strip · AMSWS_TAB=today AMSWS_LADDER=notright · RETAKEN 2.51 (140), own sim, 16 Dec
ill-03-relapse · Today: coral 'Resting after illness' 'Day 10 · step 1 of 5', 'No training today.', 'You said today the illness is back. …', 'I feel well again', 'Show the steps back'; dashed 'Planned today, skipped while you rest · 1 session' 'Show'; faces; '+ Extra workout'; 'The week and tomorrow are hidden while you rest.'; tab Today with 'Rest' · AMSWS_TAB=today AMSWS_LADDER=relapse · RETAKEN 2.51 (140), own sim, 16 Dec
ill-04-race · Today: card 'Race day is in 8 days', 'Your way back ends on Thu 1 Oct, 7 days after race day.', 'On race day the steps still say: easy only.', 'Whether you start is a decision for a doctor, never for this app.', 'Training app, not medical advice'; run card; weather strip; faces · AMSWS_TAB=today AMSWS_ILL_RACE=8 · RETAKEN 2.51 (140), own sim, 16 Dec
log-01-form · (head) The log form · AMSWS_PLANNED=run AMSWS_LOGFORM=1 · SAME
log-02-form-extras · (head) Notes beside the log, in the form · AMSWS_LOG_EXTRAS=1 · SAME
log-03-done-notes · (head) Where the notes show afterwards · AMSWS_DONE_EXTRAS=1 AMSWS_SESSION_SCROLL=1 · SAME
log-04-fuel-notes · (head) Fuel notes: every answer in one list · AMSWS_FUEL_NOTES=1 · SAME
log-05-niggles · (head) Niggles on Progress · AMSWS_TAB=progress AMSWS_NIGGLES_CARD=1 · SAME
log-06-extra-form · (head) The extra workout form · AMSWS_EXTRAFORM=1 · SAME
log-07-extra-detail · (head) An extra, opened on its own · AMSWS_EXTRA_DETAIL=1 AMSWS_FAKE_DONE=1 · SAME
lst-01-sessions · Sessions: 'Print', 'Table', '+ Session', 'Upcoming 3', 'Done 1', 'More ▾' · AMSWS_TAB=plan · CHANGED (Missed/All chips replaced by 'More ▾')
lst-02-search · (head) What a search shows · AMSWS_TAB=plan AMSWS_SEARCH=run · SAME
lst-03-print · (head) Print: the choices · AMSWS_TAB=plan AMSWS_PRINT=week · SAME
lst-04-print-month · (head) What the paper shows · AMSWS_TAB=plan AMSWS_PRINT=month · SAME
lst-05-changes · 'Changes to the plan' 'No changes yet…' · AMSWS_CHANGES=1 · SAME
lst-06-done-list · (head) The marks on a row · AMSWS_TAB=plan AMSWS_LIST=Done AMSWS_FAKE_DONE=1 AMSWS_FILE=plan-done.xlsx · CHANGED (unchanged layout)
lst-91-pad · iPad Plan List: 'Sessions', search 'ride', 'Clear', 'TO COME' · iPad: AMSWS_SIDE=sessions AMSWS_SEARCH=ride · SAME
mob-01-page · (head) The page itself · AMSWS_MOBILITY=1 AMSWS_FILE=season.xlsx · SAME
mob-02-ticked · Today Sun 13 Sep: STRENGTH 'Squat, hinge, press, row' ticked, pills 30m / RPE 7 / Garmin, 'Ticked from Garmin'; strip weather / 'Light until 19:14' / 'HRV 64 (+3) · Sleep 7h 20m · Pulse 47 (−2) · Battery 71'; faces; 'This week' '40m of 3h 20m · 2h 5m less than planned', Next: line '… starts on Mon 14 Sep.' · AMSWS_TAB=today AMSWS_TODAY=2026-09-13 AMSWS_FAKE_GARMIN=1 AMSWS_TODAY_OFFSET=200 · RETAKEN 2.51 (140), own sim, 16 Dec
mob-03-counts · (head) The two lines in the Load card · AMSWS_TAB=progress AMSWS_FAKE_DONE=1 AMSWS_FILE=plan-done.xlsx AMSWS_SCROLL=load · SAME
nxt-04-zones-card · Your zones page: 'ZONES FROM YOUR SESSIONS' 'Your sessions point to stronger zones', 'Use the new zones', 'Keep mine' (was on Today; the card now shows on Your zones) · AMSWS_TAB=today AMSWS_ZONES_SESSIONS=card AMSWS_TODAY_OFFSET=420 · CHANGED (card now shown on Your zones page, not on Today)
nxt-05-zones-changed · Your zones page: 'Changed —' 'Undo', 'Threshold pulse 160 → 164 bpm' (was on Today) · AMSWS_TAB=today AMSWS_ZONES_SESSIONS=changed AMSWS_TODAY_OFFSET=420 · CHANGED (shown on Your zones page, not on Today)
nxt-06-power · (head) Run power zones, as the page shows them · AMSWS_ZONES=1 AMSWS_ZONES_SESSIONS=power · SAME
nxt-07-block · Today scrolled: week card, 'NEW BLOCK' 'Build 1', 'WHAT IT IS FOR', 'WHAT WILL FEEL DIFFERENT', 'ONE THING TO WATCH', 'Got it', '1 more note' · AMSWS_TAB=today AMSWS_BLOCK_INTRO=build AMSWS_TODAY_OFFSET=420 · RETAKEN 2.51 (140), own sim, 16 Dec
nxt-08-tuned · Today: 'NEXT WEEK' heading, indigo 'NEXT WEEK, TUNED' '3 changes to next week', 'Tue run: 60 → 50 min', 'Wed bike → easy', 'Thu run: 40 → 35 min', 'Why: a calmer week after the hard sessions suits the plan.', 'Picked by Claude from the rule book’s choices', 'Change my plan' 'Train as planned', 'Next: nothing changes without your tap; these offers leave Today when Mon 21 Sep ends.', '1 more note' · AMSWS_TAB=today AMSWS_PAIR=1 AMSWS_TUNED=card AMSWS_COACH=checkin AMSWS_FAKE_CLAUDE=1 AMSWS_TODAY_OFFSET=600 · RETAKEN 2.51 (140), own sim, 16 Dec
nxt-09-jump · Today scrolled: 'SUGGESTION' 'Long sessions at 80 %: Sat run 100 → 80 min, Sun bike 150 → 120 min', 'Why: this week is 6h 30m. Your last three weeks averaged 4h 10m.', 'Make it easier' 'Train as planned', 'Other choice', Next: line, '3 more notes' · AMSWS_TAB=today AMSWS_FEEL=4 AMSWS_SUGGEST=jump AMSWS_NOTES=3 AMSWS_TODAY_OFFSET=370 WAIT=12 · RETAKEN 2.51 (140), own sim, 16 Dec
pln-01-week · iPad Plan, Week: List / Week / Month / Year, 'Print', 'Previous week', 'This week', 'Next week' · iPad: AMSWS_SIDE=plan AMSWS_PLANVIEW=week · SAME
pln-02-month · iPad Plan, Month: 'September 2026', 'Print', 'Previous month', 'This month', 'Next month' · iPad: AMSWS_SIDE=plan AMSWS_PLANVIEW=month · SAME
pln-03-year · iPad Plan, Year: 'Season 2026', 'September 2026', 'Phases' · iPad: AMSWS_SIDE=plan AMSWS_PLANVIEW=year · SAME
pln-05-print · iPad: 'Print the plan' This week / Next week / This month, 'Cancel', 'Save as PDF', 'Print' · iPad: AMSWS_SIDE=plan AMSWS_PRINT=week · SAME
pln-06-print-month · iPad: 'Print the plan' with This month selected · iPad: AMSWS_SIDE=plan AMSWS_PRINT=month · SAME
pln-07-session-beside · iPad: session page 'Easy run + 4x20 s strides' full width, 'Done · 35m', 'Log details', 'Missed', 'More' · iPad: AMSWS_SIDE=plan AMSWS_PLANVIEW=week AMSWS_SESSION="Weekly Schedules!11" · CHANGED (session opens as full page, no plan list beside it)
pln-08-week-ask · iPad Plan, Week: 'Ask about your plan', 'By sport', 'Load', 'Plan followed' · iPad: AMSWS_SIDE=plan AMSWS_PLANVIEW=week AMSWS_FAKE_CLAUDE=1 AMSWS_ASK_BUTTON=1 · SAME
pln-09-year-strip · iPad Plan, Year view: 'Season 2026–27', months Aug 2026 … Mar 2027, 'Phases', 'By sport', 'Load' · iPad: AMSWS_SIDE=plan AMSWS_PLANVIEW=year AMSWS_FILE=season.xlsx AMSWS_FAKE_DONE=1 · SAME
pmk-01-weekshape · (head) My week shape · AMSWS_WEEKSHAPE=1 · SAME
pmk-02-layout · (head) Lay out my weeks: the real page · AMSWS_WEEKSHAPE=layout · SAME
pmk-03-form · (head) The Plan maker form, as it is · AMSWS_PLANMAKER=form · SAME
pmk-04-draft · (head) A draft, beside your plan · AMSWS_PLANMAKER=draft · SAME
pmk-07-switch · (head) Switch to this plan: the real page · AMSWS_PLANMAKER=switch · SAME
pro-01-top · Progress: 'Progress', 'Hours, week by week' chart, tiles Race / Load / Routes / Done / Bests · AMSWS_TAB=progress AMSWS_FILE=plan-done.xlsx AMSWS_FAKE_DONE=1 · SAME
pro-02-load · (head) The Load card · AMSWS_TAB=progress AMSWS_FILE=plan-done.xlsx AMSWS_FAKE_DONE=1 AMSWS_SCROLL=load · SAME
pro-03-new-cards · (head) The lower block of Progress · AMSWS_TAB=progress AMSWS_FILE=plan-done.xlsx AMSWS_FAKE_DONE=1 AMSWS_SCROLL=round28 · SAME
pro-04-month-review · (head) Month in review · AMSWS_TAB=progress AMSWS_TODAY=2026-10-02 AMSWS_MONTH_REVIEW=1 · SAME
pro-05-bests · Progress: 'Your bests' tiles LONGEST RIDE 1h 02m, LONGEST RUN 38m, LONGEST SWIM 38m, BIGGEST WEEK 3h 22m, LONGEST ROW OF WEEKS · AMSWS_TAB=progress AMSWS_FILE=plan-done.xlsx AMSWS_FAKE_DONE=1 AMSWS_TODAY=2026-10-02 AMSWS_BESTS=1 WAIT=12 · SAME
pro-06-tiles · (head) Colour tiles to jump with · AMSWS_TAB=progress AMSWS_FILE=plan-done.xlsx AMSWS_FAKE_DONE=1 AMSWS_TODAY_OFFSET=250 · CHANGED (tiles crop now at full width, tile Month added)
pro-07-fitter · Progress: 'FITTER AT THE SAME PULSE', 'Tap for run and ride side by side'; 'So far' · AMSWS_TAB=progress AMSWS_FAKE_GARMIN=1 AMSWS_FAKE_DONE=1 AMSWS_FILE=plan-done.xlsx AMSWS_SCROLL=routes · SAME
pro-08-fitter-page · (head) The page behind it · AMSWS_TAB=progress AMSWS_FAKE_GARMIN=1 AMSWS_FITTER_PAGE=1 AMSWS_FILE=plan-done.xlsx · SAME
rac-01-race · (head) The race and the days to go · AMSWS_RACE_PAGE=1 · SAME
rac-02-fuel · (head) What the page adds up · AMSWS_RACE_PAGE=1 AMSWS_RACE_SCROLL=fuel · SAME
rac-03-kit · (head) The kit checklist · AMSWS_RACE_PAGE=1 AMSWS_RACE_SCROLL=kit · SAME
rac-04-pacing · (head) The page Your times · AMSWS_RACE_PAGE=1 AMSWS_RACE_OPEN=pacing · SAME
rac-06-list-edit · (head) The page Kit checklist · AMSWS_RACE_PAGE=1 AMSWS_RACE_OPEN=list · SAME
rac-07-gear · (head) Shoes and bikes · AMSWS_GEAR_PAGE=1 · SAME
rac-08-gear-change · (head) The change page · AMSWS_GEAR_PAGE=1 AMSWS_GEAR_OPEN=change · SAME
rac-95-pad · iPad Race: 'Half-distance triathlon', '228 days', 'Course pacing', 'Fuel plan' · iPad: AMSWS_SIDE=settings AMSWS_RACE_PAGE=1 · SAME
rcx-01-forecast · (head) The race-day forecast · AMSWS_RACE_PAGE=1 AMSWS_FAKE_GARMIN=1 AMSWS_RACEPLAN_FAKE=1 · SAME
rcx-02-gain · (head) The middle, week by week · AMSWS_RACE_PAGE=1 AMSWS_FAKE_GARMIN=1 AMSWS_RACEPLAN_FAKE=1 AMSWS_RACE_SCROLL=gap · SAME
rcx-03-pacing · (head) Course pacing, as the page shows it · AMSWS_RACE_PAGE=1 AMSWS_RACEPLAN_FAKE=1 AMSWS_RACEPLAN_OPEN=pacing · SAME
rcx-04-tuneup-add · (head) The Add a tune-up race page · AMSWS_RACE_PAGE=1 AMSWS_TUNEUP_EDIT=1 · SAME
rcx-05-tuneup-card · (head) The offer after Save · AMSWS_TUNEUP_ROOM=far · SAME
rcx-07-raceweek · (head) The Race week page · AMSWS_RACEWEEK=1 · SAME
rcx-08-report · (head) The Race report page · AMSWS_RACE_REPORT=1 · SAME
rem-01-reminders · (head) Three reminders · AMSWS_REMINDERS_PAGE=1 · SAME
rem-02-refused · (head) When iOS has said no · AMSWS_REMINDERS_PAGE=denied · SAME
rem-03-away-page · 'Away' page, 'Cancel' 'Save'; slate card 'AWAY' 'Away until Thu 24 Dec' 'No pool, no gym'; 'I am away' on, From 16 Dec 2026, Until 24 Dec 2026 (invented period follows the real date), '… nothing in your plan changes until you tap Change my plan on that card.'; 'WHAT I HAVE THERE' Pool off, Bike (or turbo) on, Gym off, Open water on · AMSWS_AWAY_PAGE=1 · RETAKEN 2.51 (140), own sim, 16 Dec
rem-05-today-away · Today Mon 14 Sep scrolled: 'This week' '0m of 3h 40m · as planned', 'SUGGESTION' 'Mon swim: no pool while away → easy run 35 min instead', 'Why: you are away until 19 Sep without a pool; …', 'Change my plan' 'Train as planned', 'Other choice', Next: line, '4 more notes', pale blue line 'Tomorrow  Bike 45m' · AMSWS_TAB=today AMSWS_TODAY=2026-09-14 AMSWS_AWAY=nopool AMSWS_SUGGEST=card AMSWS_NOTES=3 AMSWS_FEEL=4 AMSWS_TODAY_OFFSET=370 WAIT=12 · RETAKEN 2.51 (140), own sim, 16 Dec
rem-06-nogym · sheet 'NO-GYM VERSION' '3 rounds' '8 moves · about 30 min planned', warm-up, eight moves, '3 rounds · 60 seconds rest between rounds', cool-down, 'Done' · AMSWS_TAB=today AMSWS_NOGYM=1 · RETAKEN 2.51 (140), own sim, 16 Dec
ses-02-pool-card · (head) The pool card in the water · AMSWS_POOL_CARD=1 · SAME
ses-03-pool-step · (head) The last step of the set · AMSWS_POOL_CARD=1 AMSWS_POOL_STEP=2 · SAME
ses-04-planned-swim · (head) A session’s own page · AMSWS_PLANNED=swim · SAME
ses-05-done-run · (head) A done session · AMSWS_DONE=run AMSWS_FILE=plan-done.xlsx AMSWS_FAKE_GARMIN=1 AMSWS_FAKE_PATH=/tmp · SAME
ses-06-watch · (head) From your watch · AMSWS_DONE=run AMSWS_FILE=plan-done.xlsx AMSWS_FAKE_GARMIN=1 AMSWS_FAKE_PATH=/tmp AMSWS_SESSION_SCROLL=1 · SAME
ses-07-move · (head) The Move page · AMSWS_PLANNED=run AMSWS_MOVE=1 · SAME
ses-08-edit · (head) The Change page · AMSWS_PLANNED=run AMSWS_EDIT=1 · SAME
ses-10-repeat · (head) Repeat on the New session page · AMSWS_REPEAT=1 · SAME
ses-11-new-favourites · (head) Favourites on the New session page · AMSWS_ADD_WITH_FAVOURITES=1 · SAME
ses-12-laps-last-time · (head) Last time · AMSWS_DONE=run AMSWS_FILE=plan-done.xlsx AMSWS_FAKE_GARMIN=1 AMSWS_FAKE_PATH=/tmp AMSWS_SESSION_SCROLL=end · SAME
set-01-top · Settings: 'Settings', 'Away', 'My week shape', 'Reminders', 'Connections', 'Your plan is safe' · AMSWS_TAB=settings · SAME
set-02-middle · (head) Zones, extra workouts, race, photos · AMSWS_TAB=settings AMSWS_SCROLL=zones · SAME
set-03-lower · (head) Weather, neighbours, colours · AMSWS_TAB=settings AMSWS_SCROLL=calendar AMSWS_TODAY_OFFSET=900 · SAME
set-04-favourites · (head) Your favourite sessions · AMSWS_FAVOURITES_PAGE=1 · SAME
set-06-foot · (head) The foot of Settings · AMSWS_TAB=settings AMSWS_TODAY_OFFSET=3400 · SAME
set-07-yourplan · old picture kept: section YOUR PLAN with iCloud / Lives in this app / Safety copies / Spreadsheet copy / Copy in Dropbox no longer exists · AMSWS_TAB=settings AMSWS_SAFE=safe AMSWS_TODAY_OFFSET=700 · GONE (screen no longer exists; old file left)
set-08-connections · (head) Connections: everything read from outside · AMSWS_TAB=settings AMSWS_CONNECTIONS_PAGE=1 AMSWS_CONNECTIONS=mixed · SAME
set-94-pad · iPad Settings list with sidebar · iPad: AMSWS_SIDE=settings AMSWS_SAFE=safe · SAME
sug-01-card · Today scrolled: week card end with Next: line, 'SUGGESTION' 'Wed run: 35 min → rest', 'Why: you felt tired two mornings running.', 'Make it easier' 'Train as planned', 'Other choice', Next: line, 'Training suggestion — not medical advice.', '3 more notes' · AMSWS_TAB=today AMSWS_SUGGEST=card AMSWS_NOTES=3 AMSWS_FEEL=4 AMSWS_TODAY_OFFSET=370 WAIT=12 · RETAKEN 2.51 (140), own sim, 16 Dec
sug-02-other · as sug-01 with Other choice open: 'Wed run: 35 → 25 min, easy' 'Make it easier', 'Wed run swaps with Sat bike' 'Change my plan' · AMSWS_TAB=today AMSWS_SUGGEST=other AMSWS_NOTES=3 AMSWS_FEEL=4 AMSWS_TODAY_OFFSET=370 WAIT=12 · RETAKEN 2.51 (140), own sim, 16 Dec
sug-03-stop · (head) The Stop sign page · AMSWS_STOP=1 · SAME
sug-05-ladder · Today: 'Not well' on title row; band 'Back from illness · step 2 of 5', 'Two easy days · day 1 of 2', 'Fri 18 Sep step 3 starts by itself: Half and all easy', 'Show steps', five bars; run card with 'Easy only'; weather strip; How do you feel?; This week · AMSWS_TAB=today AMSWS_LADDER=1 · RETAKEN 2.51 (140), own sim, 16 Dec
sug-06-hurts · 'Something hurts?' Calf / Achilles / Knee / Other / Nothing hurts · AMSWS_HURTS=1 AMSWS_FAKE_DONE=1 · SAME
sug-07-settings-log · (head) Settings › Suggestions · AMSWS_SUGGEST_LOG=1 · SAME
sug-08-sore · Today: run card, weather strip, 'Feeling good' 'Change', This week with Next: line, card 'Is your knee still sore?' 'Yes' 'No' · AMSWS_TAB=today AMSWS_FEEL=4 AMSWS_HURT_FOLLOW=ask WAIT=12 · RETAKEN 2.51 (140), own sim, 16 Dec
sug-09-noted · crop of a session page: pencil and 'More' buttons, card 'Noted: your knee.' 'If an easy run is coming up, the app may offer rowing instead of that run. It asks about your knee again tomorrow morning.', top of 'YOUR NOTES ON THIS SESSION' (crop leaves out 'waiting to sync' above) · AMSWS_HURTS=reply AMSWS_FAKE_DONE=1, raw cropped y 1020–1620 · RETAKEN 2.51 (140), own sim, 16 Dec
swm-01-score-on · (head) A line under the pills · AMSWS_DONE=run AMSWS_FAKE_GARMIN=1 AMSWS_FAKE_PATH=/tmp AMSWS_FILE=plan-done.xlsx AMSWS_SCORE=on · CHANGED (session page now shows 'Pulse: 38 of 45 min in zone 2' instead of the old 'On target' card)
swm-03-drill-cards · (head) The Drill cards page · AMSWS_DRILL_CARDS=1 · SAME
swm-04-drill-card · (head) One drill card · AMSWS_DRILL_CARD=catchup · SAME
swm-05-check · (head) Choose a video · AMSWS_SWIM_CHECK=1 · SAME
swm-06-tips · (head) Three tips from six pictures · AMSWS_SWIM_CHECK=tips · SAME
tod-01-morning · same as wel-01-today (weather strip of two lines under the card, no Garmin) · AMSWS_TAB=today · RETAKEN 2.51 (140), own sim, 16 Dec
tod-02-session-weather · Today: run card with Done in corner, strip '10° · feels 6° · breezy 5 m/s · rain likely 15–16' / 'Light until 19:05', 'Feeling good' 'Change', 'This week' '1h 15m of 3h 40m · 5m less than planned' (no Next: line), 'Show sports'; no Tomorrow (Thu has nothing) · AMSWS_TAB=today AMSWS_FAKE_DONE=1 AMSWS_FEEL=4 · RETAKEN 2.51 (140), own sim, 16 Dec
tod-03-week-so-far · identical to tod-02 (page does not scroll) · AMSWS_TAB=today AMSWS_FAKE_DONE=1 AMSWS_FEEL=4 AMSWS_TODAY_OFFSET=500 · RETAKEN 2.51 (140), own sim, 16 Dec
tod-05-lower · Today scrolled: 'This week' '1h 15m of 3h 40m · 5m less than planned', unfolded '35m planned today', Bike 42m of 1h 50m, Run 0m of 1h 15m, Swim 33m of 35m, 'Hide sports'; 'SINCE YESTERDAY' card with 'Close', six lines, 'and 2 more' · AMSWS_TAB=today AMSWS_FAKE_DONE=1 AMSWS_FEEL=4 AMSWS_WEEK_SPORTS=1 AMSWS_NOTES=3 AMSWS_TODAY_OFFSET=290 · RETAKEN 2.51 (140), own sim, 16 Dec
tod-07-foot · Foot of Today on Tue 15 Sep: last earlier-days cards (Sat 12 Sep bike, Sun 13 Sep run, Sun 13 Sep strength, Mon 14 Sep swim), then the pale blue line 'Tomorrow  Run 35m' with a down chevron (folded) · AMSWS_TAB=today AMSWS_TODAY=2026-09-15 AMSWS_TODAY_OFFSET=1300 · RETAKEN 2.51 (140), own sim, 16 Dec
tod-11-undo · Today: run card, four lines 'Marked done: Wed run, 45m · Undo', 'Moved Thu swim to Fri · Undo', 'Marked missed: Mon swim · to change it, open the session and tap “Log it after all”', 'You kept your plan · the card is closed; it is listed in Settings › Suggestions', then the weather strip, How do you feel?, This week · AMSWS_TAB=today AMSWS_ACTIONS=1 · RETAKEN 2.51 (140), own sim, 16 Dec
tod-12-since · Today scrolled: faces, 'This week' with Next: line, 'SINCE YESTERDAY' 'Close', six lines, 'and 2 more', its Next: line, '1 more note' · AMSWS_TAB=today AMSWS_SINCE=1 AMSWS_TODAY_OFFSET=300 WAIT=12 · RETAKEN 2.51 (140), own sim, 16 Dec
tod-13-garmin-old · Today, notes opened, scrolled far: last earlier-days cards (Mon 14 Sep swim, Tue 15 Sep bike), grey line 'Garmin not read since Monday. Tap to see why.', shoes card 'Blue runners passed 700 km' 'Open' 'Add to PARAGON' 'Remind me at 800 km', 'Show fewer'. The dot line 'Garmin · older numbers from …' cannot be shown by switches (fake numbers always carry today's day) · AMSWS_TAB=today AMSWS_FAKE_GARMIN=1 AMSWS_FEEL=4 AMSWS_NOTES=4 AMSWS_NOTES_OPEN=1 AMSWS_GARMIN_OLD=50 AMSWS_TODAY_OFFSET=1700 WAIT=12 · RETAKEN 2.51 (140), own sim, 16 Dec
tod-90-pad · iPad Today, side list Today/Plan/Body/Coach/Progress/Settings, 'Keys' 'iCloud is off'; run card with 'Done · 35m'; strip '10° · feels 6° · breezy 5 m/s · rain likely 15–16 · Light until 19:05' / 'HRV 64 (+3) · Sleep 7h 20m · Pulse 47 (−2) · Battery 71'; How do you feel?; This week with Next: line; EARLIER DAYS, NOT MARKED · iPad: AMSWS_SIDE=today AMSWS_FAKE_GARMIN=1 WAIT=14 · RETAKEN 2.51 (140), own sim, 16 Dec
tst-01-tests-card · (head) The Tests card · AMSWS_TAB=progress AMSWS_TODAY=2026-10-02 AMSWS_TESTS_CARD=1 AMSWS_FAKE_TESTS=1 · SAME
tst-02-zones · (head) Your zones, the real page · AMSWS_ZONES=1 · SAME
tst-03-test-new · (head) The boxes of the test page · AMSWS_TEST=new · SAME
tst-04-zones-card · (head) Time in zones · AMSWS_ZONES_CARD=1 AMSWS_ZONES_ONLY=1 · SAME
tst-05-steady · (head) Steady weeks · AMSWS_TAB=progress AMSWS_TODAY=2026-10-02 AMSWS_STEADY=1 · SAME
tst-06-niggles · (head) Niggles: the card · AMSWS_NIGGLES_CARD=1 · SAME
tst-07-old-zones · (head) Zones from an old test · AMSWS_ZONES=1 AMSWS_ZONES_OLD=1 · SAME
wel-01-today · Today top: 'Today', RUN card 'Easy run + 4x20 s strides' with 'Done · 35m' in its corner; morning strip '10° · feels 6° · breezy 5 m/s · rain likely 15–16' / 'Light until 19:05'; 'How do you feel?' six faces; 'This week' 'Key' '+ Extra workout', '0m of 3h 40m · 1h 20m less than planned', 'Next: mark done what you did; missed time is gone, and a new week starts on Mon 21 Sep.', 'Show sports'; 'EARLIER DAYS, NOT MARKED'; six tabs · AMSWS_TAB=today WAIT=12 · RETAKEN 2.51 (140), own sim, 16 Dec
