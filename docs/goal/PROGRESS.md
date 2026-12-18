# AquaVerse build progress

| Build | Branch | State |
| --- | --- | --- |
| B0 | `goal/b0-contract` | Evaluator revised after independent review. B0 approval pending. |
| B0.4 | `goal/b0-contract` | configured, not yet run on GitHub |
| B1–B9 | Pending | B1 requires approval after B0 review. |

The four functional acceptance checks now use the same code on `b074e9a` and the current checkout. A crash, timeout or setup error cannot satisfy the baseline calibration. The self-test rejects an always-PASS or always-FAIL R2 in a temporary evaluator copy. BLOCKED requires a specific H input listed for the check and evidence of a passing stand-in.

A1–A6, A8 and A10 now send real requests. The reviewer ran them on 17 December against `b074e9a` and `77eb6be`: all eight failed on both, for the reasons the audit gives, and all eight passed against a throwaway fix. That run used plain PostgreSQL 16 with PostGIS and tables created from the models, not TimescaleDB, the migrations or Docker. The full Docker run is still to do here. R2 and K4 read validation errors from the app's `errors` list; they looked in `detail` before and would have rejected a correct fix.

A9: the lock file holds old versions with 104 fixable advisory entries in 14 packages. The newest allowed versions have 7 entries in 3 packages and none has a fix, which matches the audit. No B1 product changes have been made.

The prior B0 run passed 181 backend tests and three contract tests with zero skips, and the local dashboard build and 51 Flutter tests passed. The baseline's three contract tests already passed with the locked versions. CI now uses `uv sync --locked` for every Python job so the contract test sees the same dependency versions. The public repository has received no pushes for B0.
