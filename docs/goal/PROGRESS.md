# AquaVerse build progress

| Build | Branch | State |
| --- | --- | --- |
| B0 | `goal/b0-contract` | Four checks pass locally. Independent review pending. |
| B1–B9 | Pending | B1 requires approval after B0 review. |

The audited baseline is `b074e9a`. The separate baseline worktree reproduced four audit findings over HTTP and Chromium. D2 reached the pond error boundary after a real risk response, R2 accepted and discarded an unknown log field, K2 returned the same embedded prompt for feed and disease questions, and K4 ignored the aeration control. Baseline Ruff reported 49 findings and six unformatted files. The three backend contract tests already passed with the resolved Python dependencies, so the audit's schema drift did not reproduce.

The local B0 evaluation passed Ruff, the Ruff format check, strict mypy, three contract tests and 181 backend tests with zero skips. The evaluator self-test caught all six mutations. The dashboard built and Flutter passed 51 tests. The GitHub Actions jobs are configured for all pull requests and await a hosted run. The public repository has received no pushes for B0.
