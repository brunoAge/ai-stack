---
description: Comando que precisa de root roda com pkexec, depois de pedir na conversa e explicar por quê.
alwaysApply: true
---
# Sudo: pkexec, com pedido antes

O agente não tem terminal para o `sudo` pedir a senha (`sudo: a terminal is required to read the password`). O mesmo vale para comando que a pessoa roda de dentro da sessão do agente (como o `!` do Claude Code). Quando um comando precisa de root no Linux:

1. Peça na conversa antes de abrir a janela de senha: mostre o comando exato que vai rodar e explique por que ele precisa de root (o que muda no sistema). Espere o ok.
2. Com o ok, rode `pkexec <comando>`. O [pkexec](https://polkit.pages.freedesktop.org/polkit/pkexec.1.html) abre a janela de senha do sistema na tela da pessoa, e a senha não passa pelo agente.
3. Se a janela for cancelada ou o `pkexec` falhar (sai com 126 ou 127), não repita: diga o que aconteceu e pergunte.
4. Não peça a senha no chat, não use `sudo -S` nem `SUDO_ASKPASS` com senha em arquivo.

- O `pkexec` limpa o ambiente e não passa pelo shell: use caminho absoluto, e para pipe ou redirecionamento use `pkexec sh -c '...'` ou `pkexec tee`. O comando que você mostra no pedido é esse.
- Sem sessão gráfica ou sem polkit (SSH, WSL) não há janela: peça para a pessoa rodar o comando no terminal dela.
