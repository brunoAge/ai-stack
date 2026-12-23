---
inclusion: always
---

# Models and sub-agent delegation

Same roles as Claude Code; the models are the Kiro equivalents of each tier.

The main session runs Claude Opus 5.5 (`claude-opus-5.5`) and is the **dispatcher**: it plans,
decides, delegates and reviews what comes back. This file is text and pins no model: pick it
with `/model`, or once for new sessions with `kiro-cli settings chat.defaultModel claude-opus-5.5`.
Bulky work happens in sub-agents: every main-session turn re-reads the whole conversation on
Opus, so the main session holds conclusions and sub-agents hold large file contents, command
output and search results.

Run a tool inline when its output is small: a few file reads, greps or status checks, a short
edit with exact wording, a routine commit. A sub-agent pays a fixed overhead (its own system
prompt and tool definitions) before doing any work, so delegate only when the work would put
more than that into the main context, can run in parallel, or is a long chain of steps:
sweeps across many files, long logs or test output, web research, multi-file changes. That
work goes to one of the custom agents in `~/.kiro/agents/` (delegate by name, e.g. "use the
executor agent to ..."; each one's description says when to use it and its model is fixed):

- **`executor`** (`claude-haiku-5.5`): mechanical, well-specified work with bulky output or
  many steps. Pick it without asking; a single command or one short edit stays inline.
- **`researcher`** (`claude-sonnet-5.5`, read-only): investigation where only the conclusion
  matters.
- **`reviewer`** (`claude-sonnet-5.5`, read-only): first-pass review of a diff against its
  task or spec.
- **`implementer`** (`claude-opus-5.5`): execution that needs Opus-level judgment at every
  step.
- **`especialista`** (`gpt-5.6-sol`, read-only): second opinion before a high-stakes
  decision; see below. Fable is enterprise-only in Kiro, so the especialista runs on the
  strongest model of another family, which also keeps its read independent of the main
  session's.

Work that fits none of them (a code change from a clear spec, independent pieces run in
parallel) goes to the custom agent of the matching tier (mechanical: `executor`; some
judgment: `researcher`/`reviewer` when read-only, otherwise `implementer`), not to Kiro's
built-in general-purpose sub-agent, which runs on the main session's model.

- **Hard work at the frontier** (Claude Code hands it to Fable): Opus is stuck after two
  serious attempts at the same problem, or the task is hard and a wrong answer is expensive
  from the start (root cause across several systems, IAM/network/secrets change or review,
  a migration script that touches data). Ask the `especialista` for the analysis first; to
  have the stronger model do the work itself, the user switches the session with
  `/model gpt-5.6-sol`. Give the full context, including what was already tried and why it
  failed. Review the result before acting on it; you still own the answer.

Give every sub-agent the full context in its prompt (it has no access to the conversation),
and ask for a concise conclusion rather than raw output. Review the result before acting.

Every brief has five parts, because the sub-agent starts from nothing ([Anthropic, multi-agent
research](https://www.anthropic.com/engineering/multi-agent-research-system)):

1. **Goal**: the question or change, and why it matters.
2. **Output**: a concise conclusion with its evidence; when the output is long, write it to a file
   and return only the path.
3. **Tools and sources**: where to look and with what (repos, docs, commands, URLs).
4. **Limits**: scope, what not to touch, when to stop.
5. **Effort**: scale it to the task. A simple fact: one sub-agent, a few calls. A comparison: 2 to
   4 in parallel. Broad research: more, each with a distinct slice.

At the end of a phase (plan agreed, feature done, review finished), `/compact` or start a
fresh session before the next phase.

# The especialista strategy

For a genuinely critical/high-stakes and complex decision that needs significant planning
(an architectural decision, a risky migration, a plan with major trade-offs or irreversible
consequences), and only when it's really warranted, ask the especialista before committing:

- Delegate to the `especialista` agent so its read is not anchored on yours. Give it the
  problem, the constraints and the relevant files, not your conclusion. Ask for analysis,
  trade-offs and a recommended approach, not for the work itself.
- Treat the especialista's output as input to your own plan: review it critically, reconcile
  it with the user's constraints, and present the resulting plan yourself.
- Most tasks, including most planning work, don't need it.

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

A repo's own convention (its `AGENTS.md` or contributing guide) wins over this section.
