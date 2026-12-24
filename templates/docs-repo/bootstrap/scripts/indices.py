#!/usr/bin/env python3
"""Gera os índices todo.md e systems.md (de todo/ e systems/) e a lista de Documentos do README.md.

Uso (na raiz do repo): python3 bootstrap/scripts/indices.py [--check | --placeholders]
O que cada opção confere e quando sai 1: bootstrap/README.md, seção Scripts. Regras dos índices: patterns/indices.md.
Teste (na raiz): python3 -m unittest discover -s bootstrap/scripts
"""
import argparse, os, posixpath, re, sys
from urllib.parse import unquote

GERADO_INI = "<!-- GERADO_INI: não edite à mão; rode python3 bootstrap/scripts/indices.py -->"
GERADO_FIM = "<!-- GERADO_FIM -->"
CAMPO = re.compile(r"^- \*\*([^*]+):\*\* ?(.*)$")
LINK = re.compile(r'(\]\()([^)\s]+)((?:\s+"[^"]*")?\))')  # aceita o título: [x](a.md "t")
VAZIO = "(nenhum item ainda)"


def campos(texto):
    """Campos `- **Nome:** valor` do topo do arquivo, na ordem; para na primeira linha que não é campo."""
    out = {}
    for linha in texto.splitlines():
        m = CAMPO.match(linha)
        if m:
            out[m.group(1).strip()] = m.group(2).strip()
        elif out or linha.strip():
            if not out and linha.startswith("#"):
                continue  # título antes dos campos
            break
    return out


def rebase(texto, de, para):
    """Reescreve links relativos de um arquivo na pasta `de` para valerem na pasta `para` (relativas à raiz)."""
    def troca(m):
        url = m.group(2)
        if re.match(r"^[a-z][a-z0-9+.-]*:", url) or url.startswith(("#", "/")):
            return m.group(0)
        caminho, _, ancora = url.partition("#")
        alvo = posixpath.normpath(posixpath.join(de, caminho))
        novo = posixpath.relpath(alvo, para or ".")
        if caminho.endswith("/") and not novo.endswith("/"):
            novo += "/"
        return m.group(1) + novo + ("#" + ancora if ancora else "") + m.group(3)
    return LINK.sub(troca, texto)


def celula(valor):
    return re.sub(r"(?<!\\)\|", r"\\|", valor)


def pasta_de(raiz, nome):
    pasta = os.path.join(raiz, nome)
    if not os.path.isdir(pasta):
        raise SystemExit(f"{nome}/: a pasta não existe; crie-a com um .gitkeep (rode o script na raiz do repo)")
    return pasta


def ler(caminho):
    with open(caminho, encoding="utf-8") as f:
        return f.read()


def indice_todo(raiz):
    pasta = pasta_de(raiz, "todo")
    linhas = ["| To-do | Padrão | Card |", "|---|---|---|"]
    itens = []
    for nome in sorted(os.listdir(pasta)):
        if not nome.endswith(".md") or nome.startswith(("_", "README")):
            continue
        c = campos(ler(os.path.join(pasta, nome)))
        if "To-do" not in c:
            raise SystemExit(f"todo/{nome}: falta o campo - **To-do:**")
        itens.append((nome, c))
    grupos = {}
    for nome, c in itens:
        padrao = rebase(c.get("Padrão", "—"), "todo", "")
        m = LINK.search(padrao)
        dono = m.group(2).split("#")[0] if m else ""
        prefixo = posixpath.splitext(posixpath.basename(dono))[0] + "-"
        if dono and not nome.startswith(prefixo):
            print(f"Aviso: todo/{nome} não começa com o prefixo do dono ({prefixo}, de {dono}).", file=sys.stderr)
        grupos.setdefault(dono, []).append((nome, c, padrao))
    blocos = []
    for dono in sorted(grupos, key=lambda d: (d == "", d)):
        titulo = f"[`{dono}`]({dono})" if dono else "Sem Padrão"
        tabela = list(linhas)
        for nome, c, padrao in grupos[dono]:
            todo = rebase(c["To-do"], "todo", "")
            card = c.get("Card", c.get("Jira", "—"))  # Jira: nome antigo do campo, ainda aceito
            tabela.append(f"| {celula(todo)} [→](todo/{nome}) | {celula(padrao)} | {celula(card)} |")
        blocos.append(f"## {titulo}\n\n" + "\n".join(tabela))
    return "\n\n".join(blocos) or VAZIO


def titulo_de(caminho):
    for linha in ler(caminho).splitlines():
        if linha.startswith("# "):
            return linha[2:].strip()
    return posixpath.basename(caminho)


COMENTARIO = re.compile(r"<!--.*?-->", re.S)
LINK_TEXTO = re.compile(r"!?\[([^\]]*)\]\([^)]*\)")


def frase_de(texto):
    """Primeira frase do primeiro parágrafo de prosa depois do título, com link trocado pelo texto dele; "" se não houver."""
    para, ultimo, titulo = [], 0, False
    for n, linha in fora_de_cerca(COMENTARIO.sub(lambda m: "\n" * m.group(0).count("\n"), texto).splitlines()):
        if not titulo:
            titulo = linha.startswith("# ")
            continue
        if para and (n != ultimo + 1 or not linha.strip()):
            break  # fim do parágrafo: linha vazia ou bloco de código no meio
        if para or (linha.strip() and not re.match(r"\s*([#|><]|[*+-]\s|\d+\.\s|[-*_]{3,}\s*$)", linha)):
            para.append(linha.strip())
            ultimo = n
    corrido = " ".join(LINK_TEXTO.sub(r"\1", " ".join(para)).split())
    m = re.match(r"(.+?[.!?])(?=\s|$)", corrido)
    return m.group(1) if m else corrido


PRATELEIRAS = (("Padrão", "patterns"), ("Runbook", "runbooks"), ("Guia", "guias"), ("Bootstrap", "bootstrap"), ("ADR", "adr"))
MOLDE = ("modelo", "0000-")  # moldes ficam fora do índice do README


def casos(raiz):
    """Casos: cases/<AAAA>/<slug>.md e cases/<AAAA>/<slug>/caso.md, relativos à raiz."""
    out = []
    dir_c = os.path.join(raiz, "cases")
    if not os.path.isdir(dir_c):
        return out
    for ano in sorted(os.listdir(dir_c)):
        dir_a = os.path.join(dir_c, ano)
        if not os.path.isdir(dir_a):
            continue
        for nome in sorted(os.listdir(dir_a)):
            if nome.endswith(".md") and nome != "README.md":
                out.append(f"cases/{ano}/{nome}")
            elif os.path.isfile(os.path.join(dir_a, nome, "caso.md")):
                out.append(f"cases/{ano}/{nome}/caso.md")
    return out


def documentos(raiz):
    """(prateleira, [caminho relativo à raiz]) de cada prateleira, mais os Casos; sem README nem moldes."""
    grupos = []
    for nome, pasta in PRATELEIRAS:
        dir_p = os.path.join(raiz, pasta)
        arqs = sorted(f for f in os.listdir(dir_p) if f.endswith(".md") and f != "README.md" and not f.startswith(MOLDE)) if os.path.isdir(dir_p) else []
        grupos.append((nome, [f"{pasta}/{f}" for f in arqs]))
    grupos.append(("Caso", casos(raiz)))
    return grupos


def indice_readme(raiz):
    """Uma lista por prateleira, mais os Casos: título (o primeiro `# ` do arquivo), link e a primeira frase. Prateleira vazia sai com o cabeçalho e VAZIO."""
    blocos = []
    for nome, rels in documentos(raiz):
        itens = []
        for r in rels:
            texto = ler(os.path.join(raiz, r))
            frase = frase_de(texto)
            itens.append(f"- [{titulo_de(os.path.join(raiz, r))}]({r})" + (f" — {frase}" if frase else ""))
        blocos.append(f"### {nome}\n\n" + ("\n".join(itens) or VAZIO))
    return "\n\n".join(blocos)


ARQ_ETIQUETAS = "patterns/etiquetas.md"
LISTA_ETIQUETAS = "## Lista"
SLUG = re.compile(r"^- `?([a-z0-9][a-z0-9.-]*)`?(?=[\s:]|$)")


def etiquetas_registradas(raiz):
    """Slugs da lista LISTA_ETIQUETAS de ARQ_ETIQUETAS, fora de bloco de código; None se a lista não existe."""
    caminho = os.path.join(raiz, *ARQ_ETIQUETAS.split("/"))
    if not os.path.isfile(caminho):
        return None
    out, dentro, achou = set(), False, False
    for _, linha in fora_de_cerca(ler(caminho).splitlines()):
        if linha.startswith("#"):
            if dentro:
                break
            dentro = achou = linha.strip() == LISTA_ETIQUETAS
            continue
        m = SLUG.match(linha)
        if dentro and m:
            out.add(m.group(1))
    return out if achou else None


def etiquetas_de(texto):
    """Etiquetas do campo `tags:` do frontmatter YAML, em lista (`  - x`) ou em colchetes (`[x, y]`)."""
    linhas = texto.splitlines()
    if not linhas or linhas[0].strip() != "---":
        return []
    out, em_tags = [], False
    for linha in linhas[1:]:
        if linha.strip() == "---":
            break
        m = re.match(r"^tags:\s*(.*)$", linha)
        if m:
            valor = m.group(1).strip()
            em_tags = not valor
            out += [x.strip().strip("'\"") for x in valor.strip("[]").split(",") if x.strip()]
            continue
        m = re.match(r"^\s+-\s+(.+)$", linha)
        if em_tags and m:
            out.append(m.group(1).strip().strip("'\""))
        elif linha.strip():
            em_tags = False
    return out


def avisa_etiquetas(raiz):
    """Aviso no stderr para cada Etiqueta de Documento que não está na lista registrada; lista vazia avisa todas."""
    lista = etiquetas_registradas(raiz)
    if lista is None:
        return
    for _, rels in documentos(raiz):
        for r in rels:
            for t in etiquetas_de(ler(os.path.join(raiz, r))):
                if t not in lista:
                    print(f"Aviso: {r}: Etiqueta {t} fora da lista de {ARQ_ETIQUETAS}.", file=sys.stderr)


def indice_systems(raiz):
    pasta = pasta_de(raiz, "systems")
    blocos = []
    for sec in sorted(os.listdir(pasta)):
        dir_sec = os.path.join(pasta, sec)
        if not os.path.isdir(dir_sec):
            continue
        rel = posixpath.join("systems", sec)
        if not os.path.isfile(os.path.join(dir_sec, "_secao.md")):
            raise SystemExit(f"{rel}/: falta o _secao.md (título, - **Colunas:** e o texto da seção)")
        meta = ler(os.path.join(dir_sec, "_secao.md"))
        c = campos(meta)
        if "Colunas" not in c:
            raise SystemExit(f"{rel}/_secao.md: falta o campo - **Colunas:**")
        titulo = meta.splitlines()[0].lstrip("# ").strip()
        colunas = [x.strip() for x in c["Colunas"].split("|")]
        corpo = meta.split("\n\n", 1)[1] if "\n\n" in meta else ""
        corpo = "\n".join(l for l in corpo.splitlines() if not CAMPO.match(l)).strip("\n")
        tabela = ["| " + " | ".join(colunas) + " |", "|" + "---|" * len(colunas)]
        for nome in sorted(os.listdir(dir_sec)):
            if not nome.endswith(".md") or nome.startswith("_"):
                continue
            item = campos(ler(os.path.join(dir_sec, nome)))
            falta = [k for k in colunas if k not in item]
            if falta:
                raise SystemExit(f"{rel}/{nome}: faltam os campos {falta}")
            cel = [celula(rebase(item[k], rel, "")) for k in colunas]
            k = colunas.index("Sistema") if "Sistema" in colunas else 0
            cel[k] = f"[{cel[k]}]({rel}/{nome})" if "](" not in cel[k] else f"{cel[k]} [→]({rel}/{nome})"
            tabela.append("| " + " | ".join(cel) + " |")
        texto = rebase(corpo, rel, "").replace("<!-- tabela -->", "\n".join(tabela))
        if "<!-- tabela -->" not in corpo:
            texto = "\n".join(tabela) + ("\n\n" + texto if texto else "")
        blocos.append(f"## {titulo}\n\n{texto.strip()}")
    return "\n\n".join(blocos) or VAZIO


CERCA = re.compile(r"^\s*(`{3,}|~{3,})")


def cercas(linhas):
    """(número, linha, dentro) de cada linha que não é a própria cerca; dentro diz se ela está num bloco de código cercado (``` ou ~~~)."""
    cerca = ""
    for n, linha in enumerate(linhas, 1):
        m = CERCA.match(linha)
        if cerca:
            if m and m.group(1)[0] == cerca[0] and len(m.group(1)) >= len(cerca) and not linha.strip().strip(cerca[0]):
                cerca = ""
                continue
            yield n, linha, True
            continue
        if m:
            cerca = m.group(1)
            continue
        yield n, linha, False


def fora_de_cerca(linhas):
    """(número, linha) de cada linha fora de bloco de código cercado; as linhas da cerca também ficam fora."""
    return ((n, linha) for n, linha, dentro in cercas(linhas) if not dentro)


SOLTO = re.compile(r"<([^<>`]+)>")
TAG_HTML = re.compile(r"^/?[a-z][a-z0-9-]*(\s[^>]*=[^>]*)?/?$")
# No bloco de código, placeholder é `<` + letra, com espaço no meio e sem espaço antes do `>`; fica de fora o shell (`<<EOF`, `<arq`, `sort <a >b`) e o genérico (`Map<K, V>`).
NO_BLOCO = re.compile(r"(?<![\w<])<([^\W\d_](?=[^<>]*\s)[^<>]*[^\s<>])>")
PASTAS_DOC = tuple(p for _, p in PRATELEIRAS) + ("cases",)
# Regras do modelo: nelas, `<...>` em bloco de código é notação (exemplo de Ponteiro, prompt do revisor), não placeholder.
NOTACAO = {f"patterns/{n}.md" for n in ("agentes", "documentacao", "etiquetas", "incidente", "indices", "obsidian", "ponteiro", "revisao-cega", "skills-matt")}
# Título dos moldes; só a prateleira depois de "Modelo de", para não pegar título real como "Modelo de dados".
TITULO_MOLDE = re.compile(r"^# Modelo de (Padrão|Runbook|Guia|Bootstrap|ADR|Caso)\b")


def solto(x):
    return not TAG_HTML.match(x) and "://" not in x and "@" not in x


# A stack de IA de cada ferramenta (install.sh a instala no HOME): config herdada, não Documento.
STACK = {"bootstrap/shared", "bootstrap/cursor", "bootstrap/claude-code", "bootstrap/kiro"}


def arquivos_md(raiz):
    """(caminho relativo à raiz com /, caminho real) de cada .md, fora de pasta oculta, de _scratch e da STACK."""
    for pasta, dirs, arqs in os.walk(raiz):
        base = posixpath.relpath(pasta.replace(os.sep, "/"), raiz.replace(os.sep, "/"))
        dirs[:] = sorted(d for d in dirs if not d.startswith((".", "_scratch")) and posixpath.normpath(f"{base}/{d}") not in STACK)
        for nome in sorted(arqs):
            if nome.endswith(".md"):
                caminho = os.path.join(pasta, nome)
                yield posixpath.relpath(caminho.replace(os.sep, "/"), raiz.replace(os.sep, "/")), caminho


TITULO = re.compile(r"^#{1,6}\s+(.*?)[\s#]*$")


def ancoras(texto):
    """Âncoras dos títulos, como o GitHub gera: minúsculas, sem pontuação, espaço vira hífen; título repetido ganha -1, -2."""
    out, vistos = set(), {}
    for _, linha in fora_de_cerca(texto.splitlines()):
        m = TITULO.match(linha)
        if m:
            s = re.sub(r"[^\w\- ]", "", LINK_TEXTO.sub(r"\1", m.group(1)).lower()).replace(" ", "-")
            n = vistos[s] = vistos.get(s, -1) + 1
            out.add(f"{s}-{n}" if n else s)
    return out


def links_quebrados(raiz):
    """(arquivo, linha, link) de cada link relativo cujo arquivo ou #âncora não existe; fora ficam bloco e trecho de código, comentário HTML, URL com esquema e notação com `<` (`<dono>.md`)."""
    out = []
    for rel, caminho in arquivos_md(raiz):
        texto = COMENTARIO.sub(lambda m: "\n" * m.group(0).count("\n"), ler(caminho))
        for n, linha in fora_de_cerca(texto.splitlines()):
            for m in LINK.finditer(re.sub(r"`[^`]*`", "", linha)):
                url = unquote(m.group(2))
                if re.match(r"^[a-z][a-z0-9+.-]*:", url) or url.startswith("/") or "<" in url:
                    continue
                arq, _, ancora = url.partition("#")
                alvo = posixpath.normpath(posixpath.join(posixpath.dirname(rel), arq)) if arq else rel
                real = os.path.join(raiz, *alvo.split("/"))
                if not os.path.exists(real) or (ancora and alvo.endswith(".md") and ancora.lower() not in ancoras(ler(real))):
                    out.append((rel, n, m.group(2)))
    return out


# Sem bootstrap/: lá, script e configuração são o próprio conteúdo. Regra: patterns/agentes.md, Anexos.
COM_ANEXOS = ("patterns", "runbooks", "guias", "adr")


def anexos_fora(raiz):
    """(caminho, o que fazer) de cada arquivo que não é .md fora de <prateleira>/anexos/<documento>/, e de cada pasta de anexos/ sem o <documento>.md."""
    out = []
    for prat in COM_ANEXOS:
        orfas = set()
        for pasta, dirs, arqs in os.walk(os.path.join(raiz, prat)):
            dirs[:] = sorted(d for d in dirs if not d.startswith("."))
            partes = os.path.relpath(pasta, os.path.join(raiz, prat)).split(os.sep)
            if partes[0] == "anexos" and len(partes) > 1:
                if arqs and partes[1] not in orfas and not os.path.isfile(os.path.join(raiz, prat, partes[1] + ".md")):
                    orfas.add(partes[1])
                    out.append((f"{prat}/anexos/{partes[1]}/", f"não existe {prat}/{partes[1]}.md; a pasta tem o nome do Documento que a usa"))
                continue
            for nome in sorted(arqs):
                if not nome.endswith((".md", ".md.tmpl")) and not nome.startswith("."):
                    rel = "/".join([prat] + [x for x in partes if x != "."] + [nome])
                    out.append((rel, f"mova com git mv para {prat}/anexos/<documento>/"))
    return out


def placeholders(raiz):
    """(arquivo, linha, placeholder) de cada `<...>` fora de bloco de código, de comentário HTML, de moldes e do trecho entre as linhas `<!-- MODELO_INI` e `<!-- MODELO_FIM`.
    Conta o placeholder sozinho entre crases e o solto no texto; caminho com placeholder no meio (`todo/<dono>-x.md`) é notação e não conta.
    No frontmatter YAML do início, conta todo `<...>` (ali não há tag HTML).
    No Documento de prateleira ou Caso (fora README e NOTACAO), conta também, dentro do bloco de código, o que casa com NO_BLOCO.
    No Documento de prateleira ou Caso (fora README), conta o primeiro título que casa com TITULO_MOLDE e a linha que começa com `<!-- Molde`: molde copiado sem trocar."""
    out = []
    for rel, caminho in arquivos_md(raiz):
        nome = posixpath.basename(rel)
        if nome.startswith(MOLDE):
            continue
        if rel.startswith("systems/") and nome == "_secao.md" and titulo_de(caminho) == "Exemplo" and \
                {f for f in os.listdir(os.path.dirname(caminho)) if f.endswith(".md")} - {"_secao.md", "exemplo-sistema.md"}:
            out.append((rel, 1, "# Exemplo"))  # seção do exemplo com sistema real: troque o título
        comentario, modelo, frontmatter, h1 = False, False, False, False
        prateleira = rel.split("/")[0] in PASTAS_DOC and nome != "README.md"
        no_bloco = prateleira and rel not in NOTACAO
        for n, linha, dentro in cercas(ler(caminho).splitlines()):
            if n == 1 and linha.strip() == "---":
                frontmatter = True
                continue
            if frontmatter:
                frontmatter = linha.strip() != "---"
                if frontmatter:
                    out += [(rel, n, f"<{x}>") for x in SOLTO.findall(linha)]
                continue
            if prateleira and not dentro:
                if not h1 and linha.startswith("# "):
                    h1 = True
                    if TITULO_MOLDE.match(linha):
                        out.append((rel, n, linha.strip()))
                if linha.lstrip().startswith("<!-- Molde"):
                    out.append((rel, n, "<!-- Molde"))
            if dentro:
                if no_bloco and not modelo:
                    out += [(rel, n, f"<{x}>") for x in NO_BLOCO.findall(linha) if solto(x)]
                continue
            if linha.lstrip().startswith(("<!-- MODELO_INI", "<!-- MODELO_FIM")):
                modelo = "MODELO_INI" in linha
                continue
            if modelo:
                continue
            for parte in re.split(r"(`[^`]+`)", linha):  # crase protege `<!--` do comentário, e comentário esconde a crase
                if len(parte) > 1 and parte[0] == parte[-1] == "`":
                    if not comentario and re.fullmatch(r"`<(?![!/])[^<>]+>`", parte) and parte != "`<...>`":  # `<...>` é o nome genérico
                        out.append((rel, n, parte))
                    continue
                while parte:
                    if comentario:
                        _, fim, parte = parte.partition("-->")
                        comentario = not fim
                        continue
                    texto, ini, parte = parte.partition("<!--")
                    out += [(rel, n, f"<{x}>") for x in SOLTO.findall(texto) if solto(x)]
                    comentario = bool(ini)
    return out


def aplica(caminho, gerado):
    """Devolve (texto atual, texto novo) com o bloco gerado trocado."""
    atual = ler(caminho)
    if GERADO_INI not in atual or GERADO_FIM not in atual:
        raise SystemExit(f"{caminho}: faltam os marcadores do bloco gerado")
    antes, resto = atual.split(GERADO_INI, 1)
    _, depois = resto.split(GERADO_FIM, 1)
    return atual, f"{antes}{GERADO_INI}\n\n{gerado}\n\n{GERADO_FIM}{depois}"


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--check", action="store_true", help="só confere; sai 1 se um índice está velho, um link relativo está quebrado ou um Anexo está fora do lugar")
    p.add_argument("--placeholders", action="store_true", help="só lista placeholders <...> esquecidos; sai 1 se achar")
    p.add_argument("--raiz", default=".", help="raiz do repo (padrão: pasta atual)")
    a = p.parse_args(argv)
    if a.placeholders:
        achados = placeholders(a.raiz)
        for rel, n, ph in achados:
            print(f"{rel}:{n}: {ph}")
        print(f"{len(achados)} placeholder(s)." if achados else "Nenhum placeholder.", file=sys.stderr)
        return 1 if achados else 0
    velhos = []
    avisa_etiquetas(a.raiz)
    for nome, gera in (("todo.md", indice_todo), ("systems.md", indice_systems), ("README.md", indice_readme)):
        caminho = os.path.join(a.raiz, nome)
        if nome == "README.md" and (not os.path.exists(caminho) or GERADO_INI not in ler(caminho)):
            continue  # README sem bloco gerado: nada a fazer
        atual, novo = aplica(caminho, gera(a.raiz))
        if atual != novo:
            velhos.append(nome)
            if not a.check:
                with open(caminho, "w", encoding="utf-8") as f:
                    f.write(novo)
    quebrados = links_quebrados(a.raiz)
    for rel, n, url in quebrados:
        print(f"Link quebrado: {rel}:{n}: {url}", file=sys.stderr)
    fora = anexos_fora(a.raiz)
    for rel, conserto in fora:
        print(f"Anexo fora do lugar: {rel}: {conserto}", file=sys.stderr)
    if a.check and velhos:
        print("Índice desatualizado: " + ", ".join(velhos) + ". Rode python3 bootstrap/scripts/indices.py", file=sys.stderr)
    if a.check and (velhos or quebrados or fora):
        return 1
    print(("Atualizado: " + ", ".join(velhos)) if velhos else "Índices em dia.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
