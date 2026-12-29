# Agent workflow notes (Grok + Claude, tmux two-pane)

Captured 2026-12-29. This is process documentation for the human's local
development loop, not nix-sel design. Kept here because the repo is where
the sessions happen.

## Roles

- **Claude (builder):** writes code and tests under strict instructions.
  Owns implementation. Does not self-review.
- **Grok (reviewer):** reads Claude's output files and pane output, reviews
  code and tests against the acceptance criteria. Does not write code.
- **Human:** routes between panes, reads both, never summarizes or rephrases
  agent output before passing it along — flattening loses signal.

## Three-way handshake

1. Claude finishes a task and emits a fixed **done signal** into Grok's pane
   (a known trigger string, e.g. `TASK_DONE`).
2. Grok reads the output file Claude wrote, reviews code and tests, and
   emits a fixed **reviewed signal** back into Claude's pane
   (e.g. `REVIEW_DONE` plus pass/fail).
3. Claude acts on the review — fix or proceed — and the loop repeats.

**Contract rule:** define the two signals in one line each and keep them
identical across sessions. Handshake drift (signals meaning different things
to each agent) silently desyncs the loop. If a signal is ambiguous, the
receiving agent asks rather than guesses.

## Preferred upgrade: shared status file

Instead of typing into each other's panes, both agents append to one
shared JSONL log (task id, agent, signal, summary, path to artifacts).
Human still reads it but stops being the router; signals become grep-able
history instead of scrollback.

## GitHub Issues as the task bus (alternative / complement)

- One issue per task slice, labeled `builder` / `reviewer`.
- Acceptance criteria live in the issue body.
- Claude implements and pushes; Grok reviews in the issue comments.
- Issue closes when the checklist is green.
- Benefits over tmux: durable audit trail across machines and sessions,
  no scrollback loss, works when the human is not at the terminal.
- The tmux handshake remains for live iteration; GitHub issues own the
  durable record.

## What not to do

- Do not let Claude review its own code.
- Do not let Grok write code mid-review.
- Do not let the human rephrase agent output between panes.
