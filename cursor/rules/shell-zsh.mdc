---
description: Comando e script do agente funcionam em zsh com Oh My Zsh, o meu shell.
alwaysApply: true
---
# Shell: zsh com Oh My Zsh

Meu shell é zsh com [Oh My Zsh](https://github.com/ohmyzsh/ohmyzsh), e o agente roda comandos nele. Comando que o agente roda, ou que passa para alguém colar, tem de funcionar em zsh.

- Variável sem aspas não vira lista: `for x in $lista` roda uma vez só. Use `${=lista}`, `while read` ou um array.
- Glob sem resultado é erro (`no matches found`): ponha entre aspas URL com `?` e `--query` com `[*]`.
- `read -p` em zsh lê de coprocesso e dá erro (`no coprocess`). Use `read -r "u?Usuário: "` e, para senha, `read -rs "p?Senha: "`.
- `!` entre aspas duplas expande o histórico no terminal interativo: use aspas simples.
- Array começa em 1. `echo` interpreta `\n` e `\t`: prefira `printf`.
- No terminal interativo, aliases do Oh My Zsh mudam o comportamento (`grep` com `--exclude-dir`, `ls`, `l`, `ll` e, se o plugin git estiver ligado, `gco` e `gst`). Em comando para colar, use `command grep` quando o alias atrapalhar.
- Lógica longa (loop com parsing, `$((...))` com texto, `set -- $var`): escreva um script `#!/usr/bin/env bash` e rode com `bash script.sh`.
