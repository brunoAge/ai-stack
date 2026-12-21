#!/usr/bin/env python3
"""Confere o repo de uma vez: sai 1 se alguma checagem falha, e diz qual e o que rodar.

Rode na raiz (o `.githooks/pre-commit` roda o mesmo a cada commit, com `--hook`):

    python3 bootstrap/scripts/conferir.py

Lê o `Kind` do `LINEAGE.md` e roda o que vale para o repo, na ordem:

- `indices.py --check` (índices em dia e links relativos);
- os testes de `bootstrap/scripts/` e de cada outra pasta de `bootstrap/` com `test_*.py` (as das skills);
- `--selftest` de cada hook em `bootstrap/*/hooks/*.py` que o aceita;
- num Template repo, `sem_migracao.py` e `obrigatorias.py`, quando existem;
- num Template repo, `diretorio.py --check`, quando existe (o diretório de pessoas que um Template repo pode ter);
- cada peça `required` do `bootstrap/org-layer.txt`, quando há um, existe em `bootstrap/`.

Só checagem determinística e sem rede: um teste que dependa da rede ou do relógio barraria o commit de
quem não tem nada com ele (no meio de um incidente, por exemplo). Por isso o `--placeholders` fica de fora:
ele acusa o que falta preencher, não o que quebrou, e o Caminho mínimo do `AGENTS.md` o pede à parte. E,
num Docs repo, o `diretorio.py`: ele lê o clone do Template repo ao lado, e um `git pull` lá (uma pessoa nova)
barraria aqui um commit que não mexeu em nada dele.
Um comando só, em vez de cada hook e cada CI listar as checagens: a lista muda aqui, numa Template update,
e chega igual ao hook e à CI do time. Só biblioteca padrão, para rodar também no Windows.
"""
import argparse
import concurrent.futures
import glob
import os
import re
import subprocess
import sys
import time

S = "bootstrap/scripts"


def kind(raiz):
    """'template', 'docs' ou None (sem LINEAGE.md ou sem o campo), pelo `- **Kind:**` do LINEAGE.md."""
    try:
        with open(os.path.join(raiz, "LINEAGE.md"), encoding="utf-8") as f:
            m = re.search(r"^- \*\*Kind:\*\*\s*(.+?)\s*$", f.read(), re.M)
    except OSError:
        return None
    if not m:
        return None
    return "template" if m.group(1).lower().startswith("template") else "docs"


def obrigatorias_faltando(raiz):
    """Caminhos `required` do bootstrap/org-layer.txt que não existem em bootstrap/."""
    try:
        with open(os.path.join(raiz, "bootstrap", "org-layer.txt"), encoding="utf-8") as f:
            linhas = f.read().splitlines()
    except OSError:
        return []
    out = []
    for linha in linhas:
        partes = linha.split("#", 1)[0].split()
        if len(partes) == 2 and partes[0] == "required" and not os.path.exists(os.path.join(raiz, "bootstrap", partes[1])):
            out.append(partes[1])
    return out


def checagens(raiz, k, arvore=None):
    """(nome, comando) de cada checagem que vale para este repo."""
    py = sys.executable
    ex = lambda rel: os.path.isfile(os.path.join(raiz, rel))
    out = [("indices.py --check", [py, f"{S}/indices.py", "--check"])]
    testes = glob.glob(os.path.join(raiz, "bootstrap", "**", "test_*.py"), recursive=True)
    # Um processo por arquivo de teste de bootstrap/scripts, para correrem juntos (main): o mesmo discover, arquivo a arquivo.
    for t in sorted(os.path.basename(t) for t in testes if os.path.dirname(t) == os.path.join(raiz, S)):
        out.append((f"testes de {S}/{t}", [py, "-m", "unittest", "discover", "-q", "-s", S, "-p", t]))
    for d in sorted({os.path.relpath(os.path.dirname(t), raiz).replace(os.sep, "/") for t in testes} - {S}):
        # -t na própria pasta: a pasta de uma skill não é pacote, e o teste importa o script ao lado dele.
        out.append((f"testes de {d}", [py, "-m", "unittest", "discover", "-q", "-s", d, "-t", d]))
    for h in sorted(glob.glob(os.path.join(raiz, "bootstrap", "*", "hooks", "*.py"))):
        with open(h, encoding="utf-8", errors="replace") as f:
            if '"--selftest"' in f.read():
                rel = os.path.relpath(h, raiz).replace(os.sep, "/")
                out.append((f"{rel} --selftest", [py, rel, "--selftest"]))
    if k == "template":
        if ex(f"{S}/diretorio.py"):
            out.append(("diretorio.py --check", [py, f"{S}/diretorio.py", "--check"]))
        if ex(f"{S}/sem_migracao.py"):
            out.append(("sem_migracao.py", [py, f"{S}/sem_migracao.py"] + (["--ate", arvore] if arvore else [])))
        if ex(f"{S}/obrigatorias.py"):
            out.append(("obrigatorias.py", [py, f"{S}/obrigatorias.py"]))
    return out


def arvore_do_indice(raiz):
    """A árvore do que o commit vai gravar (o índice do git, com o GIT_INDEX_FILE que o git passa ao hook), ou None."""
    r = subprocess.run(["git", "-C", raiz, "write-tree"], capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else None


def main(argv=None):
    a = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    a.add_argument("--raiz", default=".", help="raiz do repo (padrão: pasta atual)")
    a.add_argument("--hook", action="store_true", help="chamado pelo pre-commit: confere a migração contra o índice, não o HEAD")
    a = a.parse_args(argv)
    raiz = os.path.abspath(a.raiz)
    k = kind(raiz)
    arvore = arvore_do_indice(raiz) if a.hook else None
    # O git passa ao hook GIT_INDEX_FILE (e às vezes GIT_DIR); os testes criam repos de teste com git, que
    # herdariam essas variáveis e escreveriam no índice deste commit.
    env = {n: v for n, v in os.environ.items() if not n.startswith("GIT_")}
    falhas, t0 = [], time.monotonic()
    lista = checagens(raiz, k, arvore)
    roda = lambda cmd: subprocess.run(cmd, cwd=raiz, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace")
    # Lado a lado: cada uma é um processo que espera git e disco, e o hook roda a cada commit; a saída sai na ordem da lista.
    with concurrent.futures.ThreadPoolExecutor(max_workers=os.cpu_count() or 4) as ex:
        resultados = list(ex.map(roda, [cmd for _, cmd in lista]))
    for (nome, _), r in zip(lista, resultados):
        # 5 é o unittest sem nenhum teste: um test_*.py de skill feito só de asserts no nível do módulo, que
        # rodaram ao importar e passaram (um assert que falha vira erro de importação, saída 1).
        if r.returncode and not (r.returncode == 5 and nome.startswith("testes de ")):
            falhas.append(nome)
            print(f"--- {nome}: falhou (saída {r.returncode})\n{(r.stdout + r.stderr).strip()}\n", file=sys.stderr)
    faltam = obrigatorias_faltando(raiz)
    if faltam:
        falhas.append("Org layer")
        print("--- Org layer: peça required ausente em bootstrap/: " + ", ".join(faltam)
              + " (volta com a Template update; se foi apagada de propósito, fale com quem cuida do Template repo)\n", file=sys.stderr)
    if falhas:
        print(f"conferir: {len(falhas)} falha(s): {', '.join(falhas)}. Corrija o que a saída acima diz"
              " (índice velho: python3 bootstrap/scripts/indices.py) e rode de novo: python3 bootstrap/scripts/conferir.py", file=sys.stderr)
        return 1
    print(f"conferir: ok ({k or 'sem Kind'}, {time.monotonic() - t0:.1f} s)", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
