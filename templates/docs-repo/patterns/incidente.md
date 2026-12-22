# Incidente (opcional)

Como o time registra um incidente enquanto ele acontece: o Caso aberto, a Passagem e as Pendências. Os termos estão na seção Incidente de [`CONTEXT.md`](../CONTEXT.md); o Caso comum, em [`cases/README.md`](../cases/README.md).

Time que não registra incidente: não o liste nas [Partes opcionais](time.md#partes-opcionais) de `time.md`, e deixe este arquivo e os que o citam como estão. Por quê: apagá-lo e tirar as frases que apontam para cá faria de cada um desses arquivos um Override, que volta como mescla a cada Template update.

## Caso aberto

A Portaria só aceita Caso com o Documento da conclusão já resolvido ([`agentes.md`](agentes.md#portaria)). A exceção é o incidente: o Caso aberto nasce durante a crise, numa pasta `cases/AAAA/<incidente>/` com dois arquivos:

- `caso.md`: a narrativa, no [esqueleto do Caso](../cases/README.md#esqueleto-de-um-caso), que cresce durante o incidente.
- `passagem.md`: o estado do trabalho para a próxima Sessão continuar. Fontes (onde estão os logs, os cards, as conversas), Pendências por prioridade e pessoas (quem faz o quê). Enxuta: o que fechou vai ao `caso.md`; o que se adia para fora do incidente vira To-do em `todo/`.

As Pendências ficam só na Passagem, não no Caso nem em `todo/`. Evidência e dado sensível ficam fora do git, num lugar de acesso restrito; a pasta só tem `.md` e aponta para ele.

No fechamento, a Passagem sai, o Documento da conclusão nasce, e a pasta fica com o Caso. A exigência do Documento da conclusão vale a partir daí.

Esqueleto da Passagem. A Pendência de Primeiro vai em [5W2H](5w2h.md); a de Depois ganha o por quê e o quando já na linha, para a ordem ter motivo:

```markdown
# Passagem: <incidente>

## Fontes
- <onde está cada coisa>

## Pendências
### Primeiro
- **<o quê: a próxima ação>**
  - Por quê: <o que acontece se não for feita>
  - Quando: <a hora ou a data, e o motivo>
  - Quem e onde: <quem faz, em que sistema>
  - Estado: <o que ela espera>
### Depois
- <o quê>: <por quê>; <quando>

## Pessoas
- <quem>: <papel no incidente>
```

## Revisão cega

Caso aberto e Passagem, durante a crise, ficam fora da [Revisão cega](revisao-cega.md#escopo-e-rodadas). O Caso entra nela no fechamento, como qualquer Caso.

## O que não é este Padrão

- O Caso comum, depois da Portaria → [`cases/README.md`](../cases/README.md).
- Trabalho adiado para fora do incidente → To-do ([`indices.md`](indices.md)).

## To-do

Um arquivo por To-do em `todo/`, com o prefixo `incidente-`; índice em [`todo.md`](../todo.md).
