# Development Process

How features get from idea to merged code in this repo. Claude Code reads this
file when asked about process; the skills named below carry it out.

Project-specific facts (repo mode, build/test/lint commands, planning paths)
live in `CLAUDE.md`, not here, so this file is the same in every project.

---

## 1. The shape of the work

```
Project ──► Features (F01, F02 …) ──► Phases (phase-01-…, phase-02-…) ──► Acceptance criteria
```

- A **feature** is one user-visible capability you could ship on its own.
  It gets a spec, a critique, a set of phases, one branch and one PR.
- A **phase** is a vertical slice of a feature: small enough to build, test and
  commit in one Claude session (about 1–5 files, roughly 300 changed lines or less).
- An **acceptance criterion (AC)** is one testable GIVEN/WHEN/THEN statement.
  Every AC has an ID (`F01-AC3`) and a named verification (a test, or a written
  manual check).

Features are planned **just in time**: only the feature you are about to build
gets decomposed into phases. A big PRD becomes a feature backlog first; each
feature is specced and phased when its turn comes, using what you learned
building the previous one.

---

## 2. The loop

```
 ┌───────────── one time per repo ─────────────┐
 │  /dev-setup   map repo, commands, docs/      │
 └──────────────────────────────────────────────┘
                     │
   per feature       ▼
 ┌──────────────────────────────────────────────────────────────────────┐
 │ 1 SPEC      /feature-spec "<idea>"      → features/F0N-slug/spec.md   │
 │ 2 CRITIQUE  /critique-spec F0N          → critique.md  (fresh context)│
 │             revise spec until READY; you mark spec APPROVED  ◄─ GATE  │
 │ 3 PLAN      /decompose F0N              → phases/phase-NN-*.md        │
 │             skim the phase list; reorder/trim                ◄─ GATE  │
 │ 4 BUILD     /tdd   (one phase per session, then /clear)               │
 │               plan → RED → GREEN → REFACTOR → commit per AC           │
 │               verifier subagent checks the phase (fresh context)      │
 │ 5 SHIP      /ship-feature F0N  sync, rebase, full gates, PR draft     │
 │             human review of the diff + PR text               ◄─ GATE  │
 └──────────────────────────────────────────────────────────────────────┘
```

| Stage | Skill | Entry condition | Exit condition (definition of done for the stage) |
|---|---|---|---|
| Setup | `/dev-setup` | A git repo (new or existing) | `CLAUDE.md` has working Commands; baseline build + tests green; `docs/` created |
| Spec | `/feature-spec` | An idea, issue or PRD section | `spec.md` with numbered ACs, non-goals, verification matrix, open questions |
| Critique | `/critique-spec` | `spec.md` in DRAFT | `critique.md` scores READY or READY WITH CAVEATS; you set spec `Status: APPROVED` |
| Plan | `/decompose` | Spec APPROVED | Phase files exist; every spec AC is covered by some phase; PROGRESS updated |
| Build | `/tdd` | Phase TODO, previous phase DONE, tree clean | All phase ACs checked, verifier says PHASE COMPLETE, gates green, committed |
| Ship | `/ship-feature` | All phases DONE | Rebased on latest base, full gates green, feature-level verification, PR text written |

The three **human gates** are where your judgment matters most: approving the
spec, sanity-checking the phase list, and reviewing the final diff. Everything
else is automated and checked by something other than the agent that wrote it.

---

## 3. Folder layout

```
CLAUDE.md                     # project rules + Commands (single source of truth)
docs/
  PROCESS.md                  # this file
  PROGRESS.md                 # "Now" block + feature table + phase tables
  ARCHITECTURE.md             # codebase map (written by /dev-setup, kept current)
  FUTURE.md                   # parking lot: ideas and refactors found mid-build
  PRD.md                      # optional, for greenfield or large initiatives
  features/
    F01-ai-summary/
      spec.md
      critique.md
      pr.md                   # PR description written at ship time
      phases/
        phase-01-summary-service.md
        phase-02-toolbar-action.md
```

Status values in `PROGRESS.md`:

- Feature: `IDEA → SPEC → APPROVED → PLANNED → BUILDING → SHIPPED → MERGED`
- Phase: `TODO → IN-PROGRESS → DONE` (or `BLOCKED` with a reason)

---

## 4. Branches and repo modes

`CLAUDE.md` declares one of two modes.

### Mode `own` (your project)

- `main` is protected: changes arrive only by merging a feature branch.
- Feature branch: `feature/F0N-slug`, created from `main`.
- Ship: rebase on `main`, gates, PR (or fast-forward merge for solo work).

### Mode `fork` (extending someone else's project, e.g. Postie)

```
upstream/main ──► main  (pure mirror; never commit here)
                    │
                    └──► dev  (mirror + docs/ + CLAUDE.md + your shipped features)
                           │
                           └──► feature/F0N-slug  (where work happens)

upstream/main ──► pr/F0N-slug  (clean branch: feature's code commits only → upstream PR)
```

- **Sync** (start of every work session, and before shipping):
  `git fetch upstream && git switch main && git merge --ff-only upstream/main && git push origin main && git switch dev && git merge main`
- Feature branches start from `dev` and are rebased onto `dev` before shipping.
- **Keep your footprint in upstream's files small.** Every upstream sync merges
  their changes into yours, so prefer new files, extensions and small hook
  points over edits scattered through files upstream changes often.

`CLAUDE.md` also says whether features go upstream (`Upstream PRs: yes | no`).

**Upstream PRs: no** (a local-only fork). Shipping = rebase onto `dev`, full
gates, fast-forward `dev`. No `pr/` branches, no PR text for anyone else.
Planning files can sit in any commit, though the `plan(F0N):` prefix still
keeps the history readable.

**Upstream PRs: yes.** Additionally:

- **Planning stays out of upstream PRs.** Code commits never touch planning
  paths (`docs/`, `CLAUDE.md`, `.claude/`); planning updates go in their own
  commits prefixed `plan(F0N):`. At ship time, `pr/F0N-slug` is built from
  `upstream/main` by cherry-picking only the code commits, and a check confirms
  no planning path leaked in.
- Match upstream's style exactly: their formatter and linter (or none), their
  naming, their test style. Never reformat files you did not need to change.
- One-time: `git config rerere.enabled true` so repeated rebase conflicts
  resolve themselves.

---

## 5. Quality gates

Defined once in `CLAUDE.md` → `## Commands`. Skills, hooks and the verifier
all call those commands and never invent their own.

| Gate | When | Runs |
|---|---|---|
| Targeted test | Every RED and GREEN step | The single test for the current AC |
| Phase gate | End of each phase | Build + full test suite + lint (if the project has one) |
| Verifier | End of each phase | Independent subagent re-runs tests and reads them against the ACs |
| Feature gate | `/ship-feature` | Phase gate on the rebased branch + feature-level verification against the spec |
| CI | On PR | Whatever the repo's CI runs (branch protection makes it required) |

Rules for every gate: a failing gate is fixed, never bypassed. No skipped or
disabled tests, no weakened assertions, no lint suppressions, no edits to CI or
lint config to get green. If a test seems wrong, stop and ask.

---

## 6. Sessions and models

- **One phase per session.** `/clear` after each phase is committed. The
  SessionStart hook prints the `## Now` block of `PROGRESS.md`, so a fresh
  session knows where it is.
- **Plan before editing.** `/tdd` shows a short plan (files, tests, order) and
  waits for "go". For exploratory work, start in plan mode (Shift+Tab).
- **Models.** Sonnet for building (`/tdd`, `/ship-feature`). The spec critic
  runs on Opus in its own context, so the model that wrote the spec isn't
  grading it. The verifier runs in its own context too.
- **Stop rule.** If the same test still fails after three honest fix attempts,
  the agent stops, writes what it learned in the phase file's Notes, and asks.
- **Scope creep goes to `docs/FUTURE.md`**, not into the current phase.

---

## 7. Adding a new feature (quick recipe)

1. Sync (`fork` mode) or `git switch main && git pull` (`own` mode).
2. `/feature-spec "one or two sentences about the feature"` and answer its
   questions. It creates `feature/F0N-slug` from the base branch and commits the spec.
3. `/critique-spec F0N`, fix the spec (or ask Claude to work through the
   revision checklist), repeat until READY. Set `Status: APPROVED`.
4. `/decompose F0N` and skim the phases.
5. `/tdd` → review plan → go → wait for PHASE COMPLETE → `/clear`. Repeat per phase.
6. `/ship-feature F0N` → read the diff and `pr.md` → approve push/PR.

Small fixes (one or two files, obvious ACs) can skip steps 3–4: put two or
three ACs in the spec and run `/tdd` against the spec directly.

---

## 8. Starting from a PRD (greenfield or large initiative)

1. Put the PRD in `docs/PRD.md`.
2. `/critique-spec docs/PRD.md` for a project-level critique (scope, stack, consistency).
3. `/feature-spec docs/PRD.md` turns it into a feature backlog in `PROGRESS.md`
   (F01 is always the foundation: scaffolding, config, an empty test suite that
   passes, CI) and writes the spec for F01 only.
4. Continue the per-feature loop. Spec the next feature only when the current one ships.
