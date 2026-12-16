# AquaVerse evaluator

Use Python 3.11, uv, Docker and Node 22 with npm.

```sh
uv sync --locked --extra dev --python 3.11
uv pip install -r evals/requirements.txt
.venv/bin/playwright install chromium
make eval-selftest
make eval N=0
```

The B0 baseline check starts disposable Postgres and Redis containers, migrates and seeds the historical application, then talks to its HTTP server and Vite dashboard on loopback. It uses the Docker CLI's active context unless `DOCKER_HOST` is set. On systems where Playwright's browser installer is unavailable, set `EVAL_CHROMIUM` to the absolute path of an installed Chromium-compatible executable.

Use an existing clean checkout at the audited commit by setting `EVAL_BASELINE_TREE`. To see the audited product failures directly, run:

```sh
.venv/bin/python -m evals.runner --baseline-only --baseline-tree /path/to/baseline/worktree
```

In baseline-only mode, the probe rows report product failures and the last line reports whether the observed failures match the audit. The four probes cover the browser pond view, silent log field loss, repeated Ask replies and the ignored aeration control. The cumulative eval reports those probes under B0.1. Full acceptance checks for later builds receive `MISSING` until implemented.

Each cumulative run writes its table as JSON to a timestamped directory under `evals/results/`, alongside the baseline, self-test, lint, formatting, mypy and pytest evidence. The results directory is ignored by Git.
