# Domain Docs

How the engineering skills should consume this repo's domain documentation when exploring the codebase.

This docs repo (`<nome do repo>`) is **single-context**. The team's ADRs live at **`adr/`** (repo root), not `docs/adr/`.

## Before exploring, read these

- **`CONTEXT.md`** at the repo root.
- **`adr/`**: platform ADRs that touch the area you're about to work in.

If a file does not exist, **proceed silently**. Don't flag the absence; don't suggest creating it upfront. `/domain-modeling` (via `/grill-with-docs`) creates glossary terms and ADRs lazily when they resolve. New platform ADRs in this repo go in `adr/`.

Do not copy this glossary into an operational repo. System language belongs in that system's `CONTEXT.md` ([`patterns/documentacao.md`](../../patterns/documentacao.md)).

## File structure

```
/
├── AGENTS.md
├── CONTEXT.md
├── LINEAGE.md            ← parent repo, kind, Document language, Never promote
├── install.sh            ← installs bootstrap/<tool>/ into HOME
├── README.md             ← generated index of Documents
├── todo.md               ← generated from todo/
├── systems.md            ← generated from systems/ (the Mapa)
├── adr/
│   ├── README.md
│   └── 0000-modelo.md
├── bootstrap/
│   ├── cursor/, claude-code/, kiro/ (when the repo has it)  ← the AI stack, one folder per tool (config, not documents)
│   └── scripts/          ← indices.py, nao_sobe.py, sem_migracao.py, obrigatorias.py and their tests
├── cases/                ← Casos, cases/AAAA/
├── guias/
├── patterns/
├── runbooks/
├── systems/              ← one file per system, one folder per section
├── todo/                 ← one file per To-do
└── docs/agents/          ← this folder (skill config, not the glossary)
```

## Use the glossary's vocabulary

When your output names a domain concept, use the term as defined in `CONTEXT.md`. Don't drift to synonyms the glossary explicitly avoids.

If the concept you need isn't in the glossary yet, that's a signal: either you're inventing language the project doesn't use (reconsider) or there's a real gap (note it for `/domain-modeling`).

## Flag ADR conflicts

If your output contradicts an existing ADR, surface it explicitly rather than silently overriding.
