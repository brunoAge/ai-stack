#!/usr/bin/env python3
"""Num Template repo, antes da tag: sai 1 se uma peça `required` do `bootstrap/org-layer.txt` está no `_exclude` do `copier.yml`.

Rode na raiz do Template repo:

    python3 bootstrap/scripts/obrigatorias.py

Por quê: `required` quer dizer que o time não pode deixar a peça de fora, mas uma linha do
`_exclude` (como as do `drop` `personal-rules`, herdadas do ai-stack) a tira do repo filho quando
ele nasce. Quem lista um desses caminhos como `required` faz Override do `copier.yml`, tirando a
escolha do `drop` e a linha do `_exclude`. Sem `org-layer.txt`: nada a conferir.
Só biblioteca padrão, para rodar também no Windows.
"""
import argparse
import os
import re
import sys


def obrigatorias(texto):
    """(caminhos required, erros) do org-layer.txt, com a mesma leitura do install.sh."""
    caminhos, erros = [], []
    for n, linha in enumerate(texto.splitlines(), 1):
        partes = linha.split("#", 1)[0].split()
        if not partes:
            continue
        if len(partes) != 2 or partes[0] not in ("required", "optional"):
            erros.append(f"org-layer.txt:{n}: esperado 'required <caminho>' ou 'optional <caminho>': {linha}")
        elif partes[0] == "required":
            caminhos.append("bootstrap/" + partes[1].rstrip("/"))
    return caminhos, erros


def excluidos(texto):
    """Os caminhos do `_exclude:`, sem as tags Jinja (`{% if ... %}` e `{% endif %}`)."""
    m = re.search(r"^_exclude:.*?(?=^\S|\Z)", texto, re.M | re.S)
    out = []
    for item in re.findall(r"^\s*-\s*(.+?)\s*$", m.group(0) if m else "", re.M):
        caminho = re.sub(r"\{%.*?%\}", "", item.strip("\"'")).strip().rstrip("/")
        if caminho:
            out.append(caminho)
    return out


def colisoes(org, copier):
    """(peça, linha do _exclude) quando a linha tira a peça ou parte dela."""
    caminhos, erros = obrigatorias(org)
    # shortcut: compara caminho e prefixo de pasta, sem expandir glob (`*.py[co]`); expandir se um Template repo usar glob em peça da Org layer.
    out = [(p, e) for p in caminhos for e in excluidos(copier) if p == e or p.startswith(e + "/") or e.startswith(p + "/")]
    return out, erros


def main(argv=None):
    a = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    a.add_argument("--repo", default=".", help="raiz do Template repo (padrão: pasta atual)")
    a = a.parse_args(argv)
    org = os.path.join(a.repo, "bootstrap", "org-layer.txt")
    if not os.path.isfile(org):
        print("Sem bootstrap/org-layer.txt: nada a conferir.", file=sys.stderr)
        return 0
    copier = os.path.join(a.repo, "copier.yml")
    if not os.path.isfile(copier):
        # Um Docs repo herda o org-layer.txt, mas não tem copier.yml: não há _exclude a conferir.
        print("Sem copier.yml: não é Template repo, nada a conferir.", file=sys.stderr)
        return 0
    with open(org, encoding="utf-8") as f:
        texto_org = f.read()
    with open(copier, encoding="utf-8") as f:
        texto_copier = f.read()
    lista, erros = colisoes(texto_org, texto_copier)
    for e in erros:
        print(e)
    for peca, linha in lista:
        print(f"{peca} é required no org-layer.txt, mas o _exclude do copier.yml tira {linha}: tire a escolha do drop e a linha do _exclude")
    ruim = len(lista) + len(erros)
    print(f"{ruim} problema(s) na Org layer." if ruim else "Nenhuma peça required sai pelo _exclude.", file=sys.stderr)
    return 1 if ruim else 0


if __name__ == "__main__":
    sys.exit(main())
