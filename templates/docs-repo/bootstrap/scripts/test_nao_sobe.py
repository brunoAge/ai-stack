import contextlib, io, os, re, shutil, subprocess, tempfile, unittest, unittest.mock
import nao_sobe as ns

AQUI = os.path.dirname(os.path.abspath(__file__))
LINEAGE = "# L\n\n- **Copied from:** —\n- **Never promote:**\n  - `\\b10\\.\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\b` — IP\n  - `\\b\\d{12}\\b` — conta\n\nTexto `fora` da lista.\n"


def git(raiz, *args):
    subprocess.run(["git", "-C", raiz, "-c", "user.name=t", "-c", "user.email=t@t.invalid", *args], check=True, capture_output=True)


def no_indice(raiz, nome, dado):
    """Põe o arquivo direto no índice, sem passar pelo disco: o Windows não aceita tab nem aspas no nome."""
    sha = subprocess.run(["git", "-C", raiz, "hash-object", "-w", "--stdin"], input=dado, check=True, capture_output=True).stdout.decode().strip()
    git(raiz, "-c", "core.protectNTFS=false", "update-index", "--add", "--cacheinfo", f"100644,{sha},{nome}")


class Test(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()  # apaga também os objetos do git, só leitura no Windows
        self.addCleanup(tmp.cleanup)
        self.raiz = tmp.name
        git(self.raiz, "init", "-q")
        with open(os.path.join(self.raiz, "LINEAGE.md"), "w", encoding="utf-8") as f:
            f.write(LINEAGE)
        with open(os.path.join(self.raiz, "a.md"), "w", encoding="utf-8") as f:
            f.write("um\n")
        git(self.raiz, "add", "-A")
        git(self.raiz, "commit", "-qm", "1")

    def roda(self, *args):
        with contextlib.redirect_stdout(io.StringIO()) as out, contextlib.redirect_stderr(io.StringIO()):
            rc = ns.main(["--repo", self.raiz, "--lineage", os.path.join(self.raiz, "LINEAGE.md"), *args])
        return rc, out.getvalue()

    def commit(self, texto):
        with open(os.path.join(self.raiz, "a.md"), "a", encoding="utf-8") as f:
            f.write(texto)
        git(self.raiz, "commit", "-qam", "x")

    def test_entradas(self):
        self.assertEqual(ns.entradas(LINEAGE), [r"\b10\.\d{1,3}\.\d{1,3}\.\d{1,3}\b", r"\b\d{12}\b"])

    def test_lista_que_se_perderia_sai_com_erro(self):
        for texto in ("- **Never promote:**\n  - `Zeta`\n<!-- BLOCO -->\n  - `Acme`\n",
                      "- **Never promote:**\n  - `Zeta`\n  - Acme, `Beta`\n"):
            with self.subTest(texto):
                with self.assertRaises(ValueError):
                    ns.entradas(texto)
                outro = os.path.join(self.raiz, "OUTRO.md")
                with open(outro, "w", encoding="utf-8") as f:
                    f.write(texto)
                self.assertEqual(self.roda("--lineage", outro, "HEAD")[0], 2)
                with contextlib.redirect_stderr(io.StringIO()) as err:
                    self.assertEqual(ns.main(["--lineage", outro, "--padroes"]), 2)
                self.assertNotIn("Acme", err.getvalue())
        # Recuado, o comentário (como o bloco gerado do diretório) e o texto depois da lista passam.
        self.assertEqual(ns.entradas("- **Never promote:**\n  - `Zeta`\n  <!-- BLOCO -->\n  - `Acme`\n\nTexto `fora`.\n"), ["Zeta", "Acme"])

    def test_barra_ip_e_conta(self):
        self.commit("host 10.1.2.3\nconta 123456789012\n")
        rc, out = self.roda("HEAD~1..HEAD")
        self.assertEqual(rc, 1)
        self.assertIn("a.md:2:", out)
        self.assertIn("a.md:3:", out)
        self.assertNotIn("10.1.2.3", out)  # não repete o que casou

    def test_passa_limpo_e_ignora_removida(self):
        self.commit("host <ip>\n")
        self.assertEqual(self.roda("HEAD~1..HEAD")[0], 0)
        with open(os.path.join(self.raiz, "a.md"), "w", encoding="utf-8") as f:
            f.write("")
        git(self.raiz, "commit", "-qam", "tira")
        self.assertEqual(self.roda("HEAD~1..HEAD")[0], 0)  # linha removida não conta

    def test_linha_com_mais_mais_nao_e_cabecalho(self):
        """Uma linha `++ ` vira `+++ ` no diff; não pode desligar a conferência do resto do arquivo."""
        with open(os.path.join(self.raiz, "a.md"), "w", encoding="utf-8") as f:
            f.write("-- tirada\n")
        git(self.raiz, "commit", "-qam", "y")
        with open(os.path.join(self.raiz, "a.md"), "w", encoding="utf-8") as f:
            f.write("++ posta\nconta 123456789012\n")
        git(self.raiz, "commit", "-qam", "z")
        rc, out = self.roda("HEAD~1..HEAD")
        self.assertEqual((rc, out.splitlines()), (1, ["a.md:2: casa com `\\b\\d{12}\\b` (Never promote)"]))

    def test_diff_com_dois_lineage(self):
        outro = os.path.join(self.raiz, "OUTRO.md")
        with open(outro, "w", encoding="utf-8") as f:
            f.write("- **Never promote:**\n  - `Acme`\n")
        self.commit("feito na Acme\n")
        rc, out = self.roda("--lineage", outro, "HEAD~1..HEAD")
        self.assertEqual((rc, out), (1, "a.md:2: casa com `Acme` (Never promote)\n"))

    def test_diff_fecha_em_config_nome_e_binario(self):
        """O diff da Promotion não zera com config de prefixo, nem pula nome estranho, renomeado ou binário."""
        outro = os.path.join(self.raiz, "..", os.path.basename(self.raiz) + "-L.md")
        self.addCleanup(os.remove, outro)
        with open(outro, "w", encoding="utf-8") as f:
            f.write("- **Never promote:**\n  - `\\bAcme\\b`\n")
        def um_commit(nome, dado=b"feito na Acme\n"):
            git(self.raiz, "add", "-A")
            no_indice(self.raiz, nome, dado)
            git(self.raiz, "commit", "-qm", "q")
            return self.roda("--lineage", outro, "HEAD~1..HEAD")
        for config in ("diff.noprefix=true", "diff.mnemonicPrefix=true", "diff.dstPrefix=y/"):
            with self.subTest(config):
                chave, valor = config.split("=")
                git(self.raiz, "config", chave, valor)
                self.assertEqual(um_commit(f"{chave}.md")[0], 1)
                git(self.raiz, "config", "--unset", chave)
        casos = [("tab\tnome.md", None), ('aspas".md', None), ("espaço ç.md", None), ("b.bin", b"x\0Acme\n"), ("c.bin", b"Acme\0x\n"),
                 ("u16.md", "feito na Acme\n".encode("utf-16"))]
        for nome, dado in casos:
            with self.subTest(nome):
                rc, out = um_commit(nome, *(dado,) if dado else ())
                self.assertEqual(rc, 1)
                self.assertIn(":1: casa com `\\bAcme\\b`", out)
        with open(os.path.join(self.raiz, ".gitattributes"), "w") as f:
            f.write("*.txt binary\n")
        self.assertEqual(um_commit("z.txt")[0], 1)
        git(self.raiz, "mv", "a.md", "Acme-notas.md")
        git(self.raiz, "commit", "-qm", "mv")
        self.assertEqual(self.roda("--lineage", outro, "HEAD~1..HEAD"), (1, "Acme-notas.md:0: casa com `\\bAcme\\b` (Never promote)\n"))

    def test_diff_so_quebra_em_nova_linha(self):
        """\f, \v, \x1c, \x85, U+2028 e um \r solto não partem a linha: o que vem depois é conferido."""
        for sep in ("\v", "\f", "\x1c", "\x85", "\u2028", "\u2029", "\r"):
            with self.subTest(repr(sep)):
                with open(os.path.join(self.raiz, "a.md"), "ab") as f:
                    f.write(f"ok {sep} conta 123456789012\n".encode())
                git(self.raiz, "commit", "-qam", "x")
                self.assertEqual(self.roda("HEAD~1..HEAD")[0], 1)
        with open(os.path.join(self.raiz, "mac.md"), "wb") as f:
            f.write(b"um\r123456789012\r")  # só CR, como no Mac antigo
        git(self.raiz, "add", "-A")
        git(self.raiz, "commit", "-qm", "cr")
        self.assertEqual(self.roda("HEAD~1..HEAD"), (1, "mac.md:1: casa com `\\b\\d{12}\\b` (Never promote)\n"))

    def test_arquivo_novo_vazio_tem_o_caminho_conferido(self):
        for nome in ("123456789012.md", "com espaço 123456789012.md", "tab\t123456789012.md"):
            with self.subTest(nome):
                no_indice(self.raiz, nome, b"")
                git(self.raiz, "commit", "-qm", "vazio")
                self.assertEqual(self.roda("HEAD~1..HEAD"), (1, f"{nome}:0: casa com `\\b\\d{{12}}\\b` (Never promote)\n"))

    def test_diff_em_latin_1(self):
        outro = os.path.join(self.raiz, "..", os.path.basename(self.raiz) + "-L.md")
        self.addCleanup(os.remove, outro)
        with open(outro, "w", encoding="utf-8") as f:
            f.write("- **Never promote:**\n  - `\\bJos\u00e9\\b`\n")
        with open(os.path.join(self.raiz, "a.md"), "ab") as f:
            f.write(b"feito por Jos\xe9\n")
        git(self.raiz, "commit", "-qam", "l1")
        self.assertEqual(self.roda("--lineage", outro, "HEAD~1..HEAD")[0], 1)

    def test_diff_com_padrao_em_nfd(self):
        outro = os.path.join(self.raiz, "..", os.path.basename(self.raiz) + "-L.md")
        self.addCleanup(os.remove, outro)
        with open(outro, "w", encoding="utf-8") as f:
            f.write("- **Never promote:**\n  - `Jose\u0301`\n")
        self.commit("feito por Jos\u00e9\n")
        self.assertEqual(self.roda("--lineage", outro, "HEAD~1..HEAD")[0], 1)

    def test_cabecalho_que_nao_se_le_sai_2(self):
        with self.assertRaises(ValueError):
            list(ns.adicionadas("diff --git x/a y/a\n--- x/a\n+++ y/a\n@@ -0,0 +1 @@\n+Acme\n"))

    def test_sem_lineage_e_range_ruim(self):
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(ns.main(["--lineage", os.path.join(self.raiz, "nao.md"), "HEAD"]), 2)
        self.assertEqual(self.roda("nao-existe..HEAD")[0], 2)

    def test_padroes_do_modelo(self):
        """Os itens que o modelo traz no LINEAGE compilam e pegam o que dizem."""
        cand = [os.path.join(AQUI, "..", "..", n) for n in ("LINEAGE.md", "LINEAGE.md.tmpl")]
        achados = [c for c in cand if os.path.isfile(c)]
        if not achados:
            self.skipTest("sem LINEAGE.md")
        with open(achados[0], encoding="utf-8") as f:
            padroes = ns.entradas(f.read())
        regs = [re.compile(p) for p in padroes]
        self.assertGreaterEqual(len(regs), 5)
        for amostra in ("x@example.org", "10.0.0.1", "172.20.1.1", "192.168.0.10", "123456789012"):
            self.assertTrue(any(r.search(amostra) for r in regs), amostra)
        for limpo in ("172.15.1.1", "8.8.8.8", "12345678901", "`<e-mail>`"):
            self.assertFalse(any(r.search(limpo) for r in regs), limpo)
        self.assertFalse(any(r.search(p) for r in regs for p in padroes))  # a própria lista sobe


class TestArvore(unittest.TestCase):
    """--arvore: a árvore inteira de um commit, com FORMATOS e um arquivo de nomes."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()  # apaga também os objetos do git, só leitura no Windows
        self.addCleanup(tmp.cleanup)
        self.raiz = tmp.name
        git(self.raiz, "init", "-q")

    def arvore(self, texto, *args, nome="a.md"):
        with open(os.path.join(self.raiz, nome), "w", encoding="utf-8") as f:
            f.write(texto)
        git(self.raiz, "add", "-A")
        git(self.raiz, "commit", "-q", "--allow-empty", "-m", "x")
        with contextlib.redirect_stdout(io.StringIO()) as out, contextlib.redirect_stderr(io.StringIO()) as err:
            rc = ns.main(["--repo", self.raiz, "--arvore", *args])
        return rc, out.getvalue() + err.getvalue()

    def rev(self):
        return subprocess.run(["git", "-C", self.raiz, "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()

    def nomes(self, texto):
        caminho = os.path.join(self.raiz, "..", os.path.basename(self.raiz) + "-nao-sobe.txt")
        self.addCleanup(os.remove, caminho)
        with open(caminho, "w", encoding="utf-8") as f:
            f.write(texto)
        return caminho

    def test_slack_id_so_com_digito(self):
        rc, out = self.arvore("canal C0ABCD12EF\n")  # nao-sobe: ok
        self.assertEqual((rc, out.splitlines()[0]), (1, "a.md:1: casa com slack-id"))
        self.assertEqual(self.arvore("CHANGELOG COPYRIGHT USERPROFILE WORKSPACES\n")[0], 0)

    def test_formatos(self):
        amostras = ("INFRA-4521", "conta 210987654321", "db.corp.internal", "printer.local.", "10.9.8.7", "172.31.0.5", "192.168.10.20")  # nao-sobe: ok
        rc, out = self.arvore("".join(f"{x}\n" for x in amostras))
        self.assertEqual(rc, 1)
        for n, nome in enumerate(("chave-jira", "conta-aws", "host-interno", "host-interno", "ipv4-privado", "ipv4-privado", "ipv4-privado"), 1):
            self.assertIn(f"a.md:{n}: casa com {nome}", out)
        for x in amostras:
            self.assertNotIn(x.split()[-1], out)  # nunca repete o que casou

    def test_permitidos_e_nome_de_arquivo(self):
        texto = "PROJ-123 ABC-42 SHA-256 UTF-8 123456789012 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 10.0.0.1\nCLAUDE.local.md settings.local.json 172.15.1.1 8.8.8.8\n"
        self.assertEqual(self.arvore(texto)[0], 0)

    def test_email(self):
        rc, out = self.arvore("fale com maria.souza@acme.com.br\n")  # nao-sobe: ok
        self.assertEqual((rc, out.splitlines()[0]), (1, "a.md:1: casa com e-mail"))
        self.assertNotIn("acme", out)
        texto = ("Co-Authored-By: Claude <noreply@anthropic.com>\nfulano@example.com git@example.com a@b.example.org\n"
                 "user.email=t@t.invalid x@host.test\nprintf '\\n@RTK.md' @CLAUDE.local.md\n"
                 "git@github.com:o/r.git git@ssh.bitbucket.org:o/r.git\ncommitter GitHub <noreply@github.com>\n")
        self.assertEqual(self.arvore(texto)[0], 0)
        self.assertEqual(self.arvore("maria.noreply@github.com\n")[0], 1)  # nao-sobe: ok

    def test_chave_aws_token_e_chave_privada(self):
        # Montadas na execução, para o arquivo não trazer um token inteiro (o scan deste repo e o do GitHub o barrariam).
        amostras = [("chave-aws", "AKIA" + "Q" * 16), ("chave-aws", "AROA" + "Z3" * 8 + "Q"),
                    ("token", "gh" + "p_" + "a1" * 18), ("token", "github" + "_pat_" + "B" * 30),
                    ("token", "xo" + "xb-" + "1234-abcdef"), ("token", "xa" + "pp-1-" + "A" * 12),
                    ("token", "AT" + "ATT" + "x" * 24), ("token", "gl" + "pat-" + "y" * 20),
                    ("token", "AI" + "za" + "c" * 35), ("token", "sk-" + "ant-" + "d" * 24),
                    ("chave-privada", "-----BEGIN OPENSSH " + "PRIVATE KEY-----")]
        rc, out = self.arvore("".join(f"x {v}\n" for _, v in amostras))
        self.assertEqual(rc, 1)
        for n, (nome, v) in enumerate(amostras, 1):
            self.assertIn(f"a.md:{n}: casa com {nome}", out)
            self.assertNotIn(v, out)
        # Colados num identificador ou depois de um escape de URL também; os prefixos novos.
        amostras = [("chave-aws", "KEY_" + "AKIA" + "Q" * 16), ("chave-aws", "x%3D" + "AKIA" + "Q" * 16),
                    ("token", "TOKEN_" + "gh" + "p_" + "a1" * 18), ("token", "xo" + "xe-1-" + "e" * 12),
                    ("token", "xo" + "xe." + "xo" + "xp-1-" + "e" * 12), ("token", "sk-" + "svcacct-" + "d" * 24),
                    ("token", "sk-" + "admin-" + "d" * 24), ("token", "sk-" + "a" * 20 + "T3Blbk" + "FJ" + "b" * 20),
                    ("chave-privada", "-----BEGIN PGP " + "PRIVATE KEY BLOCK-----")]
        rc, out = self.arvore("".join(f"x {v}\n" for _, v in amostras))
        self.assertEqual(rc, 1)
        for n, (nome, v) in enumerate(amostras, 1):
            self.assertIn(f"a.md:{n}: casa com {nome}", out)
        # Placeholder só de X passa; no meio de uma palavra maior, não é chave.
        self.assertEqual(self.arvore("AKIA" + "X" * 16 + " gh" + "p_" + "X" * 36 + " sk-" + "proj-" + "X" * 24 + " FOOAKIA" + "Q" * 16 + "\n")[0], 0)
        # O prefixo citado num texto e a chave de exemplo da AWS passam.
        self.assertEqual(self.arvore("o token ghp_ ou xoxb- ou ATATT; AKIA" + "IOSFODNN7EXAMPLE e AKIA sozinho\n")[0], 0)

    def test_excecoes(self):
        exc = self.nomes("# exceções\n\npessoas/* slack-id\nlivre.md ipv4-privado\n")
        with open(os.path.join(self.raiz, "livre.md"), "w", encoding="utf-8") as f:
            f.write("host 10.9.8.7\n")  # nao-sobe: ok
        os.makedirs(os.path.join(self.raiz, "pessoas"))
        rc, out = self.arvore("slack U0ABCD12EF\n", "--excecoes", exc, nome="pessoas/ana.md")  # nao-sobe: ok
        self.assertEqual(rc, 0, out)  # a pasta dispensa o slack-id, e livre.md dispensa todos
        rc, out = self.arvore("slack U0ABCD12EF 10.9.8.7\n", "--excecoes", exc, nome="pessoas/ana.md")  # nao-sobe: ok
        self.assertEqual((rc, out.splitlines()[0]), (1, "pessoas/ana.md:1: casa com ipv4-privado"))  # só o nome listado
        self.assertEqual(self.arvore("slack U0ABCD12EF\n", nome="pessoas/ana.md")[0], 1)  # sem --excecoes  # nao-sobe: ok
        self.assertEqual(self.arvore("x\n", "--excecoes", exc + "-falta")[0], 2)

    def test_excecao_larga_sai_2(self):
        # Antes, cada uma destas dava "Nada dos padrões" e saía 0 com uma conta AWS no arquivo.
        exc = self.nomes("")
        for linha in ("*", "**", "pessoas*", "* slack-id conta-aws", "** e-mail", "?* slack-id"):
            with open(exc, "w", encoding="utf-8") as f:
                f.write(linha + "\n")
            rc, out = self.arvore("conta 123456789012\n", "--excecoes", exc, nome="pessoas.json")  # nao-sobe: ok
            self.assertEqual(rc, 2, linha)
            self.assertIn(":1: ", out, linha)
        with open(exc, "w", encoding="utf-8") as f:
            f.write("pessoas* conta-aws\n")  # o glob estreito, com o nome, continua valendo
        self.assertEqual(self.arvore("x\n", "--excecoes", exc)[0], 0)

    def test_marca_pula_a_linha(self):
        self.assertEqual(self.arvore("host 10.9.8.7 de exemplo nao-sobe: ok\n")[0], 0)  # nao-sobe: ok
        self.assertEqual(self.arvore("nao-sobe: ok 10.9.8.7\n")[0], 1)  # nao-sobe: ok

    def test_marca_nao_libera_nome(self):
        f = self.nomes("Acme\n")
        rc, out = self.arvore("feito na Acme 10.9.8.7 nao-sobe: ok\n", "--padroes-arquivo", f)  # nao-sobe: ok
        self.assertEqual(rc, 1)
        self.assertIn(f"a.md:1: casa com {os.path.basename(f)}:1", out)
        self.assertNotIn("ipv4-privado", out)  # o formato, a marca dispensa
        lin = os.path.join(self.raiz, "..", os.path.basename(self.raiz) + "-LINEAGE.md")
        self.addCleanup(os.remove, lin)
        with open(lin, "w", encoding="utf-8") as g:
            g.write("- **Never promote:**\n  - `\\b10\\.\\d+\\.\\d+\\.\\d+\\b`\n")
        self.assertEqual(self.arvore("host 10.9.8.7 nao-sobe: ok\n", "--lineage", lin)[0], 0)  # o IP do LINEAGE é formato também; nao-sobe: ok

    def test_marca_nao_libera_nome_dentro_de_formato(self):
        f = self.nomes("acme\n")
        for linha in ("contato: ana@acme.com.br nao-sobe: ok", "host srv.acme.internal nao-sobe: ok"):  # nao-sobe: ok
            with self.subTest(linha):
                rc, out = self.arvore(linha + "\n", "--padroes-arquivo", f)
                self.assertEqual(rc, 1)
                self.assertEqual(out.splitlines()[0], f"a.md:1: casa com {os.path.basename(f)}:1")
        self.assertEqual(self.arvore("contato: ana@zeta.com.br nao-sobe: ok\n", "--padroes-arquivo", f)[0], 0)  # nao-sobe: ok

    @unittest.skipIf(os.name == "nt", "o Windows não aceita : no nome de arquivo")
    def test_marca_nao_vale_no_caminho(self):
        rc, out = self.arvore("limpo\n", nome="U01ABCDEF23 nao-sobe: ok")  # nao-sobe: ok
        self.assertEqual((rc, out.splitlines()[0]), (1, "U01ABCDEF23 nao-sobe: ok:0: casa com slack-id"))  # nao-sobe: ok

    def test_nome_escrito_de_outro_jeito(self):
        f = self.nomes("Acme\nS\u00eanior\n")
        for caso, texto in (("acento decomposto", "Se\u0302nior"), ("largura zero", "A\u200bc\u00adme"), ("largura cheia", "\uff21cme")):
            with self.subTest(caso):
                self.assertEqual(self.arvore(f"feito na {texto}\n", "--padroes-arquivo", f)[0], 1)

    def test_padrao_em_nfd(self):
        f = self.nomes("Jose\u0301\n")  # o acento decomposto, como o macOS grava
        self.assertEqual(self.arvore("feito por Jos\u00e9\n", "--padroes-arquivo", f)[0], 1)

    def test_arquivo_de_nomes(self):
        f = self.nomes("# nomes que não sobem\n\nAcme\\s?Corp\n")
        rc, out = self.arvore("feito na Acme Corp\n", "HEAD", "--padroes-arquivo", f)
        self.assertEqual(rc, 1)
        self.assertIn(f"a.md:1: casa com {os.path.basename(f)}:3", out)
        self.assertNotIn("Acme", out)  # nem o texto nem o padrão
        self.assertEqual(self.arvore("limpo\n", "--padroes-arquivo", f)[0], 0)  # sem REV: HEAD

    def lineage(self, pasta, itens):
        d = os.path.join(self.raiz + "-" + pasta)
        os.makedirs(d)
        self.addCleanup(shutil.rmtree, d)
        with open(os.path.join(d, "LINEAGE.md"), "w", encoding="utf-8") as f:
            f.write("# L\n\n- **Never promote:**\n" + "".join(f"  - `{i}` — x\n" for i in itens) + "\nfim\n")
        return os.path.join(d, "LINEAGE.md")

    def test_lineage_repetido_soma_os_itens(self):
        um, dois = self.lineage("um", [r"\bAcme\b", r"(?i)\bsquad\s+Zeta\b"]), self.lineage("dois", [r"\bAcme\b", r"Omega"])
        rc, out = self.arvore("Acme\nda squad zeta\nOmega\nlimpo\n", "--lineage", um, "--lineage", dois)
        self.assertEqual(rc, 1)
        base = os.path.basename(self.raiz)
        for esperado in (f"a.md:1: casa com {base}-um{os.sep}LINEAGE.md:4", f"a.md:1: casa com {base}-dois{os.sep}LINEAGE.md:4",
                         f"a.md:2: casa com {base}-um{os.sep}LINEAGE.md:5", f"a.md:3: casa com {base}-dois{os.sep}LINEAGE.md:5"):
            self.assertIn(esperado, out)
        self.assertNotIn("Acme", out)
        self.assertNotIn("Omega", out)

    def test_lineage_que_falta_ou_vazio_sai_2(self):
        vazio = self.lineage("vazio", [])
        for args in (["--lineage", os.path.join(self.raiz, "nao.md")], ["--lineage", vazio]):
            self.assertEqual(self.arvore("x\n", *args)[0], 2)
        ruim = self.lineage("ruim", ["(Segredo"])
        rc, out = self.arvore("x\n", "--lineage", ruim)
        self.assertEqual(rc, 2)
        self.assertNotIn("Segredo", out)

    def test_padroes_imprime_a_lista_sem_repetir(self):
        um, dois = self.lineage("um", [r"\bAcme\b", "Beta"]), self.lineage("dois", [r"\bAcme\b"])
        f = self.nomes("# c\nGama\nBeta\n")
        with contextlib.redirect_stdout(io.StringIO()) as out:
            rc = ns.main(["--lineage", um, "--lineage", dois, "--padroes-arquivo", f, "--padroes"])
        self.assertEqual((rc, out.getvalue()), (0, "\\bAcme\\b\nBeta\nGama\n"))
        with contextlib.redirect_stdout(io.StringIO()) as out, contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(ns.main(["--lineage", um, "--lineage", os.path.join(self.raiz, "nao.md"), "--padroes"]), 2)
        self.assertEqual(out.getvalue(), "")

    def test_padroes_ida_e_volta_com_cerquilha(self):
        """O que --padroes imprime, lido como arquivo de nomes, acha o mesmo."""
        um = self.lineage("um", ["#canal-acme", "Beta"])
        with contextlib.redirect_stdout(io.StringIO()) as out:
            self.assertEqual(ns.main(["--lineage", um, "--padroes"]), 0)
        f = self.nomes(out.getvalue())
        self.assertEqual([p for _, p in ns.padroes_do_arquivo(f)], ["\\#canal-acme", "Beta"])
        rc, saida = self.arvore("veja o #canal-acme\n", "--padroes-arquivo", f)
        self.assertEqual(rc, 1)
        self.assertIn(f"a.md:1: casa com {os.path.basename(f)}:1", saida)

    def test_metadados_do_commit_e_da_tag(self):
        f = self.nomes("Acme\n")
        def confere(*git_args, rev="HEAD"):
            git(self.raiz, *git_args)
            with contextlib.redirect_stdout(io.StringIO()) as out, contextlib.redirect_stderr(io.StringIO()):
                rc = ns.main(["--repo", self.raiz, "--padroes-arquivo", f, "--arvore", rev])
            return rc, out.getvalue()
        rc, out = confere("commit", "-q", "--allow-empty", "-m", "trabalho para a Acme")
        self.assertEqual(rc, 1)
        self.assertRegex(out, r"^\(commit [0-9a-f]{12}\):5: casa com ")  # tree, author, committer, linha em branco
        self.assertNotIn("Acme", out)
        subprocess.run(["git", "-C", self.raiz, "-c", "user.name=Fulano da Acme", "-c", "user.email=f@acme.com.br",  # nao-sobe: ok
                        "commit", "-q", "--allow-empty", "-m", "x"], check=True)
        rc, out = confere("status")
        self.assertEqual(rc, 1)
        self.assertIn("):3: casa com e-mail", out)  # author
        self.assertIn(f"):3: casa com {os.path.basename(f)}:1", out)
        self.assertIn("):4: casa com e-mail", out)  # committer
        self.assertEqual(confere("commit", "-q", "--allow-empty", "-m", "limpo")[0], 0)
        rc, out = confere("tag", "-a", "v9", "-m", "release da Acme", rev="v9")
        self.assertEqual(rc, 1)
        self.assertRegex(out, r"^\(tag [0-9a-f]{12}\):6: casa com ")

    @unittest.skipUnless(shutil.which("ssh-keygen"), "sem ssh-keygen para assinar a tag")
    def test_tag_assinada_embutida_no_merge(self):
        """O merge de uma tag assinada a embute no commit (mergetag), que a publica mesmo apagada."""
        f = self.nomes("Acme\n")
        self.arvore("limpo\n")
        chave = os.path.join(self.raiz, "..", os.path.basename(self.raiz) + "-k")
        self.addCleanup(os.remove, chave)
        self.addCleanup(os.remove, chave + ".pub")
        subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", chave], check=True, capture_output=True)
        git(self.raiz, "checkout", "-q", "-b", "lado")
        git(self.raiz, "commit", "-q", "--allow-empty", "-m", "lado")
        git(self.raiz, "-c", "gpg.format=ssh", "-c", f"user.signingkey={chave}", "tag", "-s", "v10", "-m", "release da Acme")
        git(self.raiz, "checkout", "-q", "-")
        git(self.raiz, "commit", "-q", "--allow-empty", "-m", "outro")
        git(self.raiz, "merge", "-q", "--no-ff", "-m", "merge", "v10")
        git(self.raiz, "tag", "-d", "v10")
        with contextlib.redirect_stdout(io.StringIO()) as out, contextlib.redirect_stderr(io.StringIO()):
            rc = ns.main(["--repo", self.raiz, "--padroes-arquivo", f, "--arvore"])
        self.assertEqual((rc, out.getvalue()), (1, f"(commit {self.rev()[:12]}):11: casa com {os.path.basename(f)}:1\n"))

    def test_dono_do_license_passa(self):
        f = self.nomes("Fulano\\s+Acme\n\\bAcme\\b\n")
        with open(os.path.join(self.raiz, "LICENSE"), "w") as g:
            g.write("MIT License\n\nCopyright (c) 2026 Fulano Acme\n")
        git(self.raiz, "add", "LICENSE")
        subprocess.run(["git", "-C", self.raiz, "-c", "user.name=Fulano Acme", "-c", "user.email=123+fulano@users.noreply.github.com",
                        "commit", "-q", "-m", "por Fulano Acme"], check=True)
        rc, out = self.arvore("o autor é Fulano Acme\n", "--padroes-arquivo", f, "--licenca", "HEAD~1")
        self.assertEqual(rc, 0, out)  # no LICENSE, no autor, no texto e na mensagem
        self.assertEqual(self.arvore("só Acme\n", "--padroes-arquivo", f, "--licenca", "HEAD~1")[0], 1)  # o sobrenome sozinho, não
        self.assertEqual(self.arvore("o autor é Fulano Acme\n", "--padroes-arquivo", f)[0], 1)  # sem --licenca, nada passa

    def test_license_do_commit_conferido_nao_conta(self):
        """O titular vem da rev fixa: um commit que troca o LICENSE não libera o nome que pôs nele."""
        f = self.nomes("Acme\n")
        self.arvore("MIT License\n\nCopyright (c) 2026 Zeta\n", nome="LICENSE")
        base = subprocess.run(["git", "-C", self.raiz, "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
        with open(os.path.join(self.raiz, "LICENSE"), "w") as g:
            g.write("MIT License\n\nCopyright (c) 2026 Acme\n")
        self.assertEqual(self.arvore("por Acme\n", "--padroes-arquivo", f, "--licenca", base)[0], 1)
        self.assertEqual(self.arvore("por Acme\n", "--padroes-arquivo", f, "--licenca", "nao-existe")[0], 2)

    def test_caminho_do_arquivo_conta(self):
        f = self.nomes("Acme\n")
        rc, out = self.arvore("limpo\n", "--padroes-arquivo", f, nome="Acme.md")
        self.assertEqual((rc, out.splitlines()[0]), (1, f"Acme.md:0: casa com {os.path.basename(f)}:1"))

    def test_slack_t_e_b_e_cve(self):
        rc, out = self.arvore("time T01ABCDEF2\nbot B0123ABCDE\n")  # nao-sobe: ok
        self.assertEqual(rc, 1)
        self.assertIn("a.md:1: casa com slack-id", out)
        self.assertIn("a.md:2: casa com slack-id", out)
        self.assertEqual(self.arvore("CVE-2024-1234 RFC-1918 ISO-8601 AES-256 TLS-1 HTTP-2\n")[0], 0)

    def test_cr_solto_nao_quebra(self):
        rc, out = self.arvore("a\rU01ABCDEF23\n")  # nao-sobe: ok
        self.assertEqual((rc, out.splitlines()[0]), (1, "a.md:1: casa com slack-id"))

    @unittest.skipIf(os.name == "nt", "o Windows não aceita quebra de linha no nome de arquivo")
    def test_caminho_com_quebra_de_linha_e_lido(self):
        rc, out = self.arvore("host 10.9.8.7\n", nome="x\ny.md")  # nao-sobe: ok
        self.assertEqual(rc, 1)
        self.assertTrue(out.startswith("x\ny.md:1: casa com ipv4-privado\n"), out)

    def test_todo_blob_e_texto(self):
        f = self.nomes("\\bAcme\\b\n")
        frase = "feito na Acme\n"
        casos = {"binary": (frase.encode(), "b.md binary\n", None), "-diff": (frase.encode(), "b.md -diff\n", None),
                 "info/attributes": (frase.encode(), None, "*.md binary\n"), "NUL": (b"x\0" + frase.encode(), None, None),
                 "NUL colado": (b"x\0Acme\n", None, None),
                 "UTF-16 com BOM": (frase.encode("utf-16"), None, None), "UTF-16 sem BOM": (frase.encode("utf-16-le"), None, None)}
        for caso, (conteudo, atributos, info) in casos.items():
            with self.subTest(caso):
                for nome, dado in ((".gitattributes", atributos), (os.path.join(".git", "info", "attributes"), info), ("b.md", conteudo)):
                    caminho = os.path.join(self.raiz, nome)
                    if dado is None:
                        if os.path.exists(caminho):
                            os.remove(caminho)
                        continue
                    os.makedirs(os.path.dirname(caminho), exist_ok=True)
                    with open(caminho, "wb") as g:
                        g.write(dado if isinstance(dado, bytes) else dado.encode())
                rc, out = self.arvore("limpo\n", "--padroes-arquivo", f)
                self.assertEqual(rc, 1)
                self.assertIn(f"b.md:1: casa com {os.path.basename(f)}:1", out)

    def test_cada_leitura_do_blob(self):
        """Latin-1 e cp1252, NUL que cola ou separa, e UTF-16 com e sem BOM, com letra fora do ASCII."""
        f = self.nomes("\\bJos\u00e9\\b\n\\bAcme\\b\nAcme\u0142\n")
        casos = {"Latin-1": (b"feito por Jos\xe9\n", 1), "cp1252": (b"\x93Jos\xe9\x94 \x80\n", 1),
                 "NUL que separa": (b"ab\0\0\0\0Acme\0\0\0\0cd\0\0\0\0\0\0", 2),
                 "UTF-16 com BOM": ("feito na Acme\u0142\n".encode("utf-16"), 3),
                 "UTF-16 sem BOM": ("feito por Jos\u00e9\n".encode("utf-16-le"), 1)}
        for caso, (dado, item) in casos.items():
            with self.subTest(caso):
                with open(os.path.join(self.raiz, "b.md"), "wb") as g:
                    g.write(dado)
                rc, out = self.arvore("limpo\n", "--padroes-arquivo", f)
                self.assertEqual(rc, 1)
                self.assertIn(f"b.md:1: casa com {os.path.basename(f)}:{item}", out)

    def test_mensagem_em_iso_8859_1(self):
        f = self.nomes("\\bJos\u00e9\\b\n")
        msg = os.path.join(self.raiz, "..", os.path.basename(self.raiz) + "-msg")
        self.addCleanup(os.remove, msg)
        with open(msg, "wb") as g:
            g.write(b"feito por Jos\xe9\n")
        git(self.raiz, "-c", "i18n.commitEncoding=ISO-8859-1", "commit", "-q", "--allow-empty", "-F", msg)
        with contextlib.redirect_stdout(io.StringIO()) as out, contextlib.redirect_stderr(io.StringIO()):
            rc = ns.main(["--repo", self.raiz, "--padroes-arquivo", f, "--arvore"])
        self.assertEqual(rc, 1)
        self.assertRegex(out.getvalue(), r"^\(commit [0-9a-f]{12}\):\d+: casa com ")

    def test_replace_nao_esconde_o_blob(self):
        f = self.nomes("Acme\n")
        self.arvore("feito na Acme\n")
        rev = lambda *a: subprocess.run(["git", "-C", self.raiz, *a], capture_output=True, text=True, check=True).stdout.strip()
        limpo = subprocess.run(["git", "-C", self.raiz, "hash-object", "-w", "--stdin"], input="limpo\n",
                               capture_output=True, text=True, check=True).stdout.strip()
        git(self.raiz, "replace", rev("rev-parse", "HEAD:a.md"), limpo)
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(ns.main(["--repo", self.raiz, "--padroes-arquivo", f, "--arvore"]), 1)

    @unittest.skipIf(os.name == "nt", "link simbólico pede privilégio no Windows")
    def test_alvo_de_link_simbolico(self):
        f = self.nomes("Acme\n")
        os.symlink("Acme-interno", os.path.join(self.raiz, "link"))
        rc, out = self.arvore("limpo\n", "--padroes-arquivo", f)
        self.assertEqual(rc, 1)
        self.assertIn(f"link:1: casa com {os.path.basename(f)}:1", out)

    def test_varios_commits(self):
        self.arvore("host 10.9.8.7\n")  # nao-sobe: ok
        rc, out = self.arvore("limpo\n")
        self.assertEqual(rc, 0)  # a ponta está limpa
        rev = subprocess.run(["git", "-C", self.raiz, "rev-list", "HEAD"], capture_output=True, text=True).stdout
        with contextlib.redirect_stdout(io.StringIO()) as out, contextlib.redirect_stderr(io.StringIO()), \
                unittest.mock.patch("sys.stdin", io.StringIO(rev)):
            rc = ns.main(["--repo", self.raiz, "--arvore", "-"])
        self.assertEqual(rc, 1)  # o commit do meio, não
        self.assertRegex(out.getvalue(), r"^[0-9a-f]{12} a\.md:1: casa com ipv4-privado$")
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(ns.main(["--repo", self.raiz, "--arvore", "HEAD~1", "HEAD"]), 1)

    def test_nome_de_branch_e_tag(self):
        f = self.nomes("Acme\n")
        rc, out = self.arvore("limpo\n", "--padroes-arquivo", f, "--ref", "refs/heads/main", "--ref", "refs/tags/Acme-v1")
        self.assertEqual((rc, out.splitlines()[0]), (1, f"(ref):2: casa com {os.path.basename(f)}:1"))

    def test_erros(self):
        f = self.nomes("ok\n(sem fechar\n")
        rc, out = self.arvore("x\n", "--padroes-arquivo", f)
        self.assertEqual(rc, 2)
        self.assertIn(":2:", out)
        self.assertNotIn("sem fechar", out)
        self.assertEqual(self.arvore("x\n", "nao-existe")[0], 2)
        self.assertEqual(self.arvore("x\n", "--padroes-arquivo", os.path.join(self.raiz, "nao.txt"))[0], 2)


if __name__ == "__main__":
    unittest.main()
