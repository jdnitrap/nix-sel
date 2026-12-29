# Style guide: nix-sel

These rules apply to every file in this repository — design docs, ADRs,
roadmap entries, and future code. They are load-bearing: a contribution that
violates them is incomplete, not merely imperfect.

## One idea per sentence

If a sentence contains two ideas joined by "and" or "but", split it. A
reader should never hold more than one claim in working memory per sentence.

## Open with the plain version

Every section — every doc, every ADR, every module comment — opens with one
sentence a non-expert can repeat back. Mechanism, jargon, and caveats come
after. If you cannot write that sentence, you do not yet understand the
section well enough to write it.

## Define jargon on first use

Terms like CIL, MCS, AVC, side-map, and derivation get a one-line plain
definition the first time they appear in a document. After that, use them
freely. Never assume the reader arrived from another doc.

## One sentence, one job

A sentence that explains *and* justifies *and* warns is three sentences.
Separate them.

## Modularity in prose mirrors modularity in code

Each section stands alone: a reader who opens it mid-document understands
it without the preceding sections. Cross-references point to specific
sections by name, not "see above".

## Complexity must be named and justified

When a design introduces a mechanism that is not the obvious default, the
doc names it, states what problem it solves, and states what it would cost
to remove. Unjustified complexity is a defect.

## Code follows the same rules

When implementation begins:

- One function, one job. If it needs a comment to explain what it does,
  split it.
- No abstraction before the second use. The first copy is allowed to be
  ugly; the second copy is the signal to extract.
- Names say what the thing is, not how it works internally.
- Public interfaces (module options, CLI flags, JSON fields) get a one-line
  plain description in the same file, above the definition.
- A test name states the behavior being verified in plain language.

## The idiot test

Before merging any doc or code change, ask: could someone who has never
seen this repository understand the change from this file alone? If not,
rewrite until yes.
