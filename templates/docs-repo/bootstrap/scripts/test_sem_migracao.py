import contextlib, io, os, subprocess, tempfile, unittest
import sem_migracao as sm

MIGRA = "_migrations:\n  - version: v1.1.0\n    command: [python3, -c, \"import os; os.replace('patterns/a.md', 'patterns/b.md')\"]\n"


def git(raiz, *args):
    subprocess.run(["git", "-C", raiz, "-c", "user.name=t", "-c", "user.email=t@t.invalid", *args], check=True, capture_output=True)


def grava(raiz, caminho, texto):
    p = os.path.join(raiz, caminho)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w", encoding="utf-8") as f:
        f.write(texto)


class Test(unittest.TestCase):
    """Um repo como o ai-stack: o modelo em t/, a stack na raiz, ligada por symlink."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()  # apaga também os objetos do git, só leitura no Windows
        self.addCleanup(tmp.cleanup)
        self.raiz = tmp.name
        git(self.raiz, "init", "-q")
        grava(self.raiz, "copier.yml", "_subdirectory: t\n_templates_suffix: .jinja\n_migrations: []\nname: {type: str}\n")
        grava(self.raiz, "t/copier.yml", "_templates_suffix: .tmpl\n_migrations: []\n")
        grava(self.raiz, "t/patterns/a.md", "a\n")
        grava(self.raiz, "t/LINEAGE.md.jinja", "l\n")
        grava(self.raiz, "cursor/rules/r.mdc", "r\n")
        grava(self.raiz, "README.md", "fora do modelo\n")
        os.makedirs(os.path.join(self.raiz, "t", "bootstrap"))
        try:
            os.symlink("../../cursor", os.path.join(self.raiz, "t", "bootstrap", "cursor"), target_is_directory=True)
        except OSError:
            self.skipTest("sem permissão para symlink (Windows sem Modo de Desenvolvedor)")
        git(self.raiz, "add", "-A")
        git(self.raiz, "commit", "-qm", "1")
        git(self.raiz, "tag", "v1.0.0")

    def roda(self):
        with contextlib.redirect_stdout(io.StringIO()) as out, contextlib.redirect_stderr(io.StringIO()):
            rc = sm.main(["--repo", self.raiz])
        return rc, out.getvalue()

    def test_rename_sem_e_com_migracao(self):
        git(self.raiz, "mv", "t/patterns/a.md", "t/patterns/b.md")
        git(self.raiz, "commit", "-qm", "mv")
        rc, out = self.roda()
        self.assertEqual(rc, 1)
        self.assertIn("patterns/a.md (de t/patterns/a.md)", out)
        self.assertEqual(out.count("\n"), 2)  # falta nos dois copier.yml
        grava(self.raiz, "copier.yml", "_subdirectory: t\n" + MIGRA + "name: {type: str}\n")
        self.assertEqual(self.roda()[0], 1)  # só a raiz: o Template repo ainda não teria a migração
        grava(self.raiz, "t/copier.yml", "_templates_suffix: .tmpl\n" + MIGRA)
        self.assertEqual(self.roda()[0], 0)

    def test_ate_a_arvore_do_indice(self):
        git(self.raiz, "mv", "t/patterns/a.md", "t/patterns/b.md")  # só no índice, sem commit
        arvore = subprocess.run(["git", "-C", self.raiz, "write-tree"], capture_output=True, text=True, check=True).stdout.strip()
        self.assertEqual(self.roda()[0], 0)  # o HEAD ainda tem a.md
        with contextlib.redirect_stdout(io.StringIO()) as out, contextlib.redirect_stderr(io.StringIO()):
            rc = sm.main(["--repo", self.raiz, "--ate", arvore])
        self.assertEqual(rc, 1)
        self.assertIn("patterns/a.md (de t/patterns/a.md)", out.getvalue())

    def test_pelo_symlink_e_sufixo(self):
        git(self.raiz, "rm", "-q", "cursor/rules/r.mdc", "t/LINEAGE.md.jinja", "README.md")
        git(self.raiz, "commit", "-qm", "rm")
        rc, out = self.roda()
        self.assertEqual(rc, 1)
        self.assertIn("bootstrap/cursor/rules/r.mdc", out)
        self.assertIn("LINEAGE.md (de t/LINEAGE.md.jinja)", out)
        self.assertNotIn("README.md", out)  # fora do modelo

    def test_alvo_do_symlink_muda_de_pasta(self):
        """O alvo do symlink que muda de pasta, com o symlink junto, chega ao filho no mesmo caminho: não pede migração."""
        link = os.path.join(self.raiz, "t", "bootstrap", "cursor")
        os.makedirs(os.path.join(self.raiz, "bootstrap"))
        git(self.raiz, "mv", "cursor", "bootstrap/cursor")
        os.remove(link)
        os.symlink("../../bootstrap/cursor", link, target_is_directory=True)
        git(self.raiz, "add", "-A")
        git(self.raiz, "commit", "-qm", "mv")
        self.assertEqual(self.roda()[0], 0)
        git(self.raiz, "mv", "bootstrap/cursor/rules/r.mdc", "bootstrap/cursor/rules/s.mdc")
        git(self.raiz, "commit", "-qm", "mv 2")
        self.assertIn("bootstrap/cursor/rules/r.mdc (de cursor/rules/r.mdc)", self.roda()[1])

    def test_virar_jinja_nao_some(self):
        """`a.md` que vira `a.md.jinja` chega ao filho no mesmo caminho: não pede migração."""
        git(self.raiz, "mv", "t/patterns/a.md", "t/patterns/a.md.jinja")
        git(self.raiz, "commit", "-qm", "jinja")
        self.assertEqual(self.roda()[0], 0)

    def test_sem_tag_e_sem_mudanca(self):
        self.assertEqual(self.roda()[0], 0)
        git(self.raiz, "tag", "-d", "v1.0.0")
        self.assertEqual(self.roda()[0], 0)

    def test_caminho_parecido_nao_vale(self):
        """`x/patterns/a.md` na migração não cobre `patterns/a.md`."""
        self.assertFalse(sm.re.search(r"(?<![\w./-])" + sm.re.escape("patterns/a.md") + r"(?![\w./-])", "'x/patterns/a.md'"))
        self.assertIsNone(sm.destino("README.md", "t", {}, ".jinja"))
        self.assertEqual(sm.destino("p/x.md", "", {}, ".tmpl"), "p/x.md")
        self.assertEqual(sm.destino("LINEAGE.md.tmpl", "", {}, ".tmpl"), "LINEAGE.md")
        self.assertIsNone(sm.destino("CHANGELOG.md", "", {}, ".tmpl"))


class Exclude(unittest.TestCase):
    """Um Template repo sem subpasta: o que está no _exclude não pede migração."""

    def test_caminho_no_exclude_nao_pede_migracao(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        raiz = tmp.name
        git(raiz, "init", "-q")
        grava(raiz, "copier.yml", '_exclude:\n  - ".git"\n  - "pessoas"\n  - "{% if x %}patterns/c.md{% endif %}"\n_migrations: []\n')
        for c in ("pessoas/fulano.md", "patterns/b.md", "patterns/c.md"):
            grava(raiz, c, "x\n")
        git(raiz, "add", "-A")
        git(raiz, "commit", "-qm", "1")
        git(raiz, "tag", "v1.0.0")
        git(raiz, "rm", "-q", "pessoas/fulano.md", "patterns/b.md", "patterns/c.md")
        git(raiz, "commit", "-qm", "rm")
        with contextlib.redirect_stdout(io.StringIO()) as out, contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(sm.main(["--repo", raiz]), 1)
        self.assertNotIn("pessoas/fulano.md", out.getvalue())
        self.assertIn("patterns/b.md", out.getvalue())
        self.assertIn("patterns/c.md", out.getvalue())  # excluído só com Jinja: ainda chega a algum filho


if __name__ == "__main__":
    unittest.main()
