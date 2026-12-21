#!/usr/bin/env python3
"""Antes da Template update: confere que a tag nova está na main do Parent repo e imprime o commit dela.

Rode com um clone do Parent repo (a skill `update-docs-repo`, passo 3):

    python3 bootstrap/scripts/tag_na_main.py --clone <clone do Parent repo> --src <_src_path> <tag nova>

Sai 0 e imprime o sha do commit da tag só se: o `git fetch --force --tags` do clone deu certo; a tag
no clone aponta para o mesmo commit que a tag no `<_src_path>` (o `ls-remote` de agora); e esse commit
é ancestral do `origin/main` do clone (do branch padrão do origin, quando não é `main`). O copier roda
depois por esse sha (`copier update --vcs-ref <sha>`), e não pelo nome: assim, uma tag movida entre a
conferência e o copier não muda o que roda. O copier grava no `_commit` o nome da tag do commit (o
`git describe`), então a próxima atualização parte dela como sempre.

Por quê: o host do git em geral deixa quem tem escrita criar ou mover tag, e o `--trust` roda o código
do commit da tag nesta máquina. Uma tag fora da main protegida é um commit que não passou por revisão.
Por que o `--force` e o `ls-remote`: sem eles, uma tag movida no remoto faz o `fetch --tags` recusar
("would clobber existing tag") e a conferência olha a tag velha do clone. Clone raso: o script o
completa (`fetch --unshallow`) antes, porque a ancestralidade não se vê além do corte.
Só biblioteca padrão, para rodar também no Windows.
"""
import argparse
import subprocess
import sys


def git(clone, *args):
    r = subprocess.run(["git", "-C", clone, *args], capture_output=True, text=True)
    return r.returncode, r.stdout.strip(), r.stderr.strip()


def remoto(src, tag):
    """O commit da tag no Parent repo agora (a linha `^{}` da tag anotada, ou a da tag leve), ou None."""
    r = subprocess.run(["git", "ls-remote", src, f"refs/tags/{tag}", f"refs/tags/{tag}^{{}}"], capture_output=True, text=True)
    if r.returncode:
        return None
    linhas = dict(reversed(l.split("\t")) for l in r.stdout.splitlines() if "\t" in l)
    return linhas.get(f"refs/tags/{tag}^{{}}") or linhas.get(f"refs/tags/{tag}")


def confere(clone, src, tag):
    """(sha, None) quando a tag passa, ou (None, motivo)."""
    if git(clone, "rev-parse", "--is-shallow-repository")[1] == "true":
        rc, _, err = git(clone, "fetch", "--quiet", "--unshallow", "origin")
        if rc:
            return None, f"o clone é raso e o fetch --unshallow falhou: {err}"
    rc, _, err = git(clone, "fetch", "--quiet", "--force", "--tags", "origin")
    if rc:
        return None, f"git fetch --force --tags falhou: {err}"
    rc, local, _ = git(clone, "rev-parse", "--verify", "--quiet", f"refs/tags/{tag}^{{commit}}")
    if rc:
        return None, f"a tag {tag} não existe no clone"
    agora = remoto(src, tag)
    if agora != local:
        return None, f"a tag {tag} aponta para {agora or 'nada'} no Parent repo e para {local} no clone: alguém a moveu; confira com o dono"
    padrao = git(clone, "symbolic-ref", "--quiet", "--short", "refs/remotes/origin/HEAD")[1] or "origin/main"
    if git(clone, "merge-base", "--is-ancestor", local, padrao)[0]:
        return None, f"o commit da tag {tag} ({local}) não está em {padrao}: a tag aponta para fora da main protegida"
    return local, None


def main(argv=None):
    a = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    a.add_argument("--clone", required=True, help="clone do Parent repo, com o remote origin")
    a.add_argument("--src", required=True, help="o _src_path do arquivo de respostas")
    a.add_argument("tag")
    a = a.parse_args(argv)
    sha, motivo = confere(a.clone, a.src, a.tag)
    if motivo:
        print(f"Pare: {motivo}.", file=sys.stderr)
        return 1
    print(sha)
    return 0


if __name__ == "__main__":
    sys.exit(main())
