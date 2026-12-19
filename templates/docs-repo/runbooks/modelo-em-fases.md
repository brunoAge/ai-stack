---
tags:
  - <etiqueta>
---

# Modelo de Runbook em fases

<!-- Molde. Copie para runbooks/<atividade>.md, troque o título por "<Atividade> (<escopo>)", troque cada <...> e apague os comentários. Procedimento de uma fase só: use modelo-simples.md. -->

Abra este Runbook para `<o que a atividade faz>` em `<ambientes>`. `<Por que agora: prazo, versão, problema; com o link oficial.>`

Sistemas no ar: [`systems.md`](../systems.md). `<Vínculo para cada Documento que a fronteira nomeia.>`

## Resumo

| Fase | O quê | Onde | Volta atrás? |
|---|---|---|---|
| 0 | Preparar o terminal | terminal | — |
| 1 | `<mudança que volta>` | pull request + deploy | sim (revert do pull request) |
| 2 | Pré-checagem e Snapshot do antes | terminal | — |
| 3 | `<mudança que não volta>` | console ou CLI | **não** |
| 4 | Conferência e Snapshot do depois | terminal | — |

Ordem dos ambientes: **dev → homologação → produção** (os que existirem). Faça as fases 1 a 4 inteiras num ambiente antes de passar ao próximo.

**`<O que não volta>`.** Por isso as fases 1 e 2 existem: tudo o que dá para conferir ou voltar atrás vem antes da Fase 3.

**Regras:**

- Mudança que entra por git vai por pull request. Neste Runbook, o único comando que escreve fora do git é o da Fase 3.
- "Pare" quer dizer: não avance para a próxima fase, salve o que viu e fale com `<quem decide>`. Não toque em `<o que não tocar>`.

Termos usados:

- **`<termo>`**: `<o que quer dizer, numa frase>`.

## Fase 0 — Preparar o terminal

Abra um terminal e rode o bloco abaixo, trocando o ambiente. Repita a linha `export AMBIENTE=` sempre que abrir uma aba nova ou mudar de ambiente.

```zsh
export AMBIENTE=dev                      # depois, o próximo ambiente
export D=~/<atividade>/$AMBIENTE          # pasta da Evidência deste ambiente
mkdir -p $D

<comando que mostra onde você está>       # esperado: <valor esperado>
```

Se o comando mostrar outro valor, pare: você está no lugar errado.

## Fase 1 — `<mudança que volta>`

### 1.1 Pull request

```diff
- <linha antes>
+ <linha depois>
```

### 1.2 Conferir

```zsh
<comando que só lê> > $D/fase1-depois.txt
cat $D/fase1-depois.txt
```

**Go** para a Fase 2 quando tudo isto for verdade:

- [ ] `<resultado esperado 1>`;
- [ ] `<resultado esperado 2>`.

**No-go → rollback:** revert do pull request, num pull request novo, e o mesmo deploy. `<Até quando o revert é seguro.>`

## Fase 2 — Pré-checagem e Snapshot do antes

```zsh
<comando que só lê> > $D/antes.txt
```

**Go** para a Fase 3: `<condição>`. **No-go:** pare; nada mudou ainda.

## Fase 3 — `<mudança que não volta>`

Pelo console:

1. Abra `<tela>` e clique em **`<botão>`**.
2. `<passo>`.

Pela CLI (mesmo efeito):

```zsh
<comando que escreve>
```

Espere `<estado final>`. Leva `<tempo>`.

## Fase 4 — Conferência e Snapshot do depois

```zsh
<comando que só lê> > $D/depois.txt
diff $D/antes.txt $D/depois.txt
```

**Pronto** quando `<condição final>`. Guarde como Evidência no card os arquivos de `$D`.

## Apêndice A — Histórico

`<Execuções anteriores, decisões e problemas conhecidos, com data. O procedimento acima não depende deste apêndice; histórico longo vai ao Caso.>`
