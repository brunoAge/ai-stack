# Um arquivo por item e os índices gerados

Como To-do e sistema do Mapa viram um arquivo por item, e como o `indices.py` gera os índices `todo.md`, `systems.md` e a lista de Documentos do README.

## Regra

Lista que várias pessoas editam ao mesmo tempo não mora num arquivo só: cada item é um arquivo, e o índice é gerado. Assim, dois To-dos novos em branches diferentes não conflitam.

| Item | Onde mora | Índice gerado |
|---|---|---|
| To-do | `todo/<prefixo>-<assunto>.md` | [`todo.md`](../todo.md), um grupo por dono |
| Sistema do Mapa | `systems/<NN>-<seção>/<sistema>.md`, com um `_secao.md` por pasta | [`systems.md`](../systems.md), uma tabela por pasta, na ordem do `NN` |

- O To-do nasce depois do dono: o Padrão, Runbook ou Guia que já cobre o sistema ou a área, mesmo que de perto. Nenhum cobre: crie o Padrão se ele já pode nascer ([Padrão](../CONTEXT.md#prateleiras-do-vigente)); se não pode, o trabalho ainda não é To-do (card no tracker, ou Rascunho).
- O prefixo do To-do é o nome do arquivo do Documento dono (Padrão, Runbook ou Guia), sem `.md`: `patterns/agentes.md` → `todo/agentes-<assunto>.md`, `runbooks/x.md` → `todo/x-<assunto>.md`.
- O grupo do `todo.md` tem o caminho do dono no título: `patterns/x.md` e `runbooks/x.md` não se misturam.
- Na seção `legado` do Mapa, o nome é `<área>-<sistema>.md`.

## Campos

O arquivo começa com os campos, um por linha, no formato `- **Nome:** valor`. O índice lê só eles. Embaixo dos campos vai o detalhe: o que falta, o aceite, o histórico curto. Link relativo à pasta do arquivo (`../patterns/agentes.md`).

- Em `todo/`: `To-do` (a linha do índice), `Padrão` e `Card` (a chave do card em `<tracker>`, com link; `—` sem card).
- O primeiro link do campo `Padrão` é o dono e dá o prefixo. Nome sem o prefixo gera um aviso do script, não erro.
- Depois do dono, separados por ` · `, vêm os outros Documentos que o To-do toca, inclusive um Caso.
- O campo `Card` vale para qualquer tracker. O script também aceita `Jira`, o nome antigo, para quem traz To-dos de outro repo.
- Em `systems/`: as colunas que o `_secao.md` da pasta lista, quaisquer que sejam. O índice liga o nome do sistema ao arquivo. O exemplo traz `Dono` (o time ou a pessoa que responde) e `Docs` (o Vínculo do sistema: Runbook, Padrão, README do repo dele).
- Exemplos: `todo/agentes-exemplo-primeiro-todo.md` e `systems/01-exemplo/`, que o modelo traz até o primeiro item real. Depois, qualquer arquivo de `todo/` e `systems/` serve de exemplo.

## Seção do Mapa

Cada pasta de `systems/` tem um `_secao.md`: o título da seção, o campo `Colunas` com os nomes separados por ` | ` e o texto da seção. A linha `<!-- tabela -->` marca onde a tabela entra. Exemplo:

```markdown
# CI

- **Colunas:** Sistema | Status | Dono | Onde | Docs | Uma frase

Alvo: [`patterns/<padrão>.md`](../../patterns/<padrão>.md).

<!-- tabela -->

Verificado em `<AAAA-MM-DD>` (`<o que foi conferido>`).
```

- Seção nova: pasta nova com o próximo `NN` e o seu `_secao.md`. Pasta sem ele faz o script parar com erro.
- Sistema que saiu do ar: status `descontinuado`, ou o arquivo vai para a seção `legado`.
- A seção `legado`, quando o time quiser uma, tem a coluna `Área` antes do sistema, e o status ali é sempre `legado`.

## Regerar

Depois de criar, mudar ou apagar um arquivo, rode na raiz:

```zsh
python3 bootstrap/scripts/indices.py
```

- Ele reescreve só o bloco entre `GERADO_INI` e `GERADO_FIM` de `todo.md`, `systems.md` e `README.md`. O texto fora do bloco é manual.
- No README, a lista vem do título de cada Padrão, Runbook, Guia, Bootstrap, ADR e Caso (`cases/AAAA/<slug>.md` ou `cases/AAAA/<slug>/caso.md`), seguido da primeira frase do primeiro parágrafo de texto depois do título (link vira só o texto). Escreva essa frase dizendo o que o Documento cobre: é por ela que se acha o Documento no índice. Os moldes (nome que começa com `modelo` ou `0000-`) ficam fora. Prateleira sem item sai como `(nenhum item ainda)`.
- Antes de cada commit, e depois de cada pull ou merge: `python3 bootstrap/scripts/indices.py --check`. O que ele confere: [Scripts](../bootstrap/README.md#scripts).
- O [`.gitattributes`](../.gitattributes) junta as linhas dos dois lados no merge de `todo.md`, `systems.md` e `patterns/etiquetas.md` ([`merge=union`](https://git-scm.com/docs/gitattributes#_built_in_merge_drivers)). O merge não para em conflito ali, mas pode deixar linha velha ou fora de ordem: nos índices, o `--check` pega e rodar o script arruma; em `etiquetas.md`, confira a ordem e o slug repetido à mão.
- Num conflito em outro lugar do arquivo, fique com qualquer um dos lados e rode o script de novo.

## Achar

Na raiz:

- O Documento de um produto: `grep -rlx --include='*.md' '  - <etiqueta>' patterns runbooks guias bootstrap adr cases` (a Etiqueta no frontmatter).
- O Documento de um assunto: a frase de cada Documento no índice do [`README.md`](../README.md#índice), ou `grep -rli --include='*.md' '<nome>' patterns runbooks guias bootstrap adr cases systems todo`.
- O To-do de um assunto: `ls todo/ | grep '<assunto>'`, ou o índice.
- Os To-dos de um Padrão: `grep -rl --include='*.md' '^- \*\*Padrão:\*\*.*/<padrão>\.md' todo/`. O prefixo do nome é só o do dono, e um To-do pode citar mais de um Documento.
- O estado, o dono e os Documentos de um sistema: `grep -ril --exclude=_secao.md '<nome>' systems/` (campos `Status`, `Dono` e `Docs`).
- Os To-dos de um sistema: `grep -rli --include='*.md' '<nome>' todo/`. Acha porque a linha To-do cita o sistema pelo nome do Mapa.

## Fechar

O To-do fechado sai do repo (o histórico fica no git); o que importa para a história vai ao Caso.

O Padrão não tem lista de To-do no fim: a seção `## To-do` dele só aponta o prefixo em `todo/` e guarda o aceite que vale para todos (molde [`modelo.md`](modelo.md)).

## O que não é este Padrão

- Etiqueta, Vínculo e Portaria → [`agentes.md`](agentes.md).
- Revisar o Documento antes do commit → [`revisao-cega.md`](revisao-cega.md).

## To-do

Um arquivo por To-do em `todo/`, com o prefixo `indices-`; índice em [`todo.md`](../todo.md).
