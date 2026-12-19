import contextlib, io, os, re, shutil, subprocess, tempfile, unittest
import nao_sobe as ns

AQUI = os.path.dirname(os.path.abspath(__file__))
LINEAGE = "# L\n\n- **Copied from:** —\n- **Never promote:**\n  - `\\b10\\.\\d{1,3}\\.\\d{1,3}\\.\\d{1,3}\\b` — IP\n  - `\\b\\d{12}\\b` — conta\n\nTexto `fora` da lista.\n"


def git(raiz, *args):
    subprocess.run(["git", "-C", raiz, "-c", "user.name=t", "-c", "user.email=t@t.invalid", *args], check=True, capture_output=True)


class Test(unittest.TestCase):
    def setUp(self):
        self.raiz = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.raiz)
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
        for amostra in ("x@y.com", "10.0.0.1", "172.20.1.1", "192.168.0.10", "123456789012"):
            self.assertTrue(any(r.search(amostra) for r in regs), amostra)
        for limpo in ("172.15.1.1", "8.8.8.8", "12345678901", "`<e-mail>`"):
            self.assertFalse(any(r.search(limpo) for r in regs), limpo)
        self.assertFalse(any(r.search(p) for r in regs for p in padroes))  # a própria lista sobe


if __name__ == "__main__":
    unittest.main()
