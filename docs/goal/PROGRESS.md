# AquaVerse build progress

| Build | Branch | State |
| --- | --- | --- |
| B0 | `goal/b0-contract` | Evaluator revised after independent review. B0 approval pending. |
| B0.4 | `goal/b0-contract` | configured, not yet run on GitHub |
| B1–B9 | Pending | B1 requires approval after B0 review. |

The four functional acceptance checks now use the same code on `b074e9a` and the current checkout. A crash, timeout or setup error cannot satisfy the baseline calibration. The self-test rejects an always-PASS or always-FAIL R2 in a temporary evaluator copy. BLOCKED requires a specific H input listed for the check and evidence of a passing stand-in.

The B1 preflight reports source and configuration findings for A1–A6, A8 and A10. These findings do not establish end-to-end results. A7 checks tracked files and a freshly built dashboard, and A9 audits the locked dependencies. No B1 product changes have been made.

The prior B0 run passed 181 backend tests and three contract tests with zero skips, and the local dashboard build and 51 Flutter tests passed. The baseline's three contract tests already passed with the locked versions. CI now uses `uv sync --locked` for every Python job so the contract test sees the same dependency versions. The public repository has received no pushes for B0.
