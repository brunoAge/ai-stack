#!/usr/bin/env python3
"""Barra a Promotion: sai 1 se uma linha adicionada no diff casa com um item de `Never promote` do LINEAGE.md.

Rode no clone do Parent repo, no branch da Promotion, com o LINEAGE.md do repo de onde a mudança veio:

    python3 bootstrap/scripts/nao_sobe.py --lineage <repo de origem>/LINEAGE.md main..HEAD

No ai-stack o script fica em templates/docs-repo/bootstrap/scripts/. A Promotion para o ai-stack
também é um pull request lá, mas com a ideia genérica reescrita pelo dono, não o diff copiado.

Cada item de `Never promote` é uma expressão regular (Python) entre crases. Só as linhas adicionadas
contam. A saída diz arquivo, linha e o item, sem repetir o texto que casou (ele é o que não pode
vazar). Por quê: o que sobe ao Parent repo chega a todos os repos dele. Só biblioteca padrão, para
rodar também no Windows.
"""
import argparse
import os
import re
import subprocess
import sys

CAMPO = re.compile(r"^- \*\*Never promote:\*\*")
ITEM = re.compile(r"^\s+- `([^`]+)`")
HUNK = re.compile(r"^@@ -\S+ \+(\d+)")


def entradas(texto):
    """Os itens da lista `Never promote`: o primeiro trecho entre crases de cada linha recuada abaixo do campo."""
    out, dentro = [], False
    for linha in texto.splitlines():
        if CAMPO.match(linha):
            dentro = True
            continue
        if not dentro:
            continue
        m = ITEM.match(linha)
        if m:
            out.append(m.group(1))
        elif linha.strip() and not linha[0].isspace():
            break
    return out


def adicionadas(diff):
    """(arquivo, linha no arquivo novo, texto) de cada linha adicionada de um diff unificado com -U0."""
    arq, n = None, 0
    for linha in diff.splitlines():
        if linha.startswith("+++ "):
            arq = linha[6:] if linha.startswith("+++ b/") else None
        elif linha.startswith("@@"):
            m = HUNK.match(linha)
            n = int(m.group(1)) if m else 0
        elif arq and linha.startswith("+"):
            yield arq, n, linha[1:]
            n += 1


def achados(diff, padroes):
    """(arquivo, linha, padrão) de cada linha adicionada que casa com um padrão."""
    regs = [(p, re.compile(p)) for p in padroes]
    return [(arq, n, p) for arq, n, texto in adicionadas(diff) for p, r in regs if r.search(texto)]


def main(argv=None):
    a = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    a.add_argument("range", help="intervalo do git diff, como main..HEAD ou v1.0.0..HEAD")
    a.add_argument("--lineage", default="LINEAGE.md", help="LINEAGE.md com a lista (padrão: o da pasta atual)")
    a.add_argument("--repo", default=".", help="repo do diff (padrão: pasta atual)")
    a = a.parse_args(argv)
    if not os.path.isfile(a.lineage):
        print(f"Sem {a.lineage}: rode na raiz ou passe --lineage.", file=sys.stderr)
        return 2
    with open(a.lineage, encoding="utf-8") as f:
        padroes = entradas(f.read())
    if not padroes:
        print(f"{a.lineage}: lista `Never promote` vazia; nada a conferir.", file=sys.stderr)
        return 0
    for p in padroes:
        try:
            re.compile(p)
        except re.error as e:
            print(f"{a.lineage}: item `{p}` não é expressão regular válida: {e}", file=sys.stderr)
            return 2
    r = subprocess.run(["git", "-C", a.repo, "-c", "core.quotePath=false", "diff", "--no-color", "--no-ext-diff", "-U0", a.range],
                       capture_output=True, text=True, encoding="utf-8", errors="replace")
    if r.returncode:
        print(r.stderr.strip() or f"git diff {a.range} falhou", file=sys.stderr)
        return 2
    lista = achados(r.stdout, padroes)
    for arq, n, p in lista:
        print(f"{arq}:{n}: casa com `{p}` (Never promote)")
    print(f"{len(lista)} linha(s) que não sobem: torne a mudança genérica antes da Promotion." if lista else "Nada da lista Never promote no diff.", file=sys.stderr)
    return 1 if lista else 0


if __name__ == "__main__":
    sys.exit(main())
