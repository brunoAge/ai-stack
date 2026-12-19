# Revisão cega

Como um agente novo revisa um Documento antes do commit. Parte de [`agentes.md`](agentes.md), que diz quando a Sessão chega aqui. O termo está em [`CONTEXT.md`](../CONTEXT.md). Opcional: fora do [Caminho mínimo](../AGENTS.md#caminho-mínimo), vale quando o time a liga.

## Escopo e rodadas

**Escopo**: Documento novo ou com mudança de conteúdo, em qualquer repo (Bootstrap, Padrão, Runbook, Guia, ADR, README operacional, `CONTEXT.md`), antes do commit; Caso, no fechamento (Caso aberto e Passagem, durante a crise, ficam fora: [`incidente.md`](incidente.md)). Mudança de conteúdo é o que muda o que o leitor faz ou entende: parágrafo novo, comando trocado, regra nova. Ficam fora: correção de digitação ou de link, um arquivo de sistema (`systems/`) ou de To-do (`todo/`), Rascunho. Vale para qualquer autor, humano ou agente.

**Cega** quer dizer um agente novo, só de leitura (no [Claude Code](https://code.claude.com/docs/en/sub-agents), um subagente de revisão), não um fork nem a Sessão que escreveu. Ele recebe só o path, quem é o leitor e a checklist; não recebe a conversa nem a conclusão do autor. Aponta cada problema com a linha e a correção, não reescreve o arquivo, e fecha com um veredito: **pronto**, **pronto com ajustes** ou **precisa reestruturar**.

O autor aplica as correções, e o Ensaio é dele também ([`agentes.md`, seção Ensaio](agentes.md#ensaio)). Afirmação técnica que dá para contestar (comportamento do shell, flag, versão) ele testa antes de aceitar ou recusar: o revisor também erra.

Rodadas: uma, sempre. Uma segunda, com outro revisor novo, quando o veredito é "precisa reestruturar" ou quando o autor julga que a correção mudou a estrutura. Para em "pronto", ou em "pronto com ajustes" depois de aplicados. Se a segunda ainda disser "precisa reestruturar", o autor leva os pontos abertos a `<dono do repo>` antes do commit; se o autor é `<dono do repo>`, registra os pontos e segue.

**Registro**: uma linha no corpo do commit, ou na descrição do pull request quando o merge for squash. Exemplos: `Revisão cega: 2 rodadas; Ensaio: dev, blocos 4.3 e 5 pulados (dependem de estado)` e, sem comando, `Revisão cega: 1 rodada; Ensaio: n/a`.

## Rubrica fixa

Antes da checklist, o revisor dá uma nota a cada critério: **ok** ou **falha**, com a linha. Um "falha" já impede o veredito "pronto". Os cinco são fixos porque são os que um revisor sem a conversa consegue julgar sozinho e os que mais custam depois do commit: fato sem fonte vira boato, termo trocado quebra a busca, link quebrado leva a lugar nenhum, texto que depende da conversa não serve a quem chega, e segredo publicado não volta. A nota fixa deixa as rodadas comparáveis.

| Critério | Ok quando |
|---|---|
| Fatos com fonte | Toda afirmação técnica que dá para conferir tem link oficial ou `Verificado em` |
| Termos | Os termos são os de [`CONTEXT.md`](../CONTEXT.md), sem palavra da lista `_Avoid_` |
| Links | Todo link relativo acha o arquivo e a âncora (o `indices.py --check` confere), e todo link externo é do oficial |
| Clareza sem contexto | Quem nunca viu a conversa entende e age só com o arquivo |
| Sem segredo nem dado interno | Nenhum valor de segredo, token, senha, dado pessoal, nem nada que case com o `Never promote` do `LINEAGE.md` |

## Checklist comum

Uma linha por regra; a regra mora no arquivo e na seção citados, quando houver. Item que começa com "Se for" só vale para aquele tipo.

- Clareza: o leitor entende sem a conversa, jargão definido na primeira vez, seções sem contradição entre si, texto escrito para o leitor certo.
- Termos de [`CONTEXT.md`](../CONTEXT.md), nada da lista `_Avoid_`.
- Referências: cada ferramenta ou produto nomeado tem o link oficial; cada afirmação técnica (versão, compatibilidade, limite, prazo) tem fonte com link ou `Verificado em` ([`agentes.md`, seção Links em Documentos vigentes](agentes.md#links-em-documentos-vigentes)).
- Porquê: cada decisão ou convenção diz por que existe, com a fonte quando houver ([`agentes.md`, seção Porquê de cada decisão](agentes.md#porquê-de-cada-decisão)).
- Se estiver neste repo: Etiqueta da lista fechada e Vínculo mínimo do tipo ([`agentes.md`, seção Etiqueta e Vínculo](agentes.md#etiqueta-e-vínculo)).
- Se for Padrão: afirma o Alvo e separa o leftover, tem "O que não é", e os To-dos dele em arquivos de `todo/` com o prefixo do Padrão (molde [`modelo.md`](modelo.md); `Padrão`, `Alvo`, `Leftover` e `To-do` em [`CONTEXT.md`](../CONTEXT.md)).
- Se tiver Snapshot: com data (`Snapshot` em [`CONTEXT.md`](../CONTEXT.md)).
- Se for `CONTEXT.md`: só glossário, sem how-to nem decisão.
- Se for ADR: só se passa nos três testes ([`agentes.md`, seção ADR](agentes.md#adr)).
- Canônico no repo certo: o de sistema fica no sistema ([`documentacao.md`](documentacao.md#alvo)).
- Sem valor de segredo, token ou senha, e sem dado pessoal. Citar o nome do segredo no cofre pode.

## Checklist de Runbook

- O leitor sabe o que fazer, onde (terminal, console, UI; conta, região, ambiente) e em que ordem.
- Comando e edição em bloco de código; mudança de arquivo de config em diff.
- Variável definida no início do bloco que a usa, ou num bloco anterior que o texto nomeia.
- Resultado esperado e Go/No-go (seguir ou parar e voltar) em cada fase.
- O que fazer no "pare": com quem falar e o que não tocar.
- Procedimento separado do histórico (histórico em apêndice ou no Caso).
- Console e CLI com o mesmo efeito, quando o passo é fora do git ([`agentes.md`, seção Runbook](agentes.md#runbook)).

## Prompt do revisor

```text
Revisão cega de <path absoluto>. Leitor: <quem é e o que já sabe>.
Leia só esse arquivo, os moldes que ele cita, <clone do repo de docs>/CONTEXT.md, <clone do repo de docs>/patterns/revisao-cega.md e os arquivos que a checklist linka.
Dê ok ou falha, com a linha, a cada critério da Rubrica fixa de revisao-cega.md; depois use a checklist comum e, se houver, a do tipo (<tipo>).
Para cada problema: linha, o que está errado e a correção. Não reescreva o arquivo.
Termine com o veredito: pronto, pronto com ajustes ou precisa reestruturar.
```

No prompt, o clone do repo de docs é o caminho absoluto do clone deste repo, em qualquer repo que o Documento esteja. Se o subagente de revisão tiver formato próprio (achados por severidade, o que não checou), o prompt complementa; o veredito vem a mais.

## O que não é este Padrão

- Review de pull request: é o fluxo de Git de [`documentacao.md`](documentacao.md#git), depois do commit.
- Ensaio (rodar os comandos): [`agentes.md`](agentes.md#ensaio).

## To-do

Um arquivo por To-do em `todo/`, com o prefixo `revisao-cega-`; índice em [`todo.md`](../todo.md).
