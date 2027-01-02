import os, shutil, subprocess, tempfile, unittest
import tag_na_main as tm


def git(raiz, *args):
    return subprocess.run(["git", "-C", raiz, "-c", "user.name=t", "-c", "user.email=t@t.invalid", "-c", "tag.gpgSign=false", *args],
                          check=True, capture_output=True, text=True).stdout.strip()


@unittest.skipUnless(shutil.which("git"), "sem git")
class Test(unittest.TestCase):
    """O Parent repo é um repo bare local (file://); o clone é o que a skill usa para conferir."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()  # apaga também os objetos do git, só leitura no Windows
        self.addCleanup(tmp.cleanup)
        self.base = tmp.name
        self.dev = os.path.join(self.base, "dev")
        self.pai = os.path.join(self.base, "pai.git")
        git(self.base, "init", "-q", "--bare", "-b", "main", self.pai)
        git(self.base, "clone", "-q", self.pai, self.dev)
        for i in range(3):
            git(self.dev, "commit", "-q", "--allow-empty", "-m", f"c{i}")
        git(self.dev, "tag", "-a", "-m", "v1.0.0", "v1.0.0", "HEAD~1")
        git(self.dev, "push", "-q", "origin", "main", "--tags")
        self.url = "file://" + self.pai
        self.clone = os.path.join(self.base, "clone")
        git(self.base, "clone", "-q", self.url, self.clone)

    def test_tag_na_main(self):
        sha, motivo = tm.confere(self.clone, self.url, "v1.0.0")
        self.assertIsNone(motivo)
        self.assertEqual(sha, git(self.dev, "rev-parse", "v1.0.0^{commit}"))

    def test_tag_fora_da_main(self):
        git(self.dev, "checkout", "-q", "-b", "lado")
        git(self.dev, "commit", "-q", "--allow-empty", "-m", "sem revisão")
        git(self.dev, "tag", "v1.1.0")
        git(self.dev, "push", "-q", "origin", "v1.1.0")
        sha, motivo = tm.confere(self.clone, self.url, "v1.1.0")
        self.assertIsNone(sha)
        self.assertIn("fora da main", motivo)

    def test_tag_movida_no_remoto(self):
        # A tag já estava no clone, na main; depois alguém a moveu, no remoto, para um commit fora dela.
        git(self.dev, "checkout", "-q", "-b", "lado")
        git(self.dev, "commit", "-q", "--allow-empty", "-m", "sem revisão")
        git(self.dev, "tag", "-f", "-a", "-m", "v1.0.0", "v1.0.0")
        git(self.dev, "push", "-q", "--force", "origin", "v1.0.0")
        # O passo antigo deixava passar: o fetch sem --force recusa (rc 1) e a tag velha do clone está na main.
        velho = subprocess.run(["git", "-C", self.clone, "fetch", "-q", "--tags", "origin"], capture_output=True)
        self.assertNotEqual(velho.returncode, 0)
        self.assertEqual(subprocess.run(["git", "-C", self.clone, "merge-base", "--is-ancestor", "v1.0.0", "origin/main"]).returncode, 0)
        sha, motivo = tm.confere(self.clone, self.url, "v1.0.0")
        self.assertIsNone(sha)
        self.assertIn("fora da main", motivo)

    def test_clone_desatualizado_e_diferente_do_remoto(self):
        # Sem o fetch, o clone vê a tag velha; o ls-remote de agora vê a nova: a comparação barra.
        self.assertIsNone(tm.remoto(self.url, "v9.9.9"))
        self.assertEqual(tm.remoto(self.url, "v1.0.0"), git(self.dev, "rev-parse", "v1.0.0^{commit}"))

    def test_clone_raso(self):
        raso = os.path.join(self.base, "raso")
        git(self.base, "clone", "-q", "--depth", "1", self.url, raso)
        sha, motivo = tm.confere(raso, self.url, "v1.0.0")
        self.assertIsNone(motivo)
        self.assertEqual(git(raso, "rev-parse", "--is-shallow-repository"), "false")

    def test_fetch_que_falha_para(self):
        git(self.clone, "remote", "set-url", "origin", os.path.join(self.base, "nao-existe.git"))
        sha, motivo = tm.confere(self.clone, self.url, "v1.0.0")
        self.assertIsNone(sha)
        self.assertIn("fetch", motivo)


if __name__ == "__main__":
    unittest.main()
