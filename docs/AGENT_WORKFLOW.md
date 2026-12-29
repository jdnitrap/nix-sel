# Multi-agent workflow (Grok + Claude, local laptop)

Captured 2026-12-29. This is the operating procedure for the tmux two-pane
setup where Grok reviews and Claude builds.

## Roles

- **Claude (builder):** writes code and tests under strict instructions.
  Owns the implementation and the test suite. Does not self-review.
- **Grok (reviewer):** reads Claude's output files and pane output, checks
  against acceptance criteria and `docs/STYLE.md`, files findings as comments.
  Does not write production code in this loop.

## Protocol: three-way handshake

1. Claude finishes a slice and posts a **done signal** — one line in the
   shared channel meaning "implementation and tests complete, ready for review."
2. Grok reads the changed files (and Claude's notes file if present), posts
   a **reviewed signal** — one line meaning "reviewed, findings in comments"
   or "reviewed, clean."
3. Claude addresses findings, re-signals done. Loop until Grok's reviewed
   signal is clean.

## Signal contract (one line each, never paraphrased by the human router)

- Done: `DONE: <slice name> — <test command> passes`
- Reviewed: `REVIEWED: <slice name> — <clean | N findings>`

These two strings are the API between the agents. If either side changes
what they mean, the loop desyncs silently.

## Routing rule

The human (Johnathan) relays between panes but does not edit, summarize, or
rephrase agent output. Flattening kills context. Paste verbatim.

## Upgrade path: GitHub issues

When the tmux setup's scrollback loss becomes painful, migrate to GitHub
issues on the target repo:

- One issue per task slice, labeled `builder` / `reviewer`
- Acceptance criteria in the issue body
- Claude implements and comments progress; Grok reviews in comments
- Issue closes when the checklist is green
- Gives a permanent, grep-able record of every decision and disagreement
  across sessions — the tmux setup discards this every time the session ends

The handshake signals move into issue comments; the contract above still applies.

## What this is not

- Not CrewAI / LangGraph — those add framework overhead that fights the
  local-first, zero-dependency stance. Revisit only if the GitHub-issues
  loop proves too manual.
