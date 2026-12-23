import contextlib, io, os, shutil, tempfile, unittest
import obrigatorias as ob

# Trecho do copier.yml de um Template repo, como vem do ai-stack.
COPIER = """_templates_suffix: .tmpl
_exclude:
  - ".git"
  - "copier.yml"
  - "{% if 'kiro' in drop %}bootstrap/kiro{% endif %}"
  - "{% if 'personal-rules' in drop %}bootstrap/shared/rules/horarios.md{% endif %}"

project_name:
  type: str
"""


class Test(unittest.TestCase):
    def test_colisao(self):
        lista, erros = ob.colisoes("required shared/rules/horarios.md  # da org\noptional shared/skills/x\n", COPIER)
        self.assertEqual(lista, [("bootstrap/shared/rules/horarios.md", "bootstrap/shared/rules/horarios.md")])
        self.assertEqual(erros, [])

    def test_pasta_e_parte(self):
        """Excluir a pasta tira a peça dentro dela; nome parecido não conta."""
        self.assertEqual(len(ob.colisoes("required kiro/agents/a.md\n", COPIER)[0]), 1)
        self.assertEqual(ob.colisoes("required kiro2/a\nrequired shared/rules/horarios.md.bak\n", COPIER)[0], [])

    def test_opcional_e_linha_ruim(self):
        lista, erros = ob.colisoes("optional shared/rules/horarios.md\nrequird x\n", COPIER)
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
                f.write("required shared/skills/org")  # sem quebra de linha no fim
            self.assertEqual(roda(), 0)
            with open(os.path.join(raiz, "bootstrap", "org-layer.txt"), "a", encoding="utf-8") as f:
                f.write("\nrequired shared/rules/horarios.md\n")
            self.assertEqual(roda(), 1)
            os.remove(os.path.join(raiz, "copier.yml"))
            self.assertEqual(roda(), 0)  # Docs repo: org-layer.txt herdado, sem copier.yml


if __name__ == "__main__":
    unittest.main()
