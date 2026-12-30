# Changelog

Releases of the `core-skills` plugin. Releases before 0.34.0 are recorded in their release commits
only (`git log -- plugins/core-skills/.claude-plugin/plugin.json`).

## [0.35.0] - 2026-12-30

### Removed

- `shepard`'s watch reads GitHub alone. The review bus it could also read was shut down on
  2026-12-29. `pr-watch.sh` no longer takes `--source`, prints no `[bus]` lines, reads no token and
  no longer uses curl. The GitHub lines are unchanged.

## [0.34.0] - 2026-12-21

### Changed

- `shepard` works with crit's comment commands, in a new § 6 of its crit reference. A cycle of
  replies without a push starts the next round with `@crit-ai review`. A late review gets one
  `@crit-ai status` before anyone concludes that crit is down. A finding the session cannot follow
  gets `@crit-ai explain` before a disposition. A session never writes `@crit-ai pause`.
- `shepard` may write `@crit-ai dismiss <reason>`, but only for an ACCEPTED finding, with the
  reason an ACCEPTED reply needs. Never for a finding it thinks is wrong: that stays a refutation
  crit can check. Every dismiss is named in the report with its reason, because it settles the
  thread for good in the name of the session's user. On a PR that user opened, one
  `@crit-ai review` follows, because crit does not approve there by itself.
- crit reacts `eyes` on a command it takes. No `eyes` within about 30 seconds means the repo does
  not take commands, and the session uses each command's fallback: for `review`, a new review
  request for `crit-ai` through GitHub, as before.
- The limit "ask for a round once" is gone: every cycle of new replies may ask for its round. The
  review budget of `shepard` still bounds the rounds.
- `shepard` no longer says that resolving a thread by hand settles it. A resolve by hand settles
  nothing: crit reads the thread again. A dismiss settles it for good.
