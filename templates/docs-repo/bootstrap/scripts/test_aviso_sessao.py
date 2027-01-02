import contextlib, http.server, io, json, os, shutil, subprocess, tempfile, threading, time, unittest
import aviso_sessao as av


def git(raiz, *args):
    subprocess.run(["git", "-C", raiz, "-c", "user.name=t", "-c", "user.email=t@t.invalid", *args], check=True, capture_output=True)


@unittest.skipUnless(shutil.which("git"), "sem git")
class Test(unittest.TestCase):
    """Parent repo e origin como repos locais (file://), sem rede: o filho clonado do origin, com o arquivo de respostas."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()  # apaga também os objetos do git, só leitura no Windows
        self.addCleanup(tmp.cleanup)
        self.base = tmp.name
        # O manifesto de verdade desta máquina não entra no teste.
        self.casa = os.path.join(self.base, "agents")
        os.makedirs(self.casa)
        velho = os.environ.get("AGENTS_HOME")
        os.environ["AGENTS_HOME"] = self.casa
        self.addCleanup(lambda: os.environ.pop("AGENTS_HOME") if velho is None else os.environ.update(AGENTS_HOME=velho))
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

    def test_maquina_atras_do_repo(self):
        def commit(arq):
            os.makedirs(os.path.dirname(os.path.join(self.filho, arq)), exist_ok=True)
            with open(os.path.join(self.filho, arq), "a", encoding="utf-8") as f:
                f.write("x\n")
            git(self.filho, "add", "-A")
            git(self.filho, "commit", "-qm", arq)

        def manifesto(repo, sha):
            with open(os.path.join(self.casa, ".ai-stack-manifest"), "w", encoding="utf-8") as f:
                f.write(f"file /x/a.md\nfrom /x/a.md\t{repo}\nat {repo}\t{sha}\n")
        self.assertIsNone(av.maquina_atras(self.filho, "main"))  # sem manifesto
        instalado = av.git(self.filho, "rev-parse", "HEAD")
        manifesto(self.filho, instalado)
        commit("bootstrap/README.md")  # Documento: o install.sh não o copia
        self.assertIsNone(av.maquina_atras(self.filho, "main"))
        commit("bootstrap/claude-code/hooks/h.py")
        commit("bootstrap/shared/skills/s/SKILL.md")
        self.assertIn("2 commit(s) atrás da main", av.maquina_atras(self.filho, "main"))
        self.assertIn("2 commit(s) atrás da main", " ".join(av.avisos(self.filho)))
        git(self.filho, "checkout", "-qb", "outra")  # trabalho num branch não é da main
        commit("bootstrap/shared/rules/r.md")
        self.assertIn("2 commit(s)", av.maquina_atras(self.filho, "main"))
        wt = os.path.join(self.casa, "wt")  # sessão numa worktree do mesmo clone
        git(self.filho, "worktree", "add", "-q", "--detach", wt)
        self.assertIn("2 commit(s)", av.maquina_atras(wt, "main"))
        manifesto(self.pai, instalado)  # a máquina segue outro repo
        self.assertIsNone(av.maquina_atras(self.filho, "main"))
        manifesto(self.filho, "0" * 40)  # commit que o clone não tem
        self.assertIsNone(av.maquina_atras(self.filho, "main"))
        manifesto(self.filho, av.git(self.filho, "rev-parse", "main"))
        self.assertIsNone(av.maquina_atras(self.filho, "main"))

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

    def _respostas(self, src):
        with open(os.path.join(self.filho, ".copier-answers.yml"), "w", encoding="utf-8") as f:
            f.write(f"_commit: v1.2.0\n_src_path: {src}\n")

    def test_src_relativo_vale_da_raiz(self):
        self._respostas(os.path.relpath(self.pai, self.filho))
        velho = os.getcwd()
        os.chdir(self.base)  # o hook pode rodar com outra pasta corrente
        self.addCleanup(os.chdir, velho)
        self.assertIn("v1.10.0", " ".join(av.avisos(self.filho)))

    def test_nao_pede_senha(self):
        # Um Parent repo por https que pede senha (401) e um askpass que anota se foi chamado.
        class H(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                self.send_response(401)
                self.send_header("WWW-Authenticate", 'Basic realm="x"')
                self.send_header("Content-Length", "0")
                self.end_headers()

            def log_message(self, *a):
                pass
        srv = http.server.HTTPServer(("127.0.0.1", 0), H)
        threading.Thread(target=srv.serve_forever, daemon=True).start()
        self.addCleanup(srv.server_close)
        self.addCleanup(srv.shutdown)
        log = os.path.join(self.base, "askpass.log")
        ask = os.path.join(self.base, "askpass")
        with open(ask, "w") as f:
            f.write(f"#!/bin/sh\necho \"$*\" >> {log}\necho x\n")
        os.chmod(ask, 0o755)
        self._respostas(f"http://127.0.0.1:{srv.server_port}/pai.git")
        for k, v in (("GIT_ASKPASS", ask), ("SSH_ASKPASS", ask)):
            os.environ[k] = v
            self.addCleanup(os.environ.pop, k, None)
        git(self.filho, "config", "core.askPass", ask)
        av.avisos(self.filho, tempo=2)
        self.assertFalse(os.path.exists(log), "o askpass foi chamado")

    def test_ssh_da_pessoa_vale_mais(self):
        self.assertIn("BatchMode", av.ambiente(self.filho)["GIT_SSH_COMMAND"])
        git(self.filho, "config", "core.sshCommand", "ssh -i outra")
        self.assertNotIn("GIT_SSH_COMMAND", av.ambiente(self.filho))
        git(self.filho, "config", "--unset", "core.sshCommand")
        os.environ["GIT_SSH"] = "/bin/false"
        self.addCleanup(os.environ.pop, "GIT_SSH", None)
        self.assertNotIn("GIT_SSH_COMMAND", av.ambiente(self.filho))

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
