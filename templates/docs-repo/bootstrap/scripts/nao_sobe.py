#!/usr/bin/env python3
"""Barra a Promotion: sai 1 se uma linha adicionada no diff casa com um item de `Never promote` do LINEAGE.md.

Rode no clone do Parent repo, no branch da Promotion, com o LINEAGE.md do repo de onde a mudança veio:

    python3 bootstrap/scripts/nao_sobe.py --lineage <repo de origem>/LINEAGE.md main..HEAD

No ai-stack o script fica em templates/docs-repo/bootstrap/scripts/. A Promotion para o ai-stack
também é um pull request lá, mas com a ideia genérica reescrita pelo dono, não o diff copiado.

Cada item de `Never promote` é uma expressão regular (Python) entre crases. Só as linhas adicionadas
contam. A saída diz arquivo, linha e o item, sem repetir o texto que casou (ele é o que não pode
vazar). Por quê: o que sobe ao Parent repo chega a todos os repos dele. Só biblioteca padrão, para
rodar também no Windows, e Python 3.8 ou mais novo (o do Ubuntu 20.04, no WSL).

Modo árvore, para um repo público (o ai-stack o roda no pre-push e no CI): confere todo arquivo de
texto da árvore de cada commit, não só um diff, porque o que já está no repo público também vaza, e
o que um commit do meio pôs e outro tirou continua no histórico:

    python3 bootstrap/scripts/nao_sobe.py [--lineage <LINEAGE.md> ...] [--padroes-arquivo <arquivo>] --arvore [REV ...]
    git rev-list <de>..<até> | python3 bootstrap/scripts/nao_sobe.py --arvore -

Sem REV, HEAD; `-` lê os commits da entrada, um por linha (a linha de comando do Windows tem limite).
`--ref NOME` (repita) confere também um nome de branch ou de tag, que o push publica.
`--padroes` imprime os padrões de nomes (de `--lineage` e `--padroes-arquivo`) um por linha, sem
repetir, no mesmo formato do arquivo de nomes (o que começa com `#` sai como `\\#`, para não virar
comentário): para conferir a lista que a varredura vai usar, ou gravá-la num arquivo de nomes. Sai 2
se algum não se lê: o pre-push do ai-stack o roda antes de varrer, para recusar o push sem a lista.

Duas camadas. A de formato (FORMATOS, abaixo) fica no script: diz só o formato (ID do Slack, chave
Jira, conta AWS, host interno, e-mail, IPv4 privado, chave e ID da AWS, token pelo prefixo do
emissor, chave privada), não um nome. A de nomes (empresa, pessoas, hosts) fica
fora do repo, num arquivo com uma expressão regular por linha (linha que começa com `#` é
comentário), porque o próprio padrão é o nome que não pode vazar, e nos itens de `Never promote` de
cada `--lineage` (repita para mais de um; todo item da lista, não só um bloco gerado). Item de
`Never promote` é sempre expressão regular, nos dois modos, nunca termo literal: um contrato só, que
o LINEAGE.md já declara. Com --arvore, um `--lineage` que falta, não se lê ou tem a lista vazia sai
2, porque uma lista que some deixaria os nomes passarem calados. Um achado que é inteiro um
exemplo conhecido (PERMITIDOS) passa; na linha que termina com `nao-sobe: ok`, também o achado que é
exatamente o trecho de um padrão de formato (um nome, nem dentro de um e-mail, não se libera com uma
linha do próprio repo), e a marca fica visível no diff de propósito, para quem revisa ver a exceção.
O texto e os padrões são comparados em NFKC e sem caractere de largura zero, para um nome escrito de
outro jeito não passar. A saída diz arquivo, linha e o nome
do padrão; do arquivo de nomes, só `arquivo:linha` dele (do LINEAGE.md, `<pasta>/LINEAGE.md:linha`),
nunca o padrão nem o texto que casou. O
caminho de um arquivo também é conferido (linha 0), e aí a saída o mostra: ele já está no repo.
Também conta o objeto de cada REV: autor, committer e mensagem do commit; nome, tagger e mensagem
da tag anotada (rótulo `(commit <sha>)` ou `(tag <sha>)`). Com `--licenca REV`, o nome do titular
do copyright no `LICENSE` da raiz de REV passa onde aparecer inteiro, porque o LICENSE já o publica:
assim o autor dos commits do dono não precisa de exceção, e nada novo entra no repo. REV é uma rev
fixa e já pública (o ai-stack usa a tag v1.3.2), não o commit conferido, que poria no LICENSE o
nome que quer liberar; uma REV que não existe sai 2.
Todo arquivo é lido como texto, mesmo o binário (atributo `binary`, NUL, Latin-1, UTF-16
decodificado; leitura); o que vem comprimido (PNG, PDF, planilha) não mostra o texto e passa.

`--excecoes <arquivo>`, com --arvore: um arquivo versionado de exceções por caminho, para o repo em
que um formato é conteúdo legítimo de um arquivo inteiro (o ID do Slack de cada ficha do diretório
de pessoas). Cada linha é um glob do caminho (fnmatch, em que `*` também passa por `/`) e, depois
de espaço, os nomes dos padrões que ele dispensa (`pessoas/* slack-id`), um ou mais. Linha sem nome
de padrão, ou com um glob que casa com todo arquivo (`*`, `**`), sai 2: desligaria a varredura sem
aviso. Linha que começa com `#` é comentário. Por que no repo e não na linha de comando: a exceção nova
aparece no diff do pull request, como a marca. Para uma linha só, prefira a marca. Vale para os
arquivos, não para o objeto do commit.
"""
import argparse
import codecs
import fnmatch
import os
import re
import subprocess
import sys
import unicodedata

CAMPO = re.compile(r"^- \*\*Never promote:\*\*")
ITEM = re.compile(r"^\s+- `([^`]+)`")
HUNK = re.compile(r"^@@ -\S+ \+(\d+)")

# Camada de formato do modo --arvore: revela só o formato, então fica versionada.
INICIO = r"(?:(?<![A-Za-z0-9])|(?<=%[0-9A-Fa-f]{2}))"  # o começo de uma chave ou token
FORMATOS = [
    # ID do Slack (usuário, canal, DM, grupo, workspace, time, bot, arquivo, enterprise...): uma
    # dessas letras e 8 a 11 maiúsculas ou dígitos, com ao menos um dígito, para não pegar palavra em
    # maiúsculas como CHANGELOG ou USERPROFILE.
    ("slack-id", r"\b[UCDGWTBSFE](?=[A-Z\d]*\d)[A-Z\d]{8,11}\b"),
    ("chave-jira", r"\b[A-Z][A-Z\d]{1,9}-\d+\b"),
    # O formato do ID de conta AWS: https://docs.aws.amazon.com/accounts/latest/reference/manage-acct-identifiers.html
    ("conta-aws", r"\b\d{12}\b"),
    # Host que termina em .local ou .internal; não pega nome de arquivo como CLAUDE.local.md ou
    # settings.local.json, em que o .local vem seguido de outra extensão.
    ("host-interno", r"\b[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.(?:local|internal)(?![A-Za-z0-9-]|\.[A-Za-z0-9])"),
    # E-mail: o mesmo padrão que o modelo põe no Never promote do LINEAGE.md.
    ("e-mail", r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"),
    # As três faixas da RFC 1918: https://www.rfc-editor.org/rfc/rfc1918
    ("ipv4-privado", r"\b(?:10\.\d{1,3}\.\d{1,3}\.\d{1,3}|172\.(?:1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3}|192\.168\.\d{1,3}\.\d{1,3})\b"),
    # ID de chave de acesso e ID único da AWS (usuário, role, grupo, política...), pelo prefixo:
    # https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_identifiers.html#identifiers-unique-ids
    # Começa depois de algo que não é letra nem dígito, ou de um escape de URL (%3D), e não com \b,
    # que perderia KEY_AKIA... e TOKEN_ghp_... (o _ conta como letra para o \b).
    ("chave-aws", INICIO + r"(?:ABIA|ACCA|AGPA|AIDA|AIPA|AKIA|ANPA|ANVA|APKA|AROA|ASCA|ASIA)[0-9A-Z]{16,17}(?![A-Za-z0-9])"),
    # Token pelo prefixo do emissor, com o comprimento mínimo de um token real, para o prefixo citado
    # num texto (`ghp_`, `xoxb-`) passar: GitHub (ghp_, gho_, ghu_, ghs_, ghr_, github_pat_), Slack
    # (xoxb-, xoxp-, xoxe- do refresh, xapp-...; o xoxe.xoxp- da rotação cai no xoxp-), Atlassian
    # (ATATT do API token, e ATBB da senha de app do Bitbucket; o ATCTT do access token só aparece
    # em relato da comunidade, não na documentação da Atlassian, e fica de fora), GitLab (glpat-),
    # Google (AIza), Anthropic (sk-ant-) e OpenAI (sk-proj-, sk-svcacct-, sk-admin- e a chave antiga
    # com o marcador T3BlbkFJ; o sk- antigo sem o marcador seria largo demais). A chave secreta da
    # AWS não tem prefixo e fica de fora. Lista dos emissores: https://docs.github.com/en/code-security/secret-scanning/introduction/supported-secret-scanning-patterns
    ("token", INICIO + r"(?:gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{22,}|xox[abposre]-[A-Za-z0-9-]{10,}"
              r"|xapp-\d-[A-Za-z0-9-]{10,}|AT(?:ATT|BB)[A-Za-z0-9_=+/-]{20,}|glpat-[A-Za-z0-9_-]{20,}"
              r"|AIza[0-9A-Za-z_-]{35}|sk-(?:ant|proj|svcacct|admin)-[A-Za-z0-9_-]{20,}|sk-[A-Za-z0-9]{20}T3BlbkFJ[A-Za-z0-9]{20})"),
    # Chave privada PEM (RSA, EC, OPENSSH...) e a do PGP (PRIVATE KEY BLOCK).
    ("chave-privada", r"-----BEGIN (?:[A-Z]+ )*PRIVATE KEY(?: BLOCK)?-----"),
]
# Exemplos que casam com um formato e não revelam nada: o achado que é inteiro um destes passa.
PERMITIDOS = [re.compile(p) for p in (
    r"PROJ-123", r"ABC-\d+",  # chaves de exemplo das rules e dos moldes
    # Nomes técnicos no formato de chave Jira (SHA-256, UTF-8, RFC-1918, TLS-1, CVE-2024-1234 inteiro).
    r"(?:SHA|UTF|CVE|RFC|ISO|AES|TLS|HTTP)-\d+(?:-\d+)?",
    r"123456789012",  # a conta de exemplo da documentação da AWS
    r"A[A-Z]{3}[0-9A-Z]{9,10}EXAMPLE",  # as chaves de exemplo da AWS (AKIAIOSFODNN7EXAMPLE)
    # Chave ou token de exemplo só com X depois do prefixo (AKIAXXXXXXXXXXXXXXXX, ghp_XXXX...).
    r"A[A-Z]{3}X{16,17}", r"(?:[A-Za-z]+[_.-])+X{10,}",
    # As redes da RFC 1918 e os IPs de exemplo dos moldes e dos testes.
    r"10\.0\.0\.0", r"172\.16\.0\.0", r"192\.168\.0\.0",
    r"10\.1\.2\.3", r"10\.0\.0\.1", r"172\.20\.1\.1", r"192\.168\.0\.10",
    r"noreply@anthropic\.com",  # o trailer Co-Authored-By dos commits feitos com o Claude
    # Domínios reservados para exemplo e teste (RFC 2606): https://www.rfc-editor.org/rfc/rfc2606
    r"[^@\s]+@(?:[A-Za-z0-9-]+\.)*(?:example\.(?:com|net|org)|[A-Za-z0-9-]+\.(?:example|invalid|test))",
    r"[^@\s]+@[A-Za-z0-9._-]+\.md",  # import de arquivo do Claude Code (@RTK.md), não e-mail
    r"git@(?:ssh\.)?(?:github\.com|gitlab\.com|bitbucket\.org)",  # o usuário SSH dos hosts git públicos
    # O e-mail que o GitHub dá a cada conta para os commits, feito para ser público:
    # https://docs.github.com/en/account-and-profile/setting-up-and-managing-your-personal-account-on-github/managing-email-preferences/setting-your-commit-email-address
    r"(?:\d+\+)?[A-Za-z0-9-]+@users\.noreply\.github\.com",
    r"noreply@github\.com",  # o committer que o GitHub põe no merge e na edição feitos pelo site
)]
MARCA = "nao-sobe: ok"
DE_FORMATO = {n for n, _ in FORMATOS}  # o que estes acham, a MARCA dispensa; um nome, não
# Caracteres sem largura (espaço zero, junções, hífen mole, BOM), que partem um nome sem aparecer.
SEM_LARGURA = re.compile("[\u00ad\u034f\u180e\u200b-\u200f\u2060-\u2064\ufeff]")


def normal(t):
    """O texto como se lê: NFKC (letra de largura cheia, ligadura, acento decomposto viram a forma
    comum) e sem caractere de largura zero, para um nome escrito de outro jeito não passar."""
    return SEM_LARGURA.sub("", unicodedata.normalize("NFKC", t))


def entradas_com_linha(texto):
    """(linha, item) da lista `Never promote`: o primeiro trecho entre crases de cada linha recuada abaixo do campo.

    A lista acaba na primeira linha sem recuo. Falha fechada (ValueError) em vez de perder item
    calada: um item da lista que não começa pela expressão entre crases, e um item depois do fim
    (uma linha sem recuo no meio, como um comentário HTML, cortaria o resto)."""
    out, estado = [], "antes"
    for i, linha in enumerate(texto.splitlines(), 1):
        if estado == "antes":
            estado = "dentro" if CAMPO.match(linha) else estado
        elif estado == "dentro" and re.match(r"\s+- ", linha):
            m = ITEM.match(linha)
            if not m:
                raise ValueError(f"linha {i}: item de `Never promote` que não começa pela expressão entre crases")
            out.append((i, m.group(1)))
        elif estado == "dentro" and linha.strip() and not linha[0].isspace():
            estado = "depois"
        elif estado == "depois" and ITEM.match(linha):
            raise ValueError(f"linha {i}: item de `Never promote` depois do fim da lista (uma linha sem recuo a cortou)")
    return out


def entradas(texto):
    """Os itens da lista `Never promote`."""
    return [p for _, p in entradas_com_linha(texto)]


def caminho_do_cabecalho(valor, prefixo):
    """O caminho de um `--- a/x` ou `+++ b/x`, também entre aspas (tab, aspas, barra invertida), ou
    None para /dev/null. Outro formato sai com erro: pular o arquivo deixaria o conteúdo passar."""
    if valor == "/dev/null":
        return None
    if valor.startswith('"') and valor.endswith('"'):
        valor = codecs.escape_decode(valor[1:-1].encode("utf-8"))[0].decode("utf-8", "replace")
    if not valor.startswith(prefixo):
        raise ValueError(f"cabeçalho de diff que não se lê: {valor!r}")
    return valor[len(prefixo):]


def caminho_do_diff(resto):
    """O caminho de um `diff --git a/x b/x`: com --no-renames os dois lados são o mesmo caminho, então
    a linha se parte ao meio, mesmo com espaço no nome. Outro formato sai com erro, como no cabeçalho."""
    meio = len(resto) // 2
    a, b = caminho_do_cabecalho(resto[:meio], "a/"), caminho_do_cabecalho(resto[meio + 1:], "b/")
    if a != b or resto[meio:meio + 1] != " ":
        raise ValueError(f"cabeçalho de diff que não se lê: {resto!r}")
    return b


def adicionadas(diff):
    """(arquivo, linha no arquivo novo, texto) de cada linha adicionada de um diff unificado com -U0;
    a linha 0 é o caminho de um arquivo novo (um renomeado também, com --no-renames), vazio também."""
    # `+++ ` só é cabeçalho entre o `diff --git` e o primeiro `@@`: dentro do hunk, é uma linha
    # adicionada que começa com `++ ` (ou um `-- ` removido vira `--- `). O caminho do arquivo novo vem
    # do `diff --git`, porque o vazio não tem `---` nem `+++`.
    arq, n, cabecalho = None, 0, False
    # Só \n: o splitlines() também quebra em \r, \f, \v, \x1c-\x1e, \x85, U+2028 e U+2029, e o que
    # viesse depois dessas quebras não começaria com `+`.
    for linha in diff.split("\n"):
        if linha.startswith("diff --git "):
            arq, cabecalho = caminho_do_diff(linha[11:]), True
        elif cabecalho and linha.startswith("new file mode "):
            yield arq, 0, arq
        elif cabecalho and linha.startswith("+++ "):
            arq = caminho_do_cabecalho(linha[4:], "b/")
        elif linha.startswith("@@"):
            m = HUNK.match(linha)
            n, cabecalho = (int(m.group(1)) if m else 0), False
        elif arq and not cabecalho and linha.startswith("+"):
            yield arq, n, linha[1:]
            n += 1


def achados(diff, padroes):
    """(arquivo, linha, padrão) de cada linha adicionada que casa com um padrão."""
    regs = [(p, re.compile(normal(p))) for p in padroes]  # o padrão na forma do texto, ou em NFD nunca casaria
    return [(arq, n, p) for arq, n, texto in adicionadas(diff) for p, r in regs if r.search(normal(texto))]


def valida(nome, p):
    try:
        re.compile(normal(p))
    except re.error as e:
        raise ValueError(f"{nome}: expressão regular inválida ({e.msg})") from None
    return nome, p


def padroes_do_arquivo(caminho):
    """(nome, regex em texto) de cada linha de um arquivo de nomes; o nome é `arquivo:linha`, nunca o padrão."""
    base, out = os.path.basename(caminho), []
    with open(caminho, encoding="utf-8") as f:
        for i, linha in enumerate(f, 1):
            p = linha.strip()
            if p and not p.startswith("#"):
                out.append(valida(f"{base}:{i}", p))
    return out


def padroes_do_lineage(caminho):
    """(nome, regex em texto) de cada item de `Never promote`; o nome é `<pasta>/LINEAGE.md:linha`."""
    nome = os.path.join(os.path.basename(os.path.dirname(os.path.abspath(caminho))), os.path.basename(caminho))
    with open(caminho, encoding="utf-8") as f:
        try:
            itens = entradas_com_linha(f.read())
        except ValueError as e:
            raise ValueError(f"{nome}: {e}") from None
    if not itens:
        raise ValueError(f"{nome}: lista `Never promote` vazia (é o LINEAGE.md certo?)")
    return [valida(f"{nome}:{i}", p) for i, p in itens]


def nomeados(a):
    """Os padrões de nomes de --lineage e --padroes-arquivo; OSError ou ValueError se algum não se lê."""
    out = []
    for f in a.lineage or []:
        out += padroes_do_lineage(f)
    for f in a.padroes_arquivo:
        out += padroes_do_arquivo(f)
    return out


def git_bytes(repo, *args, entrada=None):
    # Bytes, não texto: o modo texto do Python troca um \r solto por quebra de linha.
    r = subprocess.run(["git", "-C", repo, *args], input=entrada, capture_output=True)
    if r.returncode:
        raise ValueError(r.stderr.decode("utf-8", "replace").strip() or f"git {args[0]} falhou")
    return r.stdout


def leitura(b):
    """Uma linha em bytes como texto, com cada leitura que pode mostrar um nome, separadas por espaço:
    UTF-8 e, quando não é UTF-8 válido, também cp1252 (Latin-1 nas letras; o encoding ISO-8859-1 de
    uma mensagem de commit); com NUL, o NUL tirado (UTF-16 sem BOM, um NUL por caractere, que
    partiria o nome) e trocado por espaço (separador de binário, que colaria duas palavras)."""
    try:
        ls = [b.decode("utf-8")]
    except UnicodeDecodeError:
        ls = [b.decode("utf-8", "replace"), b.decode("cp1252", "replace")]
    if b"\0" in b:
        ls = [x for t in ls for x in (t.replace("\0", ""), t.replace("\0", " "))]
    return " ".join(dict.fromkeys(ls))


def texto(b):
    """O conteúdo de um blob como texto: UTF-16 com BOM decodificado; o resto, linha a linha (leitura)."""
    if b[:2] in (b"\xff\xfe", b"\xfe\xff"):
        return b.decode("utf-16", "replace")
    return "\n".join(map(leitura, b.split(b"\n")))


def blobs(repo, shas):
    """{sha: texto} de cada blob, lidos de uma vez pelo git cat-file --batch."""
    out, saida, i = {}, git_bytes(repo, "cat-file", "--batch", entrada="".join(f"{s}\n" for s in shas).encode()), 0
    for sha in shas:
        fim = saida.index(b"\n", i)
        tamanho = int(saida[i:fim].split()[2])
        out[sha] = texto(saida[fim + 1:fim + 1 + tamanho])
        i = fim + 2 + tamanho
    return out


def excecoes_do_arquivo(caminho):
    """(glob, nomes) de cada linha do arquivo de exceções; ValueError (saída 2) na linha que desligaria tudo."""
    out = []
    with open(caminho, encoding="utf-8") as f:
        for n, linha in enumerate(f, 1):
            campos = linha.split()
            if not campos or campos[0].startswith("#"):
                continue
            # Uma linha larga demais desligaria a varredura em silêncio, e o merge sem approve confia nela.
            if len(campos) < 2:
                raise ValueError(f"{caminho}:{n}: exceção sem nome de padrão; escreva depois do glob os que ela dispensa (`{campos[0]} slack-id`)")
            if all(fnmatch.fnmatchcase(p, campos[0]) for p in ("x", "a/b/c.md", ".x")):
                raise ValueError(f"{caminho}:{n}: o glob `{campos[0]}` casa com todo arquivo; restrinja à pasta ou ao arquivo")
            out.append((campos[0], set(campos[1:])))
    return out


def dispensado(arq, nome, excecoes):
    return any(fnmatch.fnmatchcase(arq, g) and (not nomes or nome in nomes) for g, nomes in excecoes)


def arquivos(repo, rev):
    """(arquivo, sha do blob ou None) de cada entrada da árvore de rev (None: submódulo)."""
    out = []
    for reg in filter(None, git_bytes(repo, "ls-tree", "-r", "-z", "--full-tree", rev).split(b"\0")):
        meta, arq = reg.split(b"\t", 1)
        _, tipo, sha = meta.decode().split()
        out.append((arq.decode("utf-8", "replace"), sha if tipo == "blob" else None))
    return out


# A linha de copyright do LICENSE: o nome do dono do repo, que o LICENSE já publica.
COPYRIGHT = re.compile(r"^\s*Copyright\s+(?:\(c\)\s*|©\s*)?\d{4}(?:\s*[-–]\s*\d{4})?,?\s+(.+?)\s*$", re.I | re.M)


def dono(repo, rev):
    """O titular do copyright no LICENSE da raiz de rev, ou None (sem LICENSE, sem a linha). Uma rev
    que não existe sai com erro (ValueError): sem ela, o nome que devia passar barraria o push sem
    dizer por quê."""
    try:
        git_bytes(repo, "rev-parse", "--verify", "--quiet", f"{rev}^{{tree}}")
    except ValueError:
        raise ValueError(f"--licenca {rev}: essa rev não existe neste clone") from None
    r = subprocess.run(["git", "-C", repo, "cat-file", "blob", f"{rev}:LICENSE"], capture_output=True)
    m = COPYRIGHT.search(texto(r.stdout)) if r.returncode == 0 else None
    return m.group(1) if m else None


def metadados(repo, rev):
    """(rótulo, linha, texto) do objeto de rev: autor, committer e mensagem do commit; nome, tagger e
    mensagem da tag anotada, e a do cabeçalho `mergetag`, que o merge de uma tag anotada embute no
    commit e publica com ele, mesmo depois que a tag é apagada (sem a assinatura, que é base64 e
    casaria por acaso). O rótulo diz o tipo e o objeto, porque o mesmo achado em dois commits são
    dois achados."""
    sha, tipo = git_bytes(repo, "cat-file", "--batch-check=%(objectname) %(objecttype)", entrada=f"{rev}\n".encode()).decode().split()[:2]
    if tipo not in ("commit", "tag"):
        return []
    rotulo, out, cabecalho, campo, assinatura = f"({tipo} {sha[:12]})", [], True, "", False
    for n, linha in enumerate(texto(git_bytes(repo, "cat-file", tipo, sha)).split("\n"), 1):
        if not cabecalho:
            out.append((rotulo, n, linha))
        elif not linha:
            cabecalho = False  # a linha em branco que abre a mensagem
        else:
            # Linha que começa com espaço continua o campo de cima.
            campo, valor = (campo, linha[1:]) if linha.startswith(" ") else (linha.split(" ", 1) + [""])[:2]
            assinatura = (assinatura or re.match(r"-----BEGIN [A-Z ]*SIGNATURE-----", valor)) and not valor.startswith("-----END")
            if campo in ("author", "committer", "tagger", "tag") or campo == "mergetag" and not assinatura:
                out.append((rotulo, n, re.sub(r" \d+ [+-]\d{4}$", "", valor)))  # sem a data
    return out


def achados_commit(repo, rev, padroes, cache, excecoes=(), quem=None):
    """(arquivo, linha, nome do padrão) da árvore de rev; a linha 0 é o caminho do arquivo.

    Todo blob é lido como texto, pelo objeto, não pelo git grep: assim nem atributo (`binary`,
    `-diff`, no .gitattributes ou no .git/info/attributes), nem NUL, nem UTF-16 tiram um arquivo da
    conferência. O alvo de um link simbólico é o conteúdo do blob dele, e é conferido também.
    `cache` guarda os achados de cada blob entre commits: um blob que não mudou não é lido de novo.
    Também confere o objeto (metadados) e deixa passar o nome `quem` (dono)."""
    lista = arquivos(repo, rev)
    novos = list(dict.fromkeys(sha for _, sha in lista if sha and sha not in cache))
    for sha, t in blobs(repo, novos).items():
        cache[sha] = achados_arvore((("", n, linha) for n, linha in enumerate(t.split("\n"), 1)), padroes, quem)
    out = achados_arvore(metadados(repo, rev), padroes, quem)
    for arq, sha in lista:
        # As exceções depois do cache, porque o mesmo blob pode estar em caminhos com e sem exceção.
        achou = achados_arvore([(arq, 0, arq)], padroes, quem) + [(arq, n, nome) for _, n, nome in cache.get(sha, ())]
        out += [x for x in achou if not dispensado(arq, x[2], excecoes)]
    return out


def achados_arvore(linhas, padroes, quem=None):
    """(arquivo, linha, nome do padrão) de cada linha com um achado fora de PERMITIDOS; a MARCA no fim
    da linha dispensa só o achado que é o trecho de um padrão de formato, porque um nome liberado por
    uma linha do próprio repo passaria também no CI. Não vale no caminho (linha 0).
    Um achado dentro do nome `quem` (o dono do LICENSE) passa: o nome já é público no LICENSE."""
    out, quem = [], quem and normal(quem)
    for arq, n, texto in linhas:
        texto = normal(texto)
        # Passa o achado dentro do nome do dono e, na linha com a MARCA, o que é exatamente o trecho
        # de um padrão de formato (também quando outro padrão, como o e-mail de um LINEAGE.md, o acha);
        # um nome dentro desse trecho (o domínio de um e-mail, um host), não.
        livres = [k.span() for k in re.finditer(re.escape(quem), texto)] if quem else []
        formato = {k.span() for nome, r in padroes if nome in DE_FORMATO for k in r.finditer(texto)} \
            if n and texto.rstrip().endswith(MARCA) else set()
        for nome, r in padroes:
            if any(not any(ok.fullmatch(m.group(0)) for ok in PERMITIDOS) and m.span() not in formato
                   and not any(i <= m.start() and m.end() <= f for i, f in livres) for m in r.finditer(texto)):
                out.append((arq, n, nome))
    return out


def arvore(a):
    revs = sys.stdin.read().split() if a.arvore == ["-"] else a.arvore or ["HEAD"]
    try:
        padroes = [(n, re.compile(normal(p))) for n, p in FORMATOS + nomeados(a)]  # na forma do texto, como no diff
        excecoes = excecoes_do_arquivo(a.excecoes) if a.excecoes else ()
        quem = dono(a.repo, a.licenca) if a.licenca else None
        vistos, lista, cache = set(), [], {}
        # O nome de branch ou de tag do push (--ref), rótulo `(ref)` e linha na ordem dada.
        lista += [("", *x) for x in achados_arvore((("(ref)", i, r) for i, r in enumerate(a.ref, 1)), padroes, quem)]
        for rev in revs:  # o mesmo achado em vários commits sai uma vez, com o primeiro commit
            for achado in achados_commit(a.repo, rev, padroes, cache, excecoes, quem):
                if achado not in vistos:
                    vistos.add(achado)
                    lista.append((rev, *achado))
    except (OSError, ValueError) as e:
        print(e, file=sys.stderr)
        return 2
    for rev, arq, n, nome in lista:
        print(f"{rev[:12] + ' ' if rev and len(revs) > 1 else ''}{arq}:{n}: casa com {nome}")
    print(f"{len(lista)} linha(s) que não sobem: troque por um nome genérico ou, se é só um exemplo, termine a linha com `{MARCA}`."
          if lista else f"Nada dos padrões em {len(revs)} commit(s){f' e {len(a.ref)} nome(s) de ref' if a.ref else ''}.", file=sys.stderr)
    return 1 if lista else 0


def imprime_padroes(a):
    try:
        lista = nomeados(a)
    except (OSError, ValueError) as e:
        print(e, file=sys.stderr)
        return 2
    # No arquivo de nomes, `#` abre comentário: o item que começa com ele sai como `\#`, o mesmo padrão.
    print("\n".join(dict.fromkeys("\\" + p.strip() if p.strip().startswith("#") else p for _, p in lista)))
    return 0


def main(argv=None):
    # Um replace ref (git replace) mostraria à conferência outro objeto, não o que o push manda.
    os.environ["GIT_NO_REPLACE_OBJECTS"] = "1"
    a = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    a.add_argument("range", nargs="?", help="intervalo do git diff, como main..HEAD ou v1.0.0..HEAD")
    a.add_argument("--lineage", action="append", metavar="LINEAGE.md",
                   help="LINEAGE.md com a lista; repita para somar mais de um (padrão: o da pasta atual, só no modo diff)")
    a.add_argument("--repo", default=".", help="repo do diff (padrão: pasta atual)")
    a.add_argument("--arvore", nargs="*", metavar="REV",
                   help="confere a árvore inteira de cada REV (padrão: HEAD; `-` lê da entrada) com FORMATOS, em vez de um diff")
    a.add_argument("--padroes-arquivo", action="append", default=[], metavar="ARQUIVO",
                   help="com --arvore: arquivo de nomes, uma expressão regular por linha (repita para mais de um)")
    a.add_argument("--excecoes", metavar="ARQUIVO",
                   help="com --arvore: arquivo versionado de exceções, um glob de caminho por linha e, depois, os nomes dos padrões que ele dispensa")
    a.add_argument("--ref", action="append", default=[], metavar="NOME",
                   help="com --arvore: confere também este nome de branch ou de tag (repita para mais de um)")
    a.add_argument("--licenca", metavar="REV",
                   help="com --arvore: o titular do copyright no LICENSE de REV, uma rev já pública, passa onde aparecer inteiro")
    a.add_argument("--padroes", action="store_true",
                   help="imprime os padrões de nomes de --lineage e --padroes-arquivo, um por linha, e sai")
    p, a = a, a.parse_args(argv)
    if a.padroes:
        return imprime_padroes(a)
    if a.arvore is not None:
        if a.range:
            p.error("--arvore não leva intervalo")
        return arvore(a)
    if not a.range:
        p.error("falta o intervalo (main..HEAD) ou --arvore")
    padroes = []
    for lin in a.lineage or ["LINEAGE.md"]:
        if not os.path.isfile(lin):
            print(f"Sem {lin}: rode na raiz ou passe --lineage.", file=sys.stderr)
            return 2
        with open(lin, encoding="utf-8") as f:
            try:
                itens = entradas(f.read())
            except ValueError as e:
                print(f"{lin}: {e}", file=sys.stderr)
                return 2
        for p in itens:
            try:
                re.compile(p)
            except re.error as e:
                print(f"{lin}: item `{p}` não é expressão regular válida: {e}", file=sys.stderr)
                return 2
        padroes += [p for p in itens if p not in padroes]
    if not padroes:
        print("Lista `Never promote` vazia; nada a conferir.", file=sys.stderr)
        return 0
    # Prefixos explícitos, porque diff.noprefix e diff.mnemonicPrefix do config os trocam; --text e
    # --no-textconv leem todo arquivo como texto; --no-renames mostra o caminho novo de um renomeado.
    r = subprocess.run(["git", "-C", a.repo, "-c", "core.quotePath=false", "diff", "--no-color", "--no-ext-diff", "--no-textconv",
                        "--text", "--no-renames", "--src-prefix=a/", "--dst-prefix=b/", "-U0", a.range],
                       capture_output=True)  # bytes: o modo texto troca um \r solto por quebra de linha
    if r.returncode:
        print(r.stderr.decode("utf-8", "replace").strip() or f"git diff {a.range} falhou", file=sys.stderr)
        return 2
    try:
        lista = achados("\n".join(map(leitura, r.stdout.split(b"\n"))), padroes)
    except ValueError as e:
        print(e, file=sys.stderr)
        return 2
    for arq, n, p in lista:
        print(f"{arq}:{n}: casa com `{p}` (Never promote)")
    print(f"{len(lista)} linha(s) que não sobem: torne a mudança genérica antes da Promotion." if lista else "Nada da lista Never promote no diff.", file=sys.stderr)
    return 1 if lista else 0


if __name__ == "__main__":
    sys.exit(main())
