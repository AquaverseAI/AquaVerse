# AquaVerse: one goal for the whole build

16 December 2026. Baseline: `main` at `b074e9a`; farmer app at `farmer-application` `bfde487`.
Method: [Orchestrate build plan](https://github.com/suchitchopade3110-arch/Orchestrate-build-plan-one-playbook-for-any-edition), adapted. Defects: AquaVerse audit, 16 December 2026.

## Paste this

Save this file as `docs/GOAL.md` and the audit as `docs/AUDIT_2026-12-16.md`, commit both, then paste this into Claude Code at the repo root:

```text
/goal Finish the AquaVerse build in docs/GOAL.md. Read that file and docs/AUDIT_2026-12-16.md first; they are the contract.

Work through builds B0 to B9 in order. For each build: write or extend its checks, show them failing, build, run `make eval N=<build>`, fix one failure at a time and rerun, get the review the file names, then commit. `make eval N=k` runs every check from B0 to Bk, so an earlier check that breaks must be fixed before moving on.

MET when the latest output in this conversation shows all of these, produced after the last code change:
1. `make eval N=9` from a fresh clone prints one row for each of the 60 checks in docs/GOAL.md and ends with "EVAL build=9 fail=0 missing=0 stuck=0" and exit code 0.
2. Every row is PASS or BLOCKED. BLOCKED appears only on checks the file marks with an H number, and each one names the missing input and shows its stand-in test passing.
3. `make eval-selftest` shows every planted error caught.
4. Backend tests, ruff, mypy --strict, the contract test, the dashboard build and flutter test exit 0, with no test skipped, deleted or weakened to get there.
5. `git status` is clean and docs/goal/REPORT.md exists.

Constraints: never push to main or farmer-application, and never merge a pull request. Work on goal/* branches only. Push nothing while the GitHub repo is public: commit locally and list the branches waiting. Never lower a threshold, edit a check to make it pass, or print a result you did not run. Never invent a number, credential, dataset or test result. The language model never produces a number.

After each build print the full eval table and one line: build, checks passed, what was fixed, next build. Keep docs/goal/PROGRESS.md current so work can resume after compaction.

If one check fails five different fixes, mark it STUCK with the evidence and carry on with builds that do not depend on it. Also end, without claiming success, if only STUCK checks remain or after 150 turns: print the table, the STUCK evidence and what is needed from me.
```

## Problem statement

Pond farmers in Tamil Nadu lose stock and feed when oxygen drops overnight, and the Fisheries Department cannot see which ponds need a visit first. AquaVerse must take pond logs, sensor readings and weather, and give two groups something they can act on:

- A farmer opens the app, offline if need be, and gets today's feed and aeration advice for their own pond, in Tamil, with the reason.
- An officer opens the dashboard and gets a ranked list of ponds at risk, with the evidence behind each ranking.

Every number shown must trace to a reading, a stored record or a named model version. When evidence is missing, the system says which reading is missing and gives no number. The numeric models predict; the language model only explains. No disease is ever stated as confirmed.

It is solved when a new farmer can be registered, sign in, log a day offline, sync, and receive correct advice and alerts for that pond, while an officer sees the same pond with the same numbers, and one command proves it.

## Decisions already made

Pasting the goal approves these. Change them here first if you disagree.

| # | Decision | Reason |
| --- | --- | --- |
| 1 | Code decides and the model explains (the playbook's approach B, not its default C) | The MVP spec forbids the model from producing numbers |
| 2 | `/v1/ask` and the image route are switched off with a clear 503 until they work | A made-up answer to a farmer is worse than none |
| 3 | No oxygen reading in the last 24 hours means "not enough data", with no risk score | The shipped model never alarms without oxygen |
| 4 | Each sensor unit gets its own key, tied to its pond | One shared key would let any unit write to any pond |
| 5 | Model results are always labelled "simulated ponds" until real outcomes exist | All current results are on simulated data |
| 6 | Template wording stays the default until an adapter beats it in L4 | The app must work with no GPU |
| 7 | Nothing is pushed while the repo is public | The audit and this file describe security holes that are still open |

**Left out of this goal:** image and sensor fusion (no weights), outbreak clustering, voice calls for farmers without smartphones, an on-device model, and the extension-officer app mode. The image route only has to fail safely.

## How the eval works

`evals/` is written in B0, before any fix. It talks to a running stack over HTTP and a real browser, and it imports nothing from `app/`. The model checks may call the simulator to make data, but they work out the right answers themselves.

- `make eval N=k` starts a clean database, runs checks for B0 to Bk, prints `id | status | expected | got | evidence`, and saves the same as JSON in `evals/results/`.
- The last line is `EVAL build=k pass=.. fail=.. blocked=.. missing=.. stuck=.. commit=..`. Exit code is 0 only if fail, missing and stuck are all 0. A check that did not run is `missing`, never a pass.
- A check can be BLOCKED only if this file gives it an H number. Everything that does not need the outside input must still pass against a stand-in.
- `make eval-selftest` plants errors and confirms each is caught.
- Once B0 is reviewed, the checks are locked by hash. Correcting a wrong check needs its own commit, the reason in `docs/goal/DECISIONS.md`, a self-test rerun and the reviewer's agreement.

### The loop inside every build

1. Write the build's checks. Run them and confirm they fail for the reason the audit gives. If one already passes, find out why before building.
2. Build the smallest change that should make them pass.
3. Run `make eval N=k`. Choose the worst failure and name the first step that went wrong.
4. Make one fix, by rule and never by pond ID or test case. Rerun everything.
5. Keep the fix only if the target check passes and nothing that passed before now fails. Otherwise revert it.
6. A reviewer on a different model reads the diff without the decision log, and edits nothing. Fix what it proves, then rerun.
7. Commit on the `goal/bK-name` branch and update `PROGRESS.md`. If the GitHub repo is private, push the branch and open a draft pull request. If it is public, keep the commit local.

### Who does what

| Job | Model and effort | Reviewer |
| --- | --- | --- |
| Plan each build | Fable, high | – |
| B0, B2 to B5, B7 to B9 | Sonnet, medium; a bug that survives two fixes goes to Opus, max | Opus, high |
| Dashboard screens | Opus, medium | GPT-6.1 Sol or Fable |
| B1 and all sign-in work in B6 and B7 | Opus, xhigh | GPT-6.1 Sol, xhigh; mark the pull request "other-vendor review pending" if Codex is unavailable |
| Searches and renames | Haiku, low | Read every diff |

## The builds

### B0. Contract, evaluator and a green base

Depends on nothing. Includes `docs/CONTRACT.md`: one line per check with its source (spec section or audit item) and test name.

| ID | Check | Pass when |
| --- | --- | --- |
| B0.1 | Evaluator catches known defects | Run against `b074e9a`, checks for audited defects fail for the audited reason |
| B0.2 | Evaluator catches planted errors | Wrong number, missing part, invented cause, other farmer's record, future reading and a skipped check are each caught |
| B0.3 | Code base is clean | ruff, format, mypy strict and the contract test exit 0; at least 181 backend tests pass and none is skipped |
| B0.4 | CI covers both clients | CI runs the eval, the dashboard build and flutter test on every pull request |

### B1. Access and secrets

Depends on B0.

| ID | Check | Pass when |
| --- | --- | --- |
| A1 | Logs stay private | Farmer B calls `/v1/logs` with no pond ID, reads every page, and gets 0 of farmer A's records |
| A2 | Every route needs sign-in | Listed from the OpenAPI file, all `/v1` routes return 401 with no credentials, except health, login and OTP |
| A3 | Districts are enforced | A Nagapattinam officer gets 403 for a Thanjavur pond on detail, logs, risk, forecast, events, twin, what-if, time series, twin view and writing a log; unfiltered logs show only their own district |
| A4 | Login codes stay secret | `dev_otp` appears only when `APP_ENV=development` and a second explicit switch is on; both are off by default and in Compose; known and unknown numbers get the same reply |
| A5 | Sensor posts need the right key | No key, a wrong key and another pond's key all return 401 and store nothing |
| A6 | Password guessing is limited | The 11th wrong password in 15 minutes returns 429, and a correct one works after the wait |
| A7 | No published password | The old admin password is in no tracked file and not in the built dashboard; the seed script reads it from the environment |
| A8 | Production is closed | With `APP_ENV=production`, `/docs` and `/metrics` are not public, and the app refuses to start with default secrets |
| A9 | Dependencies are safe | `npm audit --omit=dev` and `pip-audit` show no critical or high finding that has a fix |
| A10 | Unfinished routes fail safely | The image route gives 401 without login and 503 "not available" with it, never 500; `/v1/ask` does the same until B5, when K1 to K3 replace that half |

The live checks need fixed names for three things B1 adds:

- `DEV_OTP_ENABLED` is the second switch in A4, off by default.
- `LOGIN_ATTEMPT_WINDOW_SECONDS` is the A6 window, 900 by default. A 429 reply carries `Retry-After` in seconds.
- `POST /v1/ponds/{pond_id}/device-key` is for staff and admin only and returns `{"device_key": "..."}` for that pond (A5).

### B2. An honest dashboard

Depends on B1. All checks run with mocks off.

| ID | Check | Pass when |
| --- | --- | --- |
| D1 | Every page works on real data | A browser opens every page and sidebar link with no crash, no console error and no failed request |
| D2 | Pond page matches the API | Risk shown equals `risk_score`, and each chart plots as many points as the API returned |
| D3 | No invented numbers | Load two databases with different data: every figure on Model Operations, Analytics, Worklist, Map and Broadcaster either matches that session's API reply or is labelled "sample data" |
| D4 | Broadcasts reach the right people | A Nagapattinam advisory is stored for Nagapattinam and a Thanjavur farmer's default list does not show it; text marked Tamil is Tamil, and without a translation the send is refused |
| D5 | Empty and error states are plain | With no data, or the API stopped, each page says so and shows no figure |

D4 note: `GET /v1/advisories` filters by district only when the caller passes one, so the farmer's own district must become the default.

### B3. Real pond data

Depends on B1. This build feeds B4, B5 and B6.

| ID | Check | Pass when |
| --- | --- | --- |
| R1 | Farmer logs survive | Feed given, deaths, feed tray and water colour read back exactly; sending the same `client_log_id` twice stores one record |
| R2 | Nothing is dropped silently | An unknown field in a log returns 422 and names the field |
| R3 | A farmer can be onboarded | On an empty database, the API alone creates a farmer, pond and crop; that farmer signs in, sees only that pond and posts a log |
| R4 | Weather is real | Each pond gets hourly weather with its source and fetch time; if the source is down, the data is marked stale and never replaced by a constant |
| R5 | No placeholder reaches a model | Feed totals, rain, wind and biomass match hand-worked values on 3 ponds; a missing input is marked missing. `FEED_KG_PLACEHOLDER` and its neighbours are gone from the scoring path |
| R6 | Migrations keep data | A filled database from `b074e9a` goes up, down and up again with every old record intact |

### B4. Numeric models that can be trusted

Depends on B3. Test on ponds from a new random seed, split by pond, never used for training or tuning.

| ID | Check | Pass when |
| --- | --- | --- |
| M1 | Oxygen label is tonight | In 100% of rows the label equals the coming night's minimum, worked out separately from hourly readings |
| M2 | No feature sees the future | Cut each pond's history at prediction time and recompute: every feature in the oxygen, growth and risk tables is unchanged |
| M3 | Oxygen model earns its place | Error is at least 15% below "same as last night", and it catches at least 40% of newly stressed nights; false warnings are reported beside it |
| M4 | Risk score is a real probability | Brier score is 0.090 or lower, and every band holding 200 or more rows is within 0.10 of what happened |
| M5 | Alerts are useful | Threshold chosen on validation data; on test data, recall is at least 75% with under 1 false alarm per pond-week |
| M6 | Missing oxygen is admitted | With no oxygen reading in 24 hours, the API returns "not enough data" and no score, and the dashboard lists the pond as unmonitored. Results are also reported for hourly, twice-daily and no oxygen |
| M7 | Windows count hours | The same pond read hourly and every minute gives features within 5% |
| M8 | Training matches serving | The same history gives the same features through the training code and the API |

Two causes to fix at source:

- `night_key` in `sim/features.py` assigns 18:00 to the night that has passed. For an 18:00 row the target is the next night's value.
- `do_amplitude`, `tan_slope_3d` and `alkalinity_trend_7d` use whole-day figures, so the 06:00 risk rows include readings from later that day. `night_do_min_3d_trend` does the same in the 23:00 growth rows. Use trailing 24-hour windows.

Trial runs on 16 December show M3 and M4 can be met. On 60 unseen simulated ponds, a corrected oxygen model had a mean error of 0.166 mg/L against 0.224 for repeating last night, and caught 86 of 149 newly stressed nights. Calibrating the risk model on validation ponds cut its Brier score from 0.120 to 0.077. At a threshold near 0.20, recall was 82% with 0.94 false alarms per pond-week.

### B5. Ask and what-if

Depends on B4.

| ID | Check | Pass when |
| --- | --- | --- |
| K1 | Answers use this pond | A low-oxygen shrimp pond, a healthy tilapia pond and a pond with no oxygen reading get different answers, each with its own species, day and stored values |
| K2 | Answers fit the question | 30 hand-written cases on feed, oxygen, disease, harvest and off-topic all get the right kind of answer. Disease answers say "consistent with", how to confirm and whom to call. No reply contains prompt text |
| K3 | Missing evidence is named | The reply names the missing reading and gives no feed quantity |
| K4 | What-if runs the simulator | No change equals the baseline; more aeration raises the overnight minimum in a low-oxygen pond; more feed never raises it; unknown fields return 422 |
| K5 | Missing oxygen is never zero | What-if declines when oxygen is absent |
| K6 | Explanations are labelled honestly | With no model running, `/v1/reason` returns template text marked "template", not a Qwen version name; a rejected number leads to the template, not a 500 |

`tests/integration/test_advisory_ask.py` line 127 asserts "day 52 of culture", so it protects the defect. Replace it with K1. For K4, `PondSimulator` always starts from stocking and takes only aeration yes or no. It needs a starting state and hourly aeration, water-exchange and feed schedules.

### B6. Farmer app on the real backend

Depends on B3 and B5. Merge `farmer-application` into the goal branch first; the only conflict is `.gitignore`.

| ID | Check | Pass when |
| --- | --- | --- |
| F1 | Merge loses nothing | All backend tests still pass, and flutter analyze, flutter test and the Android release build exit 0 |
| F2 | App and API agree | Every route and field the app sends is accepted by the running API |
| F3 | Sign-in lasts | The app stays signed in across 2 hours, offline included; logout and a reused refresh token are both rejected afterwards |
| F4 | Offline logs arrive once | Log 5 times offline, kill the app during sync, reopen: exactly 5 records |
| F5 | The log screen is complete | Feed, deaths, tray, colour and optional test-kit oxygen are entered in the app and read back from the database |
| F6 | Account and device routes exist | Device registration, mobile config and deletion request each work and need login |

### B7. Delivery, jobs and Tamil

Depends on B4 and B6.

| ID | Check | Pass when |
| --- | --- | --- |
| N1 | Critical alerts are delivered | One alert sends one push, then SMS if push fails; failures are stored as failed and retried (live send: H1) |
| N2 | Login never pretends | With no SMS provider in production, the OTP request returns 503 and not "sent successfully" (live send: H1) |
| N3 | Nightly jobs run | Weather, forecast and risk jobs run on schedule; kill one and the next run catches up without duplicates |
| N4 | Dashboard updates itself | A new alert appears within 5 seconds without a reload |
| N5 | Tamil keeps the numbers | Every number and unit survives translation, checked after translating; glossary terms are used; without keys, the original language is shown and labelled (live translation: H2) |

### B8. Language model

Depends on B5.

| ID | Check | Pass when |
| --- | --- | --- |
| L1 | Validator closes its gaps | 0 of 40 planted errors accepted, including numbers in words, pond-ID digits and a right number on the wrong quantity; at most 1 of 50 good answers rejected |
| L2 | Training data is varied | With numbers masked, at least 25% of M1 and M2 answers are distinct, and no test pond appears in training (M3 is at 28% today) |
| L3 | One adapter is served | M3 answers all 200 test items through the API, and no invented number reaches the reader; two retries, then the template (H3) |
| L4 | The model earns its place | On 50 cases, a blind reviewer compares adapter and template. Run the adapter twice to measure noise; switch it on only if it gains at least max(3, noise + 2) cases and breaks none. The check passes when the measured result sets the default (H3) |

### B9. Evidence and release

Depends on everything above.

| ID | Check | Pass when |
| --- | --- | --- |
| E1 | Simulator claim matches the evidence | Cleaning rules for the Guntur data are written before the rerun; the script reports error and range overlap; no page says "validated" unless the report supports it |
| E2 | Datasets are provable | Every entry in `manifest.yaml` has a matching file hash, or is removed |
| E3 | Feed quantities have a source | Each comes from a digitised manufacturer table with its page, or the app shows no quantity |
| E4 | Model cards and evaluation report exist | Built by script from eval results, with training data, limits and the words "simulated ponds" |
| E5 | A stranger can run it | Fresh clone, Compose up, migrate, full eval passes; the Caddy file validates; the backup restore drill works |
| E6 | Full farmer journey | One scripted run: register, sign in, log offline, sync, low oxygen, alert, advice, officer sees the same pond and numbers |

## What only people can supply

| ID | Input | Suggested owner | What still gets built without it |
| --- | --- | --- | --- |
| H1 | SMS and Firebase credentials | Prabhu | Full flow against a test provider |
| H2 | Bhashini keys, and a Tamil speaker to check wording | Arun | Number checks, glossary and fallback |
| H3 | M3 adapter weights and the RTX 5070 | Suchit | Serving client, retries and template fallback |
| H4 | Files behind the four unproven datasets | Vishi | Entries are removed, so E2 can still pass |
| H5 | Digitised feeding tables | Vishi | Quantities stay hidden, so E3 can still pass |

Two more jobs sit outside the eval. Someone with access must change the live admin password and any reused secret found in git history. The team must also get an oxygen probe or test kits to pilot farmers, because without oxygen there are no risk alerts.

## What the final report must contain

`docs/goal/REPORT.md`: the final table, each BLOCKED or STUCK check with what would clear it, model results beside their baselines, every check that was corrected and why, and what was not tested. If nothing was left untested, say how that was confirmed.