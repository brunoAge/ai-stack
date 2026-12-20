import contextlib, io, os, shutil, tempfile, unittest
import obrigatorias as ob

# Trecho do copier.yml de um Template repo, como vem do ai-stack.
COPIER = """_templates_suffix: .tmpl
_exclude:
  - ".git"
  - "copier.yml"
  - "{% if 'kiro' in drop %}bootstrap/kiro{% endif %}"
  - "{% if 'personal-rules' in drop %}bootstrap/cursor/rules/horarios.mdc{% endif %}"

project_name:
  type: str
"""


class Test(unittest.TestCase):
    def test_colisao(self):
        lista, erros = ob.colisoes("required cursor/rules/horarios.mdc  # da org\noptional cursor/skills/x\n", COPIER)
        self.assertEqual(lista, [("bootstrap/cursor/rules/horarios.mdc", "bootstrap/cursor/rules/horarios.mdc")])
        self.assertEqual(erros, [])

    def test_pasta_e_parte(self):
        """Excluir a pasta tira a peça dentro dela; nome parecido não conta."""
        self.assertEqual(len(ob.colisoes("required kiro/agents/a.md\n", COPIER)[0]), 1)
        self.assertEqual(ob.colisoes("required kiro2/a\nrequired cursor/rules/horarios.mdc.bak\n", COPIER)[0], [])

    def test_opcional_e_linha_ruim(self):
        lista, erros = ob.colisoes("optional cursor/rules/horarios.mdc\nrequird x\n", COPIER)
        self.assertEqual(lista, [])
        self.assertEqual(len(erros), 1)

    def test_main(self):
        raiz = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, raiz)
        with open(os.path.join(raiz, "copier.yml"), "w", encoding="utf-8") as f:
            f.write(COPIER)
        roda = lambda: ob.main(["--repo", raiz])
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(roda(), 0)  # sem org-layer.txt
            os.makedirs(os.path.join(raiz, "bootstrap"))
            with open(os.path.join(raiz, "bootstrap", "org-layer.txt"), "w", encoding="utf-8") as f:
                f.write("required cursor/skills/org")  # sem quebra de linha no fim
            self.assertEqual(roda(), 0)
            with open(os.path.join(raiz, "bootstrap", "org-layer.txt"), "a", encoding="utf-8") as f:
                f.write("\nrequired cursor/rules/horarios.mdc\n")
            self.assertEqual(roda(), 1)
            os.remove(os.path.join(raiz, "copier.yml"))
            self.assertEqual(roda(), 0)  # Docs repo: org-layer.txt herdado, sem copier.yml


if __name__ == "__main__":
    unittest.main()
