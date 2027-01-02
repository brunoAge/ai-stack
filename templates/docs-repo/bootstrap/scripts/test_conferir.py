import contextlib, io, os, shutil, subprocess, sys, tempfile, time, unittest
import conferir

OK = "import sys; sys.exit(0)\n"
TESTE_OK = "import unittest\nclass T(unittest.TestCase):\n    def test_ok(self):\n        pass\n"


def grava(raiz, caminho, texto):
    p = os.path.join(raiz, caminho)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w", encoding="utf-8") as f:
        f.write(texto)


class Test(unittest.TestCase):
    """Um repo de mentira, com scripts que só saem 0 ou 1: confere o que roda e quando, não os scripts de verdade."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()  # apaga também os objetos do git, só leitura no Windows
        self.addCleanup(tmp.cleanup)
        self.raiz = tmp.name
        grava(self.raiz, "LINEAGE.md", "# Linhagem\n\n- **Kind:** Docs repo\n")
        grava(self.raiz, "bootstrap/scripts/indices.py", OK)
        grava(self.raiz, "bootstrap/scripts/test_a.py", TESTE_OK)

    def roda(self, *args):
        with contextlib.redirect_stderr(io.StringIO()) as err:
            rc = conferir.main(["--raiz", self.raiz, *args])
        return rc, err.getvalue()

    def nomes(self, k):
        return [n for n, _ in conferir.checagens(self.raiz, k)]

    def test_kind(self):
        self.assertEqual(conferir.kind(self.raiz), "docs")
        grava(self.raiz, "LINEAGE.md", "- **Kind:** Template repo\n")
        self.assertEqual(conferir.kind(self.raiz), "template")
        os.remove(os.path.join(self.raiz, "LINEAGE.md"))
        self.assertIsNone(conferir.kind(self.raiz))

    def test_ok_e_falha_nomeada(self):
        self.assertEqual(self.roda()[0], 0)
        grava(self.raiz, "bootstrap/scripts/indices.py", "import sys; print('Índice desatualizado'); sys.exit(1)\n")
        rc, err = self.roda()
        self.assertEqual(rc, 1)
        self.assertIn("indices.py --check: falhou", err)
        self.assertIn("Índice desatualizado", err)

    def test_testes_das_skills_e_selftest(self):
        grava(self.raiz, "bootstrap/shared/skills/x/scripts/test_x.py", TESTE_OK.replace("pass", "self.fail('quebrou')"))
        grava(self.raiz, "bootstrap/claude-code/hooks/h.py", 'import sys\nsys.exit(0 if sys.argv[1:] == ["--selftest"] else 2)\n')
        grava(self.raiz, "bootstrap/claude-code/hooks/sem.py", "print('sem selftest')\n")
        self.assertEqual(self.nomes("docs"), ["indices.py --check", "testes de bootstrap/scripts/test_a.py",
                                              "testes de bootstrap/shared/skills/x/scripts", "bootstrap/claude-code/hooks/h.py --selftest"])
        rc, err = self.roda()
        self.assertEqual(rc, 1)
        self.assertIn("testes de bootstrap/shared/skills/x/scripts: falhou", err)

    def test_scripts_do_template_so_no_template(self):
        for s in ("sem_migracao.py", "obrigatorias.py", "diretorio.py"):
            grava(self.raiz, f"bootstrap/scripts/{s}", OK)
        self.assertEqual(self.nomes("docs"), ["indices.py --check", "testes de bootstrap/scripts/test_a.py"])
        self.assertEqual(self.nomes("template")[-3:], ["diretorio.py --check", "sem_migracao.py", "obrigatorias.py"])
        cmd = dict(conferir.checagens(self.raiz, "template", "abc123"))["sem_migracao.py"]
        self.assertEqual(cmd[-2:], ["--ate", "abc123"])

    def test_skill_so_de_asserts(self):
        grava(self.raiz, "bootstrap/shared/skills/y/test_y.py", "assert 1 + 1 == 2\n")
        self.assertEqual(self.roda()[0], 0)
        grava(self.raiz, "bootstrap/shared/skills/y/test_y.py", "assert 1 + 1 == 300  # outro tamanho: o .pyc do mesmo segundo e tamanho seria reusado\n")
        self.assertEqual(self.roda()[0], 1)

    def test_org_layer_required(self):
        grava(self.raiz, "bootstrap/org-layer.txt", "# comentário\nrequired shared/rules/a.md\noptional shared/rules/b.md\nrequired shared/skills/s  # obrigatória\n")
        grava(self.raiz, "bootstrap/shared/skills/s/SKILL.md", "s\n")
        self.assertEqual(conferir.obrigatorias_faltando(self.raiz), ["shared/rules/a.md"])
        rc, err = self.roda()
        self.assertEqual(rc, 1)
        self.assertIn("shared/rules/a.md", err)

    def test_pares_do_template(self):
        se = "{% if kind is defined and kind == 'template' %}"
        grava(self.raiz, "LINEAGE.md", "- **Kind:** Template repo\n")
        grava(self.raiz, "LINEAGE.md.tmpl", "- **Kind:** Docs repo\n")  # de cada repo: não se compara
        tmpl = ("{#- comentário\ndo modelo -#}\n" + se + "# Modelo `{{ nome }}`\n\nSó do modelo.\n{% else %}# Time {{ time }}\n{% endif %}\n"
                "Shell {{ shell }}{% if shell != 'zsh' %}: troque a marca{% endif %}. (a+b)\n"
                "<!-- GERADO_INI: x -->\n(nenhum)\n<!-- GERADO_FIM -->\n")
        md = ("# Modelo `docs-x`\n\nSó do modelo.\n\nShell `<shell>`: troque a marca. (a+b)\n"
              "<!-- GERADO_INI: x -->\n- um\n- dois\n<!-- GERADO_FIM -->\n")
        grava(self.raiz, "patterns/a.md.tmpl", tmpl)
        grava(self.raiz, "patterns/a.md", md)
        grava(self.raiz, "patterns/so-tmpl.md.tmpl", "x\n")
        self.assertEqual(conferir.pares_divergentes(self.raiz), [])
        self.assertEqual(self.roda()[0], 0)
        grava(self.raiz, "patterns/a.md", md.replace("(a+b)", "(a+b) e mais"))  # editado só no .md
        rc, err = self.roda()
        self.assertEqual(rc, 1)
        self.assertIn("patterns/a.md:5: Shell", err)
        grava(self.raiz, "patterns/a.md", md)
        grava(self.raiz, "patterns/a.md.tmpl", tmpl + "\nUma linha só no .tmpl.\n")
        self.assertIn("patterns/a.md:", "".join(conferir.pares_divergentes(self.raiz)))
        grava(self.raiz, "LINEAGE.md", "- **Kind:** Docs repo\n")  # um Docs repo não tem .tmpl a comparar
        self.assertEqual(self.roda()[0], 0)

    def test_hook_le_o_indice_sem_vazar_o_git(self):
        if not shutil.which("git"):
            self.skipTest("sem git")
        # Um teste que roda git veria o GIT_INDEX_FILE do hook e gravaria no índice do commit: o conferir o tira.
        grava(self.raiz, "bootstrap/scripts/test_a.py", TESTE_OK.replace("pass", "import os; self.assertNotIn('GIT_INDEX_FILE', os.environ)"))
        subprocess.run(["git", "-C", self.raiz, "init", "-q"], check=True)
        subprocess.run(["git", "-C", self.raiz, "add", "-A"], check=True)
        indice = os.path.join(self.raiz, ".git", "index")
        os.environ["GIT_INDEX_FILE"] = indice
        self.addCleanup(os.environ.pop, "GIT_INDEX_FILE", None)
        self.assertTrue(conferir.arvore_do_indice(self.raiz))
        self.assertEqual(self.roda("--hook")[0], 0)


    def test_so_os_testes_ficam_sem_o_gitconfig_da_pessoa(self):
        grava(self.raiz, "bootstrap/scripts/test_a.py", TESTE_OK.replace("pass", "import os; self.assertEqual(os.environ.get('GIT_CONFIG_GLOBAL'), os.devnull)"))
        grava(self.raiz, "bootstrap/scripts/indices.py", "import os, sys; sys.exit('GIT_CONFIG_GLOBAL' in os.environ)\n")
        rc, err = self.roda()
        self.assertEqual(rc, 0, err)

    def _repo_com_indice(self):
        if not shutil.which("git"):
            self.skipTest("sem git")
        # Um indices.py que só passa quando o arquivo `marca` diz ok: o resultado mostra qual cópia foi lida.
        grava(self.raiz, "bootstrap/scripts/indices.py", "import sys; sys.exit(0 if open('marca').read() == 'ok' else 1)\n")
        subprocess.run(["git", "-C", self.raiz, "init", "-q"], check=True)

    def test_hook_confere_o_indice_e_nao_a_pasta(self):
        self._repo_com_indice()
        grava(self.raiz, "marca", "ruim")
        subprocess.run(["git", "-C", self.raiz, "add", "-A"], check=True)
        grava(self.raiz, "marca", "ok")  # consertado só na pasta, sem git add: o commit levaria o ruim
        self.assertEqual(self.roda()[0], 0)
        rc, err = self.roda("--hook")
        self.assertEqual(rc, 1)
        self.assertIn("indices.py --check: falhou", err)
        grava(self.raiz, "marca", "ruim")
        subprocess.run(["git", "-C", self.raiz, "add", "-A"], check=True)
        grava(self.raiz, "marca", "ok")
        subprocess.run(["git", "-C", self.raiz, "add", "marca"], check=True)
        grava(self.raiz, "marca", "ruim")  # e o contrário: o índice certo passa, com a pasta errada
        self.assertEqual(self.roda("--hook")[0], 0)

    def test_hook_barra_marcador_de_conflito(self):
        self._repo_com_indice()
        grava(self.raiz, "marca", "ok")
        grava(self.raiz, "velho.md", "Um Runbook que mostra a mescla:\n<<<<<<< HEAD\n")
        git = ["git", "-C", self.raiz, "-c", "user.name=t", "-c", "user.email=t@t.invalid"]
        subprocess.run([*git, "add", "-A"], check=True)
        self.assertEqual(self.roda("--hook")[0], 1)  # sem HEAD (primeiro commit), o arquivo inteiro é acrescentado
        subprocess.run([*git, "commit", "-qm", "1", "--no-verify"], check=True)
        grava(self.raiz, "velho.md", "Um Runbook que mostra a mescla:\n<<<<<<< HEAD\nmais uma linha\n")
        grava(self.raiz, "README.md", "# T\n\n<<<<<<< before updating\nnosso\n=======\ndo pai\n>>>>>>> after updating\n")
        grava(self.raiz, "titulo.md", "Título\n========\n\n<<<<<<<sem espaço\n")  # sublinhado de 8 e marcador colado passam
        subprocess.run([*git, "add", "-A"], check=True)
        rc, err = self.roda("--hook")
        self.assertEqual(rc, 1)
        self.assertIn("README.md:3: <<<<<<< before updating", err)
        self.assertIn("README.md:5: =======", err)
        self.assertIn("README.md:7: >>>>>>> after updating", err)
        self.assertNotIn("velho.md", err)  # o marcador antigo não é deste commit
        self.assertNotIn("titulo.md", err)
        grava(self.raiz, "README.md", "# T\n\nnosso\n")
        subprocess.run([*git, "add", "-A"], check=True)
        self.assertEqual(self.roda("--hook")[0], 0)
        self.assertEqual(self.roda()[0], 0)

    def test_checagem_presa_para_no_prazo(self):
        grava(self.raiz, "bootstrap/scripts/test_preso.py", "import time\ntime.sleep(30)\n")
        velho, conferir.TEMPO = conferir.TEMPO, 1
        self.addCleanup(setattr, conferir, "TEMPO", velho)
        t0 = time.monotonic()
        rc, err = self.roda()
        self.assertLess(time.monotonic() - t0, 10)
        self.assertEqual(rc, 1)
        self.assertIn("passou de 1 s", err)


if __name__ == "__main__":
    unittest.main()
