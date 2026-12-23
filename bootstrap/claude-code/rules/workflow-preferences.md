---
description: Opus plans, delegates and reviews; declared subagents (executor, researcher, reviewer, implementer, especialista) execute; Fable advises and takes frontier work; suggest a search before creating a new piece; say what, why and when in requests, to-dos and decisions; follow issue-linked git conventions
---

# Models and sub-agent delegation

The main session runs Opus and is the **dispatcher**: it plans, decides, delegates and
reviews what comes back. Bulky work happens in subagents (`Agent` tool, `model` set): every
main-session turn re-reads the whole conversation on Opus (mostly from the prompt cache), so
the main session holds conclusions and subagents hold large file contents, command output and
search results.

Run a tool inline when its output is small: a few file reads, greps or status checks, a short
edit with exact wording, a routine commit. A subagent pays a fixed overhead (its own system
prompt and tool definitions, tens of thousands of tokens) before doing any work, so delegate
only when the work would put more than that into the main context, can run in parallel, or is
a long chain of steps: sweeps across many files, long logs or test output, web research,
multi-file changes. That work goes to a declared subagent (`subagent_type`, defined in
`~/.claude/agents/`; each one's description says when to use it and its model is fixed):

- **`executor`** (Haiku): mechanical, well-specified work with bulky output or many steps.
  Pick it without asking; a single command or one short edit stays inline.
- **`researcher`** (Sonnet, read-only): investigation where only the conclusion matters.
- **`reviewer`** (Sonnet, read-only): first-pass review of a diff against its task or spec.
- **`implementer`** (Opus): execution that needs Opus-level judgment at every step.
- **`especialista`** (Fable, read-only): second opinion before a high-stakes decision; see below.

Work that fits none of them (a code change from a clear spec, independent pieces run in
parallel) goes to `general-purpose` with `model` set by the same tiers: Haiku mechanical,
Sonnet some judgment, Opus judgment at every step.

- **Fable doing the work** (`general-purpose`, `model: "fable"`): hand it the work itself
  when the task is at the frontier of what Opus does well. Two cases:
  - Opus is stuck: two serious attempts at the same problem failed (a fix that didn't hold,
    a root cause that keeps moving, a plan the user rejected twice for the same reason).
  - The task is hard and the cost of a wrong answer is high from the start: a root-cause
    analysis across several systems, a security-sensitive change or review (IAM, network
    exposure, secrets), a non-trivial algorithm or migration script that touches data.
  Give it the full context, including what was already tried and why it failed. Review
  its result before acting on it; you still own the answer.

Give every subagent the full context in its prompt (it has no access to the conversation),
and ask for a concise conclusion rather than raw output. Review the result before acting.

Every brief has five parts, because the subagent starts from nothing ([Anthropic, multi-agent
research](https://www.anthropic.com/engineering/multi-agent-research-system)):

1. **Goal**: the question or change, and why it matters.
2. **Output**: a concise conclusion with its evidence; when the output is long, write it to a file
   and return only the path.
3. **Tools and sources**: where to look and with what (repos, docs, commands, URLs).
4. **Limits**: scope, what not to touch, when to stop.
5. **Effort**: scale it to the task. A simple fact: one subagent, a few calls. A comparison: 2 to
   4 in parallel. Broad research: more, each with a distinct slice.

At the end of a phase (plan agreed, feature done, review finished), `/compact` or start a
fresh session before the next phase.

# The especialista strategy

For a genuinely critical/high-stakes and complex decision that needs significant planning
(an architectural decision, a risky migration, a plan with major trade-offs or irreversible
consequences), and only when it's really warranted, ask the especialista before committing:

- Launch the `especialista` subagent, not a fork, so its read is not anchored on yours. Give it the problem, the constraints and the
  relevant files, not your conclusion. Ask for analysis, trade-offs and a recommended
  approach, not for the work itself.
- Treat the especialista's output as input to your own plan: review it critically, reconcile it
  with the user's constraints, and present the resulting plan yourself (in plan mode, via
  `ExitPlanMode`).
- Most tasks, including most plan-mode work, don't need it.
- Not the Claude Code advisor tool (`/advisor`): that one sees the whole conversation, so its
  read is anchored on yours.

# Before creating something new

Before the first line of a new piece that someone will have to maintain (hook, skill, rule, script
that enters a repo, service, app, dependency), suggest a search, once, and wait for the answer:
"Want me to check first whether this already exists?" A fix, a change to what exists, a document
or a throwaway script goes straight ahead.

After a yes, look in this order, reading the source instead of answering from memory:

1. The tool the piece plugs into: its settings, `--help` and changelog, in the installed version.
2. The user's or team's own repos.
3. Third-party projects with active maintenance.

Bring a short table with links: use as is, extend, or build. Using what exists is the default; to
build, say why each candidate does not serve. The user decides.

Why: from memory, the agent misses a feature released after its training, and each piece created is
one more to maintain.

# Requests, to-dos and decisions

A request, to-do, card, pull request or request for a decision that you write for a person says:

- **What**: the action, starting with a verb.
- **Why**: the reason, and what happens, and to whom, if it is not done.
- **When**: the date, or the event that starts it, and the reason. "No deadline" is an answer only
  when someone decided it.

Add who, where, how and how much only when they help. An answer nobody gave you, a date included,
is written as `to be defined`, in the language of the text, with who can answer it: never make one
up. In a pull request, these three open the body, above what a skill's template adds, and "when"
says what waits for the merge, or that nothing does.

A format the repo already has (its pull request template, its ADRs) wins. An instruction the user
gives you in the chat is not such a request: do it, and ask only what changes the work.

Why: a request with no reason and no date goes to the end of the queue, and its impact shows up
days later.

# Git: branches and commits

Always use [Conventional Commits](https://www.conventionalcommits.org/):
`type(scope): succinct English summary`. Use `feat` / `fix` / `docs` / `test` / `chore` /
`refactor` as appropriate. No period at the end of the summary. Add a body only when it
explains non-obvious "why".

When the work is tied to an issue-tracker ticket (Jira, GitHub, Linear...), also:

- Create a branch named exactly after the issue key (e.g. `PROJ-123`). No `feat/` prefix,
  no description in the branch name.
- Use the issue key as the commit scope (e.g. `feat(PROJ-123): add nginx upstream probe`).

When there is no ticket, pick the scope from the repo's existing `git log` (module, area,
or omit scope if that repo does).

A repo's own convention (its `CLAUDE.md`, `AGENTS.md` or contributing guide) wins over this
section.
