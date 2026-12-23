#!/usr/bin/env python3
"""Aviso de início de sessão: main atrás do origin, Parent repo com versão nova, máquina com a stack de um commit velho.

O Claude Code o roda ao abrir ou retomar uma sessão neste repo (hook `SessionStart` do
`.claude/settings.json` da raiz, que vem do modelo); à mão, na raiz:

    python3 bootstrap/scripts/aviso_sessao.py

Por quê: o clone atrasado faz a Sessão gravar sobre um Documento velho, e a Template update só acontece
quando alguém lembra de olhar o Parent repo. E a stack chega ao repo e para ali: rule, skill e hook só valem na
máquina depois de um `install.sh`, e uma correção num hook de segurança ficaria parada sem ninguém ver. Com o
aviso, a sessão vê os três e propõe `git pull`, a skill `update-docs-repo` ou a `update-stack`; quem decide
continua sendo a pessoa. O commit que a máquina tem é a linha `at` do manifesto do `install.sh`; sem ela
(instalação antiga, parcial ou de outro repo), não diz nada.

Rede, só o git, com prazo curto e calado: um `git fetch` do origin e um `git ls-remote --tags` do Parent
repo (o `_src_path` do arquivo de respostas), lado a lado, cada um morto depois de TEMPO segundos, sem
pedir senha (`GIT_TERMINAL_PROMPT=0`, `GCM_INTERACTIVE=never`, `GIT_ASKPASS` vazio, o ssh em `BatchMode`). Sem rede, sem
acesso ou fora de um repo de docs, não diz nada: um aviso quebrado não pode atrapalhar o início da
sessão, por isso o script sempre sai 0. Só biblioteca padrão, para rodar também no Windows.
"""
import json
import os
import re
import signal
import subprocess
import sys
import time

TEMPO = 4  # segundos por chamada de rede; as duas correm juntas


def versao(texto):
    """(X, Y, Z) de `vX.Y.Z` no começo do texto (`v1.3.2-22-gabc` também), ou None."""
    m = re.match(r"v(\d+)\.(\d+)\.(\d+)", texto or "")
    return tuple(int(n) for n in m.groups()) if m else None


def respostas(raiz):
    """(_src_path, _commit) do arquivo de respostas do copier, ou (None, None)."""
    for nome in (".copier-answers.yml", ".copier-answers.org.yml"):
        try:
            with open(os.path.join(raiz, nome), encoding="utf-8") as f:
                t = f.read()
        except OSError:
            continue
        pega = lambda k: (re.search(rf"^{k}:\s*['\"]?([^'\"\n]+?)['\"]?\s*$", t, re.M) or [None, None])[1]
        return pega("_src_path"), pega("_commit")
    return None, None


def git(raiz, *args):
    r = subprocess.run(["git", "-C", raiz, *args], capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else None


def ambiente(raiz):
    """O ambiente de um git de rede que não pede nada a ninguém."""
    # GIT_ASKPASS vazio vence o core.askPass e o SSH_ASKPASS (um askpass gráfico pediria a senha numa janela);
    # SSH_ASKPASS_REQUIRE=never faz o mesmo no ssh (OpenSSH 8.4 ou mais novo).
    env = dict(os.environ, GIT_TERMINAL_PROMPT="0", GCM_INTERACTIVE="never", GIT_ASKPASS="", SSH_ASKPASS_REQUIRE="never")
    # Só quando a pessoa não escolheu o seu ssh (outra chave, outro programa): o dela vale mais.
    if not (env.get("GIT_SSH") or env.get("GIT_SSH_COMMAND") or git(raiz, "config", "core.sshCommand")):
        env["GIT_SSH_COMMAND"] = "ssh -o BatchMode=yes -o ConnectTimeout=3"
    return env


def rede(raiz, *args):
    """Inicia na raiz um comando git de rede que não pede nada a ninguém."""
    return subprocess.Popen(["git", "-C", raiz, *args], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                            text=True, env=ambiente(raiz), start_new_session=True)


def espera(p, ate):
    """A saída do processo, ou None se falhou ou passou do prazo (aí ele e os filhos, como o ssh, morrem)."""
    try:
        out, _ = p.communicate(timeout=max(0.1, ate - time.monotonic()))
        return out if p.returncode == 0 else None
    except subprocess.TimeoutExpired:
        try:
            os.killpg(p.pid, signal.SIGKILL)
        except (AttributeError, OSError):
            p.kill()
        p.communicate()
        return None


def maquina_atras(raiz, padrao):
    """O aviso de que a branch padrão local tem mudança da stack que o último install.sh não levou à máquina, ou None."""
    casa = os.environ.get("AGENTS_HOME") or os.path.join(os.path.expanduser("~"), ".agents")
    try:
        with open(os.path.join(casa, ".ai-stack-manifest"), encoding="utf-8") as f:
            m = re.search(r"^at (.+)\t([0-9a-f]{40,64})$", f.read(), re.M)
    except OSError:
        return None
    if not m or not os.path.isdir(m.group(1)):
        return None
    # Pelo .git comum, não pela pasta: a sessão ou o install.sh pode estar numa worktree do mesmo clone.
    gits = [os.path.join(p, git(p, "rev-parse", "--git-common-dir") or "?") for p in (m.group(1), raiz)]
    if not all(map(os.path.isdir, gits)) or not os.path.samefile(*gits):
        return None
    # Só o que o install.sh instala: um Documento de bootstrap/ que mudou não deixa a máquina atrás.
    n = git(raiz, "rev-list", "--count", f"{m.group(2)}..refs/heads/{padrao}", "--", "install.sh",
            *(f"bootstrap/{p}" for p in ("shared", "cursor", "claude-code", "kiro", "org-layer.txt")))
    if n and n != "0":
        return f"A stack desta máquina está {n} commit(s) atrás da {padrao} deste repo: skill update-stack (ou bash install.sh num terminal)."
    return None


def avisos(raiz, tempo=TEMPO):
    src, commit = respostas(raiz)
    if not git(raiz, "rev-parse", "--git-dir"):
        return []
    ate = time.monotonic() + tempo
    fetch = rede(raiz, "fetch", "--quiet", "origin") if git(raiz, "remote", "get-url", "origin") else None
    # Na raiz, como o copier update: um _src_path relativo (../docs-modelo) vale a partir dela.
    tags = rede(raiz, "ls-remote", "--tags", "--refs", src) if src and versao(commit) else None
    out = []
    if fetch:
        espera(fetch, ate)  # falhou ou passou do prazo: compara com o último fetch, que ainda diz algo
    padrao = (git(raiz, "symbolic-ref", "--quiet", "--short", "refs/remotes/origin/HEAD") or "origin/main").split("/", 1)[-1]
    n = git(raiz, "rev-list", "--count", f"refs/heads/{padrao}..refs/remotes/origin/{padrao}")
    if n and n != "0":
        out.append(f"A {padrao} deste clone está {n} commit(s) atrás do origin: git pull na {padrao} antes de gravar.")
    atras = maquina_atras(raiz, padrao)
    if atras:
        out.append(atras)
    lista = espera(tags, ate) if tags else None
    if lista:
        vs = [(versao(t), t) for t in re.findall(r"refs/tags/(v\d+\.\d+\.\d+)$", lista, re.M)]
        if vs:
            nova = max(vs)
            if nova[0] > versao(commit):
                out.append(f"Parent repo {nova[1]} disponível (este repo está em {commit}): skill update-docs-repo.")
    return out


def main():
    try:
        raiz = os.environ.get("CLAUDE_PROJECT_DIR") or os.getcwd()
        msgs = avisos(raiz)
    except Exception:  # noqa: BLE001 — o aviso nunca derruba o início da sessão
        return 0
    if msgs:
        texto = " ".join(msgs)
        print(json.dumps({"systemMessage": texto, "hookSpecificOutput": {
            "hookEventName": "SessionStart",
            "additionalContext": texto + " Diga isso à pessoa no começo da conversa e proponha o passo; não o rode sem o ok dela."}},
            ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
