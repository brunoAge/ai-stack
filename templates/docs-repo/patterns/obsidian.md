# Grafo no Obsidian (opcional)

Como ver o grafo de Vínculos deste repo no [Obsidian](https://obsidian.md): abra a pasta do clone como vault.

O [grafo do Obsidian](https://obsidian.md/help/plugins/graph) lê Vínculo, não pasta. Etiqueta não vira nó (filtro **Tags** desligado). Não commite `.obsidian/` (está no `.gitignore`).

**Rascunho some do Obsidian:** Settings → Files & links → Excluded files → `_scratch`. Não crie índice nem hook para ligar órfãos: o Mapa já é o índice de sistema.

**Global (saúde):** em **Search files**, `-file:README`. **Attachments** desligado, **Existing files only** ligado, **Orphans** ligado. O Mapa (`systems.md`) fica. Tecnologia: `tag:#<etiqueta>`. **Groups** por `path:runbooks` / `patterns` / `bootstrap` / `adr` / `cases` são cor opcional: não criam aresta.

**Local (navegar):** no Runbook, profundidade 2, Tags desligado.

Verificado em `<AAAA-MM-DD>`.

## O que não é este Padrão

- Etiqueta e Vínculo → [`agentes.md`](agentes.md#etiqueta-e-vínculo).

## To-do

Um arquivo por To-do em `todo/`, com o prefixo `obsidian-`; índice em [`todo.md`](../todo.md).
