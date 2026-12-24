# Mobile app status

As of 24 December 2026, branch `feat/mobile-backend-integration`.

"Tested" means an automated test exercises it. "Live" means the app's real client, session and sync code ran against a running server with a real database. "Phone" means it was used by hand on one Android phone (realme RMX3868) with the demo server. The upgrade import has not been on a phone yet.

## Working in automated tests

| Area | What it does | Evidence |
|---|---|---|
| Launch | Opening animation, introduction in four languages, role choice (wording only), sign-in. Returning users go straight in without a code. | `test/flows_test.dart`, `test/unit/route_guard_test.dart` |
| Sign-in | Code request and check, resend wait, attempt limits, rotating refresh tokens, sign-out on the server, expired and restricted accounts. Officers must be created by an administrator. | `test_verification.py`, `test_auth_rbac.py`, live |
| Offline records | The farmer sends one thing, a photo of the water; every value comes from the pond's sensors. Photos, ponds, crops, visits and tasks are saved on the phone first, marked until the server has them, and sent once each. Refused entries are shown with the reason. Readings, feed and deaths entered in an earlier version are still sent. | `test/unit/sync_engine_test.dart`, `test_mobile_api.py`, live |
| Farmer screens | Today, Ponds, Log, Ask AI, Crop, pond page with three-day oxygen chart | `test/screens_test.dart` |
| Officer screens | Overview, Farms, Triage, Visits, Aqua AI, visit and task forms | `test/screens_test.dart`, `test/flows_test.dart`, live |
| Alerts | List, "I have seen this", feedback on whether an alert was right, notification history | `test_alerts.py`, `test/screens_test.dart` |
| Home-screen widget (Android) | The pond's name, condition and oxygen with the time and source of the reading, what to do, and with more height pH, temperature and ammonia. Redrawn after every sync and background check. Android also redraws it about every half hour, so "Good" becomes "Not known" once the reading is four hours old, without a connection too. Emptied on sign-out. Settings offers to add it. | `test/unit/pond_widget_test.dart`, `test/flows_test.dart` |
| Aqua AI | `POST /v1/chat`. With an LLM connected, its reply is shown only if its numbers, units and language pass the checks; otherwise the answer is built from the farm's own records. Offline it uses saved readings and a built-in guide. **Tested with a stand-in LLM only.** See [AQUA_AI_ENDPOINTS.md](AQUA_AI_ENDPOINTS.md). | `test_chat.py`, `test_chat_api.py`, `test/flows_test.dart`, live |
| Waiting | Saved data is shown first, then the server's answer. Until there is any, each area shows a placeholder in its own shape; "no alerts" and the like are said only after the first update. Taps, results and failures can be felt if the phone's touch feedback is on. **Vibration not yet confirmed on a phone:** the test phone has touch feedback switched off. | `test/loading_test.dart`, `test/unit/sent_photos_test.dart` |
| Languages and display | Tamil, English, Telugu, Hindi; light and dark; text up to twice the normal size | `test/screens_test.dart` |
| Demo | `scripts/seed_demo.py`: 9 accounts, 8 ponds (one per farmer), 8 scenarios. Refuses to run in staging or production. Its readings are labelled as simulated everywhere. | run by hand |

A pond without a reading in the last four hours is shown as "Not known", never as good.

## Partly working

- **Forecasts and risk** come from the project's existing models. The app shows them only when the server has enough recent data. Their accuracy on real ponds has not been measured.
- **Harvest, growth, feed and deaths**: weight, survival and harvest estimates need sampled body weight, which nothing records, so the crop page says so. Since farmers enter no values, feed and deaths are no longer recorded either.
- **Photos are not analysed.** They are kept beside the sensor readings of that moment. No model in the repository can read a water photo.
- **Digital twin**: the server says where its state comes from. The app does not use it.
- **Translations** in Tamil, Telugu and Hindi were written without a native reviewer. They need one before farmers rely on them, above all the safety guidance.

## Built, but needs something to be verified

| Feature | Needs | Until then |
|---|---|---|
| Real SMS codes (Twilio Verify) | `TWILIO_*` values in the server's `.env` | Demo servers return the code in the reply. Staging and production refuse to start without Twilio. |
| Instant push notifications (FCM) | A Firebase project with two Android apps, `com.aquaverse.aquaverse_farmer_app` and the same with `.demo`; its `google-services.json` in `android/app/`; its service account key at the server's `FCM_SERVICE_ACCOUNT_PATH` | The app checks for new alerts in the background, about every 15 minutes, later when the phone's battery saver delays it. Settings then says so and opens the phone's page to change it. A push also refreshes the widget (written, not run). |
| Dark mode, rotation and the officer screens on a phone | More time with a phone | Tested with stand-ins only |
| Upgrade from version 1.0.0 | A test phone with the old version. Entries for its made-up ponds cannot be assigned automatically (see `AUDIT_CLOSEOUT.md`). | Tested on a database written by the old code |
| Gemini Nano | A check that a reworded answer keeps its meaning | Switched off. The built-in guide answers offline. |
| Asking by voice (microphone) | A person speaking to the phone in each language | Written to say so when it is not available |
| Photo upload | S3-compatible storage. Tested against a stand-in server, not MinIO or R2. | Photos wait on the phone |

## Seen on a phone

- Signing in, the Tamil screens, the first sync, a reading saved offline and sent once.
- A water photo from the camera, uploaded and shown on the pond page with the sensor readings of that time.
- Listen in Tamil, English, Telugu and Hindi with Google's speech app. Telugu used an online voice, and Hindi did the first time; without internet they need the voice installed in the phone's text-to-speech settings. The app says so when the voice cannot be reached (tested, not tried offline on the phone).
- A sensor reading of 1.2 mg/L oxygen as a critical Tamil notification, with the app in the background. The phone had no connection to the server until 21:35; the alert came with the next check at 21:38. Alerts need a connection: a phone without one shows them when it is back.
- An alert while the app was fully closed: an officer's task made at 10:12 appeared as a Tamil notification by 10:18.
- The home-screen widget, added from Settings. With the app closed, a sensor reading of 1.2 mg/L sent at 08:53 turned the widget red and raised a critical Tamil notification at 09:06, the phone's next background check. Signing out empties the widget.
- The oxygen estimate rests on the pond's past days only. It said "5 to 5 mg/L" with 3.6 mg/L measured, so the pond page and Aqua AI now withhold it once the pond is below it. That change is tested, not yet seen on the phone.
- The demo as a release build (19 MB, `flutter build apk --release --target-platform android-arm64 … -P demo=true`): with answers held back nine seconds, Today, Pond, Photo, Crop and Aqua AI each showed their placeholder, then the data. After closing the app it opened in 0.8 seconds with the saved pond and no server. Scrolling the pond page: 532 frames at 60 per second, none dropped.

## Not done

- iOS: usage texts are set, but it has not been built. Its home-screen widget would need an extension made in Xcode.
- Release signing key, Play Store listing, crash reporting.
- A map of farms.

## Android build

- Demo APK (debug, 122 MB, all processor types): builds. `README.md` has the command. It expects the demo server at `127.0.0.1:8000`, so run `adb reverse tcp:8000 tcp:8000` first.
- It asks for internet, notifications and microphone. It does not ask to read SMS.
- Release APK: needs `android/key.properties` and fails without it. There is no release key yet. Do not build it with `--no-pub` after a debug build: the plugin list then still holds a test-only plugin and compiling fails.

## Last full run

App tests, backend tests and `flutter analyze` on 24 December 2026, the rest on 23 December:

| Check | Result |
|---|---|
| Backend tests (`tests/`) | 373 passed, 1 skipped |
| App tests (`flutter test`) | 97 passed |
| App against a running server (`test/live`) | 7 passed, three times in a row |
| `flutter analyze` | no issues |
| Dashboard | `npm audit` 0, lint, contract and build pass |
| `ruff check app tests scripts` | 20 findings from before (`main` has 49) |
| `mypy --strict app` | 63 errors from before, 31 of them in `ml/training` |
