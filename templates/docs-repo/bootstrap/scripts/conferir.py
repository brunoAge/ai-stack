#!/usr/bin/env python3
"""Confere o repo de uma vez: sai 1 se alguma checagem falha, e diz qual e o que rodar.

Rode na raiz (o `.githooks/pre-commit` roda o mesmo a cada commit, com `--hook`, numa cópia do índice: o que vai
no commit, não a pasta de trabalho):

    python3 bootstrap/scripts/conferir.py

Lê o `Kind` do `LINEAGE.md` e roda o que vale para o repo, na ordem:

- `indices.py --check` (índices em dia, links relativos e Anexos no lugar);
- os testes de `bootstrap/scripts/` e de cada outra pasta de `bootstrap/` com `test_*.py` (as das skills);
- `--selftest` de cada hook em `bootstrap/*/hooks/*.py` que o aceita;
- num Template repo, `sem_migracao.py` e `obrigatorias.py`, quando existem;
- num Template repo, `diretorio.py --check`, quando existe (o diretório de pessoas que um Template repo pode ter);
- cada peça `required` do `bootstrap/org-layer.txt`, quando há um, existe em `bootstrap/`;
- num Template repo, cada `X.md` diz o mesmo que o `X.md.tmpl` ao lado: o `.tmpl` é o que chega aos filhos, e sem isto
  a edição de um só passaria (menos o `LINEAGE.md`, que é de cada repo, e o bloco gerado do índice);
- com `--hook`, nenhuma linha que o commit acrescenta é marcador de conflito: começa com `<<<<<<< ` ou
  `>>>>>>> `, ou é só `=======` (o que sobra de uma mescla do copier ou do git resolvida pela metade).
  Só as linhas acrescentadas, para um arquivo antigo que mostre um marcador não barrar todo commit. Não o
  `git diff --cached --check`, que também barra espaço no fim da linha (a quebra de linha do Markdown).
  `=======` sozinho também é sublinhado de título no Markdown (setext); os repos da árvore usam `#` e não
  têm nenhum, e quem usar escreve o título com `#` ou commita com `--no-verify`.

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
import itertools
import os
import re
import subprocess
import sys
import tempfile
import time

S = "bootstrap/scripts"
MARCADOR = re.compile(r"^(?:<<<<<<< |>>>>>>> |=======$)")
# Teto por checagem: a mais lenta leva uns 3 s; um teste preso (rede, entrada) não pode segurar o commit para sempre.
TEMPO = 120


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


SO_TEMPLATE = re.compile(r"\{% if kind is defined and kind == 'template' %\}(.*?)(?:\{% else %\}.*?)?\{% endif %\}", re.S)
TAG = re.compile(r"(\{\{.*?\}\}|\{% if .*?%\}|\{% else %\}|\{% endif %\})")
GERADO = re.compile(r"(<!-- GERADO_INI).*?(<!-- GERADO_FIM)", re.S)


def linha_do_tmpl(linha):
    """A regex do que uma linha do .tmpl pode virar: `{{ x }}` é qualquer texto; um `if` na linha, um dos lados ou nada."""
    troca = lambda p: ".+" if p.startswith("{{") else "(?:(?:" if p.startswith("{% if") else ")|(?:" if "else" in p else "))?"
    return "".join(troca(p) if i % 2 else re.escape(p) for i, p in enumerate(TAG.split(linha)))


def pares_divergentes(raiz):
    """`X.md:linha: texto` da primeira linha de cada X.md que o X.md.tmpl ao lado não gera.

    Sem jinja, que o Python da pipeline pode não ter: lê só o que os .tmpl da árvore usam.
    shortcut: um `if` de várias linhas que não seja o do Template repo sai como divergência; trate-o aqui se um .tmpl precisar.
    """
    out = []
    for tmpl in sorted(glob.glob(os.path.join(raiz, "**", "*.md.tmpl"), recursive=True)):
        md = tmpl[:-len(".tmpl")]
        rel = os.path.relpath(md, raiz).replace(os.sep, "/")
        if rel == "LINEAGE.md" or not os.path.isfile(md):
            continue
        with open(md, encoding="utf-8") as f:
            linhas = GERADO.sub(r"\1\2", f.read()).split("\n")
        with open(tmpl, encoding="utf-8") as f:
            t = re.sub(r"\{#-?.*?(?:-#\}\s*|#\})", "", f.read(), flags=re.S)
        modelo = GERADO.sub(r"\1\2", SO_TEMPLATE.sub(r"\1", t)).split("\n")
        for n, (a, b) in enumerate(itertools.zip_longest(linhas, modelo), 1):
            try:
                igual = a is not None and b is not None and re.fullmatch(linha_do_tmpl(b), a)
            except re.error:
                igual = False
            if not igual:
                out.append(f"{rel}:{n}: {'(o .tmpl tem mais linhas)' if a is None else a[:120]}")
                break
    return out


def checagens(raiz, k, arvore=None, repo=None):
    """(nome, comando) de cada checagem que vale para este repo."""
    py = sys.executable
    ex = lambda rel: os.path.isfile(os.path.join(raiz, rel))
    out = [("indices.py --check", [py, f"{S}/indices.py", "--check"])]
    testes = glob.glob(os.path.join(raiz, "bootstrap", "**", "test_*.py"), recursive=True)
    # Um processo por arquivo de teste de bootstrap/scripts, para correrem juntos (main): o mesmo discover, arquivo a arquivo.
    for t in sorted(os.path.basename(t) for t in testes if os.path.relpath(os.path.dirname(t), raiz).replace(os.sep, "/") == S):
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
            # repo: no hook, a raiz é uma cópia do índice, sem o .git; a migração se confere no repo, contra a árvore do índice.
            out.append(("sem_migracao.py", [py, f"{S}/sem_migracao.py"] + (["--repo", repo] if repo else []) + (["--ate", arvore] if arvore else [])))
        if ex(f"{S}/obrigatorias.py"):
            out.append(("obrigatorias.py", [py, f"{S}/obrigatorias.py"]))
    return out


def marcadores(raiz):
    """As linhas que o commit acrescenta e são marcador de conflito, como `arquivo:linha: texto`."""
    # Prefixos e cores fixos: a config da pessoa (diff.noprefix, color.diff=always) não muda o que se lê.
    r = subprocess.run(["git", "-C", raiz, "-c", "core.quotePath=false", "diff", "--cached", "-U0", "--no-color",
                        "--no-ext-diff", "--no-textconv", "--src-prefix=a/", "--dst-prefix=b/", "--diff-filter=ACMR"],
                       capture_output=True, text=True, encoding="utf-8", errors="replace")
    if r.returncode:
        return [f"(git diff --cached falhou: {r.stderr.strip()})"]
    achados, arq, n = [], None, 0
    for linha in r.stdout.split("\n"):
        if linha.startswith("+++ "):
            arq = linha[6:] if linha.startswith("+++ b/") else None
        elif linha.startswith("@@ "):
            n = int(re.search(r"\+(\d+)", linha).group(1))
        elif linha.startswith("+") and arq:
            if MARCADOR.match(linha[1:]):
                achados.append(f"{arq}:{n}: {linha[1:]}")
            n += 1
    return achados


def arvore_do_indice(raiz):
    """A árvore do que o commit vai gravar (o índice do git, com o GIT_INDEX_FILE que o git passa ao hook), ou None."""
    r = subprocess.run(["git", "-C", raiz, "write-tree"], capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else None


def main(argv=None):
    a = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    a.add_argument("--raiz", default=".", help="raiz do repo (padrão: pasta atual)")
    a.add_argument("--hook", action="store_true", help="chamado pelo pre-commit: confere o que vai no commit (o índice), não a pasta de trabalho")
    a = a.parse_args(argv)
    raiz = os.path.abspath(a.raiz)
    arvore = arvore_do_indice(raiz) if a.hook else None
    # O git passa ao hook GIT_INDEX_FILE (e às vezes GIT_DIR); os testes criam repos de teste com git, que
    # herdariam essas variáveis e escreveriam no índice deste commit.
    env = {n: v for n, v in os.environ.items() if not n.startswith("GIT_")}
    falhas, t0 = [], time.monotonic()
    with tempfile.TemporaryDirectory() as tmp:
        base = raiz
        if a.hook:
            # O que vai no commit é o índice, não a pasta de trabalho: um arquivo mudado e não adicionado (ou um
            # novo, sem git add) mudaria o resultado. Uma cópia do índice, com o GIT_INDEX_FILE que o git passa.
            r = subprocess.run(["git", "-C", raiz, "checkout-index", "-a", f"--prefix={tmp}/"], capture_output=True, text=True)
            if r.returncode:
                print(f"conferir: não consegui copiar o índice ({r.stderr.strip()}); commit barrado", file=sys.stderr)
                return 1
            base = tmp
        if a.hook:
            achados = marcadores(raiz)
            if achados:
                falhas.append("marcador de conflito")
                print("--- marcador de conflito: resolva a mescla nestas linhas, ou escreva o título com #\n"
                      + "\n".join(achados[:20]) + "\n", file=sys.stderr)
        return roda_tudo(base, arvore, raiz if a.hook else None, env, falhas, t0)


def roda(cmd, cwd, env):
    try:
        return subprocess.run(cmd, cwd=cwd, env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=TEMPO)
    except subprocess.TimeoutExpired as e:
        saida = (e.stdout or "") + (e.stderr or "")
        saida = saida.decode("utf-8", "replace") if isinstance(saida, bytes) else saida
        return subprocess.CompletedProcess(cmd, 124, f"passou de {TEMPO} s e foi parada: um teste preso (rede, entrada, laço)?\n{saida}", "")


def roda_tudo(raiz, arvore, repo, env, falhas, t0):
    k = kind(raiz)
    lista = checagens(raiz, k, arvore, repo)
    # Lado a lado: cada uma é um processo que espera git e disco, e o hook roda a cada commit; a saída sai na ordem da lista.
    # Os testes criam commits e tags: sem o ~/.gitconfig da pessoa, porque com commit.gpgsign ou tag.gpgsign eles falham.
    env_teste = {**env, "GIT_CONFIG_GLOBAL": os.devnull}
    with concurrent.futures.ThreadPoolExecutor(max_workers=os.cpu_count() or 4) as ex:
        resultados = list(ex.map(lambda c: roda(c[1], raiz, env_teste if c[0].startswith("testes de ") else env), lista))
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
    pares = pares_divergentes(raiz) if k == "template" else []
    if pares:
        falhas.append("par .md e .md.tmpl")
        print("--- par .md e .md.tmpl: o texto difere a partir destas linhas. O .tmpl é o que chega aos filhos: ponha o mesmo\n"
              "texto nos dois; o que é só deste repo fica, no .tmpl, dentro do if de Template repo\n" + "\n".join(pares) + "\n", file=sys.stderr)
    if falhas:
        print(f"conferir: {len(falhas)} falha(s): {', '.join(falhas)}. Corrija o que a saída acima diz"
              " (índice velho: python3 bootstrap/scripts/indices.py) e rode de novo: python3 bootstrap/scripts/conferir.py", file=sys.stderr)
        return 1
    print(f"conferir: ok ({k or 'sem Kind'}, {time.monotonic() - t0:.1f} s)", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
