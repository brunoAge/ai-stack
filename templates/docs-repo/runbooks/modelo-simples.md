---
tags:
  - <etiqueta>
---

# Modelo de Runbook simples

<!-- Molde de uma fase. Copie para runbooks/<atividade>.md, troque o título por "<Atividade> (<escopo>)", troque cada <...> e apague os comentários. Várias fases, ou passo que não volta atrás: use modelo-em-fases.md. -->

Abra este Runbook para `<o que a atividade faz>` em `<ambientes>`. `<Por que: prazo, versão, problema; com o link oficial.>`

Sistemas no ar: [`systems.md`](../systems.md). `<Vínculo para cada Documento que a fronteira nomeia.>`

## Antes

- `<acesso, permissão ou ferramenta que precisa>`.
- "Pare" quer dizer: salve o que viu e fale com `<quem decide>`.

```zsh
<comando que mostra onde você está>       # esperado: <valor esperado>
```

Se o comando mostrar outro valor, pare: você está no lugar errado.

## Passos

Mudança que entra por git vai por pull request: aqui fica o pull request, não o comando. Passo fora do git:

1. Pelo console: abra `<tela>` e clique em **`<botão>`**.
2. Ou pela CLI (mesmo efeito):

   ```zsh
   <comando que escreve>
   ```

## Conferir

```zsh
<comando que só lê>
```

**Pronto** quando `<condição final>`.

## Voltar atrás

`<Como desfazer: o revert do pull request ou o comando que volta. Se não volta, use modelo-em-fases.md.>`

## Histórico

`<Uma linha por execução: data, ambiente, resultado, card. Histórico longo vai ao Caso.>`
