# Audit closeout

Status of the findings in [AQUAVERSE_AUDIT_REPORT.md](AQUAVERSE_AUDIT_REPORT.md) as of 23 December 2026, on the uncommitted working tree of `feat/mobile-backend-integration`.

**The release hold stays.** Every finding has a code change, but AV-07 is closed only for entries of real ponds, and the items under "Still open" need a key, an account, a device or a person that was not available here.

"Tested" means an automated test covers it. "Checked" means it was done by hand once. "CI job added" means the job is written; it has not run yet, because nothing was pushed.

## Release blockers

| ID | What changed | Evidence |
|---|---|---|
| AV-18 | MapLibre GL JS 5.24.2, unused `deck.gl` removed, other flagged packages updated | `npm audit`, development packages included: 0. Checked: the map in a browser. CI job added. |
| AV-01 | Each dashboard sign-in has its own data cache; ending it cancels its requests. A late 401 only ends the session that sent it. Signing out ends the session on the server and in other tabs. | Checked with two officers of two districts, with answers that arrived after the change of account |
| AV-02 | No demo credentials in the login page, seeds or build. Seeds start only when `APP_ENV` is set to `development` or `demo`, take passwords from the environment, and label readings as simulated. | Checked: unset, staging and production are refused. CI job added: it searches the build for the old credentials. |
| AV-03 | Every request checks that the account and its session are still active, and uses the current role and district | `test_mobile_api.py`, `test_hardening.py` |
| AV-04 | Each sensor has its own key, tied to one pond, that can be replaced or withdrawn | `test_sensor_ingest.py` |
| AV-05 | Empty and future readings are refused. Status, risk and "blind" rest on the oxygen reading's own time, on the server and in the app. A worse reading raises an open alert's severity. A low-oxygen pond no longer turns "good" when its alert is marked as seen. | `test_timelines.py`, `test_risk.py`, `sync_engine_test.dart` |
| AV-06 | The source of twin data is stated; the dashboard shows no invented values | `test_twin.py`, checked in a browser |
| AV-07 | **Partly closed.** Entries of version 1.0.0 are taken over when the server knows their pond. The rest stay on the phone and are counted. See below. | `legacy_import_test.dart`, on a database written by the old version's own code, and live: the server accepted the converted entries. Not done on a phone. |
| AV-08 | A release build without the release key fails. `tool/check_release_signature.sh` compares an APK's certificate with the expected one. | Checked: a release build without the key was refused. CI job added. No signed build exists yet, so the certificate script has not been used on one. |
| AV-09 | The server stores pushes and retries them. The app relies on push only after the server accepted the phone's registration, and still shows what was not pushed. Critical alerts are never cut by the display limit. | `test_timelines.py`, `notifications_test.dart`. Checked: an alert arrived on a phone while the app was closed, before the last change to how notifications are chosen and shown. No real push was sent. |
| AV-19 | The server says that multimodal risk is unavailable while its model files or PyTorch are missing. The calibrator is read as plain numbers, not as a pickle. | `test_hardening.py` |

## Pilot findings

| ID | What changed | Evidence |
|---|---|---|
| AV-10 | Records go to the crop that was running when they were taken | `test_timelines.py` |
| AV-11 | A pond taken away takes its records with it, except unsent ones. A new pond brings its older records, also after a failed attempt. | `sync_engine_test.dart`, `test_timelines.py` |
| AV-12 | Uploads have limits on size, type and number, are inspected, and expire. A retried photo keeps its id. | `test_hardening.py`, `sync_engine_test.dart`, against a stand-in for S3 |
| AV-13 | Failed password sign-ins are limited per address and per account | `test_hardening.py` |
| AV-14 | Metrics use route names and need a token. Pond summaries are read in batches, once per sync. | `test_hardening.py`. No load test. |
| AV-15 | Stranded report jobs are picked up again, and access is checked again at download. Redis no longer discards queued jobs. | `test_hardening.py` |
| AV-16 | `infra/docker-compose.prod.yml`: private database and Redis, no default secrets, one proxy. `/v1/ready` checks the database and Redis. Migrations are tested from an empty database. Backup and restore scripts. | `test_migrations.py`, `test_hardening.py`. Checked: a backup of the demo database was restored; cut, incomplete and damaged ones were refused. The production images have not been built or started; a CI job that builds them was added. |
| AV-17 | Answers are never reworded, on the server or the phone. The phone's model needs `--dart-define=AQUA_ON_DEVICE_AI=true`; staging and production servers refuse to start with rewording on. | `test_assistant.py` |

## Upgrading from version 1.0.0

Version 1.0.0 as it stands in commit `b074e9a` never talked to a server. It ran on built-in answers, with a made-up account (`usr-offline-1`) and made-up ponds (`pond-1` to `pond-3`). What it called "synced" never left the phone.

- After the first sync the app takes over entries whose pond the server shows to the signed-in account, unless another real account is known to have used the phone.
- Entries for the made-up ponds match no real pond, so they stay in the old file. Settings, "Not sent yet" says how many there are. Nobody but the farmer knows which pond they were meant for.
- Client ids are kept, so nothing is stored twice. The old file is never deleted; it is renamed once nothing is left in it.
- There are no photo files to move. The old app never saved any.

**Do not install this version over 1.0.0 on a phone with entries that matter** until someone has written them down or assigned them to ponds. This clone holds only one commit, so what earlier builds did is not known.

## Still open

| What | Who or what it needs |
|---|---|
| Does the old account `aquaverse_admin` exist on any server besides a demo? Its password is in the Git history. | Someone with access to those servers: look, then remove it or change the password |
| Final build on a phone | A connected, unlocked phone |
| Signed release, and an upgrade over version 1.0.0 with entries on a phone | The release key, a test phone |
| Entries of version 1.0.0 for made-up ponds, or on phones used by several accounts | The people who made them |
| Real SMS, push and object storage | Twilio and Firebase accounts, an S3 or R2 bucket |
| Starting the production compose file | A server. New values for every secret, including `METRICS_TOKEN`. |
| A key for every sensor in the field | Someone who can reach the sensors |
| Safety texts in Tamil, Telugu and Hindi | Native speakers who know aquaculture |
| Accuracy of the models on real ponds | Field records |
| Load on a full district, security advisories for the Python and Flutter packages | Separate checks; neither was run |
| iOS | A Mac. Nothing was built. |
| `ruff` (20) and strict `mypy` (63) findings from before this work | They keep the CI job "Lint & Type Check" red, and the contract job waits for it |
