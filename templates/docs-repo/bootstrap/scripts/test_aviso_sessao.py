import contextlib, io, json, os, shutil, subprocess, tempfile, time, unittest
import aviso_sessao as av


def git(raiz, *args):
    subprocess.run(["git", "-C", raiz, "-c", "user.name=t", "-c", "user.email=t@t.invalid", *args], check=True, capture_output=True)


@unittest.skipUnless(shutil.which("git"), "sem git")
class Test(unittest.TestCase):
    """Parent repo e origin como repos locais (file://), sem rede: o filho clonado do origin, com o arquivo de respostas."""

    def setUp(self):
        self.base = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.base)
        self.pai = os.path.join(self.base, "pai")
        os.makedirs(self.pai)
        git(self.pai, "init", "-q", "-b", "main")
        for v in ("v1.0.0", "v1.2.0", "v1.10.0"):
            git(self.pai, "commit", "-q", "--allow-empty", "-m", v)
            git(self.pai, "tag", v)
        self.origin = os.path.join(self.base, "origin.git")
        git(self.base, "init", "-q", "--bare", "-b", "main", self.origin)
        semente = os.path.join(self.base, "semente")
        git(self.base, "clone", "-q", self.origin, semente)
        with open(os.path.join(semente, ".copier-answers.yml"), "w", encoding="utf-8") as f:
            f.write(f"_commit: v1.2.0\n_src_path: {self.pai}\nkind: docs\n")
        git(semente, "add", "-A")
        git(semente, "commit", "-qm", "1")
        git(semente, "push", "-q", "origin", "main")
        self.filho = os.path.join(self.base, "filho")
        git(self.base, "clone", "-q", self.origin, self.filho)
        for i in (2, 3):  # o origin anda dois commits depois do clone
            git(semente, "commit", "-q", "--allow-empty", "-m", str(i))
        git(semente, "push", "-q", "origin", "main")

    def test_main_atras_e_parent_novo(self):
        msgs = av.avisos(self.filho)
        self.assertEqual(len(msgs), 2, msgs)
        self.assertIn("2 commit(s) atrás do origin", msgs[0])
        self.assertIn("Parent repo v1.10.0 disponível (este repo está em v1.2.0)", msgs[1])  # ordem de versão, não de texto

    def test_em_dia_nao_diz_nada(self):
        git(self.filho, "pull", "-q", "--ff-only")
        git(self.pai, "tag", "-d", "v1.10.0")
        self.assertEqual(av.avisos(self.filho), [])

    def test_saida_do_hook(self):
        os.environ["CLAUDE_PROJECT_DIR"] = self.filho
        self.addCleanup(os.environ.pop, "CLAUDE_PROJECT_DIR", None)
        with contextlib.redirect_stdout(io.StringIO()) as out:
            self.assertEqual(av.main(), 0)
        j = json.loads(out.getvalue())
        self.assertEqual(j["hookSpecificOutput"]["hookEventName"], "SessionStart")
        self.assertIn("update-docs-repo", j["systemMessage"])

    def test_rede_presa_morre_no_prazo(self):
        # Um "ssh" que nunca responde: o aviso desiste no prazo, em silêncio, e ainda diz o que sabe sem rede.
        ssh = os.path.join(self.base, "ssh-preso")
        with open(ssh, "w") as f:
            f.write("#!/bin/sh\nsleep 30\n")
        os.chmod(ssh, 0o755)
        with open(os.path.join(self.filho, ".copier-answers.yml"), "w", encoding="utf-8") as f:
            f.write("_commit: v1.2.0\n_src_path: ssh://exemplo.invalid/pai.git\n")
        os.environ["GIT_SSH_COMMAND"] = ssh
        self.addCleanup(os.environ.pop, "GIT_SSH_COMMAND", None)
        t0 = time.monotonic()
        msgs = av.avisos(self.filho, tempo=0.5)
        self.assertLess(time.monotonic() - t0, 5)
        self.assertEqual(len(msgs), 1)  # só a main: o Parent repo não respondeu

    def test_fora_de_repo(self):
        fora = os.path.join(self.base, "fora")
        os.makedirs(fora)
        os.environ["GIT_CEILING_DIRECTORIES"] = self.base
        self.addCleanup(os.environ.pop, "GIT_CEILING_DIRECTORIES", None)
        self.assertEqual(av.avisos(fora), [])

    def test_versao(self):
        self.assertEqual(av.versao("v1.3.2-22-gabc"), (1, 3, 2))
        self.assertIsNone(av.versao("abc123"))


if __name__ == "__main__":
    unittest.main()
