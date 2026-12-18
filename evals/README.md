# AquaVerse evaluator

Use Python 3.11, uv, Docker and Node 22 with npm.

```sh
uv sync --locked --extra dev --extra eval --python 3.11
.venv/bin/playwright install chromium
make eval-selftest
make eval N=0
```

The runner starts two disposable loopback stacks with separate migrated databases. One uses the historical checkout and one uses the current source. Set `EVAL_BASELINE_TREE` to use a clean worktree at `b074e9a`. Otherwise the runner extracts that revision from local Git history. The Docker CLI's active context is used unless `DOCKER_HOST` is set. Where the Playwright installer is unavailable, set `EVAL_CHROMIUM` to the absolute path of an installed Chromium-compatible browser.

D2, R2, K2 and K4 use the same acceptance functions against both stacks. D2 compares rendered chart point counts and risk with the API. Its positive control uses the dashboard's rendered risk and chart hooks `pond-risk-score`, `pond-timeseries-chart` and `pond-forecast-chart` with `data-point-count`. The baseline reports the audited render fallback before those hooks exist. K2 uses a deterministic topic rubric across 30 questions.

```sh
.venv/bin/python -m evals.runner --compare --build 1 --baseline-tree /path/to/baseline/worktree
make eval N=1
```

A1–A6, A8 and A10 send real requests to the disposable stack as two farmers, two district officers, an admin and a signed-out caller. `evals/live.py` adds those people, their ponds and their logs. A4, A6 and A8 also restart the app with different settings, without any local `.env`. The names B1 must use are listed at the top of `evals/access.py`. `evals/access_fixture.py` is a small correct app that the self-test breaks in one way at a time.

A7 scans the tracked source and a fresh bundle for the historical credential without printing it. A9 runs npm and Python package audits against the locked runtime inputs.

Current product checks become gates in their assigned build. B0 uses the four audited functional failures as calibration evidence and requires both stacks to run without execution errors. Fixture mutations exercise the actual acceptance functions. A run exception is `ERROR`, and a result can be `BLOCKED` only for a named input listed for that check in GOAL.md with a passing stand-in result.

Each run writes separate historical and current results under `evals/results/`. Cumulative runs also retain lint, type, format, pytest and self-test evidence. The results directory is ignored by Git.
