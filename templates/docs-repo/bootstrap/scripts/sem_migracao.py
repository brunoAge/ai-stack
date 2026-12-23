#!/usr/bin/env python3
"""Antes da tag de um modelo: sai 1 se um arquivo que o modelo gera sumiu (removido ou renomeado) desde a última tag sem entrada em `_migrations`.

Rode na raiz do Template repo (ou do ai-stack):

    python3 bootstrap/scripts/sem_migracao.py

Compara a última tag `v*` com HEAD. Cada arquivo que sumiu, no caminho em que ele chega ao repo
filho, tem de aparecer no `_migrations` do `copier.yml` da raiz (e, com `_subdirectory`, também
no `copier.yml` da subpasta, que vira o do Template repo). Por quê: o copier só renomeia no filho
com a migração; sem ela, o filho fica com o arquivo velho (e a edição do time nele) ao lado do novo
(achado do protótipo; https://copier.readthedocs.io/en/stable/configuring/#migrations).
Só biblioteca padrão, para rodar também no Windows.
"""
import argparse
import fnmatch
import os
import posixpath
import re
import subprocess
import sys

FORA = {"copier.yml", "CHANGELOG.md", ".copier-answers.yml", ".copier-answers.org.yml"}  # não chegam ao filho


def git(repo, *args):
    r = subprocess.run(["git", "-C", repo, "-c", "core.quotePath=false", *args], capture_output=True, text=True, encoding="utf-8")
    if r.returncode:
        raise SystemExit(r.stderr.strip() or f"git {' '.join(args)} falhou")
    return r.stdout


def chave(texto, nome, padrao):
    m = re.search(rf"^{nome}:\s*[\"']?([^\"'\s#]+)", texto, re.M)
    return m.group(1) if m else padrao


def migracoes(texto):
    """O trecho de `_migrations:` até a próxima chave de primeiro nível."""
    m = re.search(r"^_migrations:.*?(?=^\S|\Z)", texto, re.M | re.S)
    return m.group(0) if m else ""


def excluidos(texto):
    """As entradas literais de `_exclude:` (sem Jinja): o que nunca chega ao filho, em nenhuma resposta."""
    m = re.search(r"^_exclude:.*?(?=^\S|\Z)", texto, re.M | re.S)
    itens = re.findall(r"^\s+-\s+[\"']?([^\"'#\n]+?)[\"']?\s*$", m.group(0), re.M) if m else []
    return [i.strip() for i in itens if "{{" not in i and "{%" not in i]


def excluido(caminho, padroes):
    """Se o `_exclude` cobre o caminho: a própria entrada, uma pasta dela, ou o glob (sem barra, vale para o nome em qualquer nível)."""
    for p in padroes:
        if caminho == p or caminho.startswith(p.rstrip("/") + "/") or fnmatch.fnmatch(caminho, p):
            return True
        if "/" not in p and any(fnmatch.fnmatch(parte, p) for parte in caminho.split("/")):
            return True
    return False


def links(repo, rev, sub):
    """{alvo: link} dos symlinks sob a subpasta naquele commit ou árvore: o que está fora dela e chega ao filho por eles."""
    out = {}
    for linha in git(repo, "ls-tree", "-r", rev, "--", sub).splitlines():
        meta, caminho = linha.split("\t", 1)
        modo, _, blob = meta.split()
        if modo == "120000":
            alvo = git(repo, "cat-file", "blob", blob).strip()
            out[posixpath.normpath(posixpath.join(posixpath.dirname(caminho), alvo))] = caminho
    return out


def destino(caminho, sub, mapa, sufixo):
    """O caminho no repo filho, ou None se o arquivo não chega a ele."""
    if sub:
        for alvo, link in mapa.items():
            if caminho == alvo or caminho.startswith(alvo + "/"):
                caminho = link + caminho[len(alvo):]
                break
        if not caminho.startswith(sub + "/"):
            return None
        caminho = caminho[len(sub) + 1:]
    if caminho in FORA:
        return None
    return caminho[: -len(sufixo)] if sufixo and caminho.endswith(sufixo) else caminho


def sumidos(repo, tag, ate="HEAD"):
    """Caminhos da tag que não existem mais em `ate`: removidos e origem de renomeados."""
    out = []
    for linha in git(repo, "diff", "--name-status", "-M", tag, ate).splitlines():
        partes = linha.split("\t")
        if partes[0][:1] in ("D", "R"):
            out.append(partes[1])
    return out


def faltando(repo, tag, ate="HEAD"):
    """(caminho no filho, caminho no repo, copier.yml) de cada arquivo que sumiu sem migração."""
    raiz = os.path.join(repo, "copier.yml")
    if not os.path.isfile(raiz):
        raise SystemExit(f"Sem copier.yml em {repo}: não é um modelo.")
    with open(raiz, encoding="utf-8") as f:
        texto = f.read()
    sub = chave(texto, "_subdirectory", "").strip("/")
    sufixo = chave(texto, "_templates_suffix", ".jinja")
    confs = ["copier.yml"] + ([f"{sub}/copier.yml"] if sub and os.path.isfile(os.path.join(repo, sub, "copier.yml")) else [])
    blocos, fora = {}, {}
    for c in confs:
        with open(os.path.join(repo, c), encoding="utf-8") as f:
            t = f.read()
        blocos[c], fora[c] = migracoes(t), excluidos(t)
    mapa = links(repo, tag, sub) if sub else {}
    # Um caminho que ainda chega ao filho não sumiu para ele (README.md que virou README.md.jinja).
    # Pelos symlinks de `ate`, não os da tag: um alvo que mudou de pasta com o link chega ao filho no mesmo caminho.
    mapa_ate = links(repo, ate, sub) if sub else {}
    vivos = {destino(c, sub, mapa_ate, sufixo) for c in git(repo, "ls-tree", "-r", "--name-only", ate).splitlines()}
    out = []
    for caminho in sumidos(repo, tag, ate):
        dst = destino(caminho, sub, mapa, sufixo)
        if dst is None or dst in vivos:
            continue
        if "{{" in dst or "{%" in dst:
            print(f"Aviso: {caminho} tem Jinja no nome; confira a migração à mão.", file=sys.stderr)
            continue
        achou = re.compile(r"(?<![\w./-])" + re.escape(dst) + r"(?![\w./-])")
        # Caminho no _exclude daquele copier.yml não chega ao filho por ele: o copier nem o manda nem o apaga, e a migração não teria o que fazer.
        out += [(dst, caminho, c) for c, bloco in blocos.items() if not achou.search(bloco) and not excluido(dst, fora[c])]
    return out


def main(argv=None):
    a = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    a.add_argument("--repo", default=".", help="raiz do modelo (padrão: pasta atual)")
    a.add_argument("--desde", help="tag de comparação (padrão: a última tag v* antes de HEAD)")
    # O pre-commit (conferir.py --hook) passa a árvore do índice: o HEAD ainda é o commit anterior, e o que se renomeia agora só apareceria no commit seguinte.
    a.add_argument("--ate", default="HEAD", help="commit ou árvore a conferir (padrão: HEAD)")
    a = a.parse_args(argv)
    tag = a.desde
    if not tag:
        r = subprocess.run(["git", "-C", a.repo, "describe", "--tags", "--abbrev=0", "--match", "v*", "HEAD"], capture_output=True, text=True)
        if r.returncode:
            print("Sem tag v* anterior: nada a conferir.", file=sys.stderr)
            return 0
        tag = r.stdout.strip()
    lista = faltando(a.repo, tag, a.ate)
    for dst, caminho, conf in lista:
        print(f"{dst} (de {caminho}) sumiu desde {tag} sem entrada em _migrations de {conf}")
    print(f"{len(lista)} arquivo(s) sem migração: acrescente a entrada antes da tag." if lista else f"Nenhum arquivo sumiu sem migração desde {tag}.", file=sys.stderr)
    return 1 if lista else 0


if __name__ == "__main__":
    sys.exit(main())
