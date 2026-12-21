"""Runs .githooks/pre-push the way git does (remote name and URL as arguments, refs on stdin) in a
throwaway repo, with a fake HOME, so the real ~/.config is never touched. Run from the repo root: python3 -m unittest discover -s .githooks
"""
import os, shutil, subprocess, tempfile, unittest

AQUI = os.path.dirname(os.path.abspath(__file__))
HOOK = os.path.join(AQUI, "pre-push")
SCRIPT = os.path.join(AQUI, "..", "templates", "docs-repo", "bootstrap", "scripts", "nao_sobe.py")
ZERO = "0" * 40


def write(path, text, newline=None):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline=newline) as f:
        f.write(text)


class Test(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.tmp)
        self.home = os.path.join(self.tmp, "home")
        self.cfg = os.path.join(self.home, ".config", "ai-stack")
        self.repo = os.path.join(self.tmp, "repo")
        self.git("init", "-q", self.repo)
        # On disk, not committed: the hook runs it, and only committed files are scanned.
        dest = os.path.join(self.repo, "templates", "docs-repo", "bootstrap", "scripts")
        os.makedirs(dest)
        shutil.copy(SCRIPT, dest)
        write(os.path.join(self.home, "git", "um", "LINEAGE.md"), "# L\n\n- **Never promote:**\n  - `\\bAcme\\b` — x\n")
        write(os.path.join(self.tmp, "dois", "LINEAGE.md"), "# L\n\n- **Never promote:**\n  - `Omega` — x\n  - `\\bAcme\\b` — x\n")
        self.commit("limpo\n")

    def git(self, *args):
        subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@t.invalid", *args], check=True, capture_output=True)

    def commit(self, text):
        write(os.path.join(self.repo, "a.md"), text)
        self.git("-C", self.repo, "add", "a.md")
        self.git("-C", self.repo, "commit", "-qm", "x")

    def lineages(self, *lines):
        # One line in CRLF, as a file saved on Windows.
        write(os.path.join(self.cfg, "nao-sobe-lineages.txt"),
              "# sources\n~/git/um/LINEAGE.md\r\n" + "".join(f"{x}\n" for x in lines))

    def env(self, **env):
        e = {k: v for k, v in os.environ.items() if k not in ("XDG_CONFIG_HOME", "NAO_SOBE_SO_FORMATO")}
        e.update(HOME=self.home, GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1", **env)
        return e

    def push(self, url="git@github.com:o/r.git", shell="sh", remote=ZERO, **env):
        """The hook as git runs it for a push of HEAD to main, new unless `remote` (its sha there) says otherwise."""
        sha = subprocess.run(["git", "-C", self.repo, "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
        r = subprocess.run([shell, HOOK, "origin", url], cwd=self.repo, env=self.env(**env), capture_output=True, text=True,
                           input=f"refs/heads/main {sha} refs/heads/main {remote}\n")
        return r.returncode, r.stdout + r.stderr

    def remotes(self):
        """origin and priv, two bare repos, with the hook on: then real_push runs a real git push."""
        self.lineages()
        for name in ("origin", "priv"):
            bare = os.path.join(self.tmp, name + ".git")
            self.git("init", "-q", "--bare", bare)
            self.git("-C", self.repo, "remote", "add", name, bare)
        self.git("-C", self.repo, "config", "core.hooksPath", AQUI)

    def real_push(self, *args, **env):
        r = subprocess.run(["git", "-C", self.repo, "push", "-q", *args], env=self.env(**env), capture_output=True, text=True)
        return r.returncode, r.stdout + r.stderr

    def branch(self):
        return subprocess.run(["git", "-C", self.repo, "branch", "--show-current"], capture_output=True, text=True).stdout.strip()

    def test_push_scans_every_new_commit(self):
        self.remotes()
        self.commit("feito na Acme\n")
        self.commit("limpo\n")  # the tip is clean, the commit before it is not
        self.assertEqual(self.real_push("origin", "HEAD:refs/heads/nova")[0], 1)
        self.assertEqual(self.real_push("origin", "HEAD~2:refs/heads/main")[0], 0)
        rc, out = self.real_push("origin", "HEAD:refs/heads/main")  # an existing branch: remote sha not zero
        self.assertEqual(rc, 1, out)
        self.assertIn("casa com um", out)

    def test_commit_on_another_remote_is_still_scanned(self):
        self.remotes()
        self.commit("feito na Acme\n")
        self.commit("limpo\n")
        self.assertEqual(self.real_push("--no-verify", "priv", "HEAD:refs/heads/main")[0], 0)  # a private remote, without the guard
        self.git("-C", self.repo, "fetch", "-q", "priv")
        self.assertEqual(self.real_push("origin", "HEAD:refs/heads/main")[0], 1)

    def test_remote_sha_unknown_excludes_only_this_remote(self):
        self.remotes()
        origin = os.path.join(self.tmp, "origin.git")
        self.commit("feito na Acme\n")
        self.commit("limpo\n")
        self.assertEqual(self.real_push("--no-verify", "priv", "HEAD:refs/heads/main")[0], 0)
        self.git("-C", self.repo, "fetch", "-q", "priv")
        unknown = "1" * 40  # someone else pushed a commit this clone never fetched
        self.assertEqual(self.push(origin, remote=unknown)[0], 1)  # on priv only: still scanned
        self.assertEqual(self.real_push("--no-verify", "origin", "HEAD:refs/heads/main")[0], 0)
        self.git("-C", self.repo, "fetch", "-q", "origin")
        self.commit("limpo de novo\n")
        rc, out = self.push(origin, remote=unknown)
        self.assertEqual(rc, 0, out)  # on origin already: only the new commit is scanned

    def test_pushurl_elsewhere_is_not_excluded(self):
        self.remotes()
        self.commit("feito na Acme\n")
        self.commit("limpo\n")
        self.assertEqual(self.real_push("--no-verify", "origin", "HEAD:refs/heads/main")[0], 0)
        self.git("-C", self.repo, "fetch", "-q", "origin")  # origin/main has the leak
        pub = os.path.join(self.tmp, "pub.git")
        self.git("init", "-q", "--bare", pub)
        self.git("-C", self.repo, "remote", "set-url", "--push", "origin", pub)
        self.assertEqual(self.real_push("origin", "HEAD:refs/heads/main")[0], 1)

    def test_new_remote_or_url_skips_the_public_base(self):
        self.commit("host 10.9.8.7\n")  # nao-sobe: ok
        self.commit("limpo\n")
        self.assertEqual(self.push(NAO_SOBE_SO_FORMATO="1")[0], 1)
        self.git("-C", self.repo, "tag", "v1.3.2")  # public already, as on GitHub
        self.commit("limpo de novo\n")
        rc, out = self.push(os.path.join(self.tmp, "x.git"), NAO_SOBE_SO_FORMATO="1")
        self.assertEqual(rc, 0, out)
        rc, out = self.push(os.path.join(self.tmp, "x.git"), remote="1" * 40, NAO_SOBE_SO_FORMATO="1")
        self.assertEqual(rc, 0, out)  # a remote sha this clone lacks: the same fallback

    def test_replace_ref_does_not_hide_a_blob(self):
        self.lineages()
        self.commit("feito na Acme\n")
        r = lambda *a: subprocess.run(["git", "-C", self.repo, *a], capture_output=True, text=True, check=True).stdout.strip()
        limpo = subprocess.run(["git", "-C", self.repo, "hash-object", "-w", "--stdin"], input="limpo\n",
                               capture_output=True, text=True, check=True).stdout.strip()
        self.git("-C", self.repo, "replace", r("rev-parse", "HEAD:a.md"), limpo)
        self.assertEqual(self.push()[0], 1)
        # A graft that skips the leaky commit: rev-list in the hook must walk the real parents.
        self.git("-C", self.repo, "replace", "-d", r("rev-parse", "HEAD:a.md"))
        self.commit("limpo\n")
        raiz = r("rev-parse", "HEAD~2")  # the first, clean commit
        self.git("-C", self.repo, "replace", "--graft", "HEAD", raiz)
        self.git("-C", self.repo, "tag", "v1.3.2", raiz)
        self.assertEqual(self.push()[0], 1)

    def test_branch_and_tag_names(self):
        self.remotes()
        main = self.branch()
        self.assertEqual(self.real_push("origin", f"{main}:refs/heads/main")[0], 0)
        rc, out = self.real_push("origin", f"{main}:refs/heads/cliente-Acme")  # its commit is on the remote already
        self.assertEqual(rc, 1, out)
        self.assertIn("(ref):2: casa com um", out)
        self.git("-C", self.repo, "tag", "Acme-release")
        self.assertEqual(self.real_push("origin", "refs/tags/Acme-release")[0], 1)

    def test_several_refs_tag_and_merge(self):
        self.remotes()
        main = self.branch()
        self.assertEqual(self.real_push("origin", f"{main}:refs/heads/main")[0], 0)
        self.git("-C", self.repo, "checkout", "-q", "-b", "x")
        self.commit("feito na Acme\n")
        self.git("-C", self.repo, "tag", "t1")
        self.git("-C", self.repo, "checkout", "-q", main)
        self.assertEqual(self.real_push("origin", f"{main}:refs/heads/main", "refs/tags/t1")[0], 1)  # one ref of two leaks
        self.git("-C", self.repo, "-c", "user.name=t", "-c", "user.email=t@t.invalid", "merge", "-q", "--no-ff", "-m", "merge", "x")
        self.assertEqual(self.real_push("origin", f"{main}:refs/heads/main")[0], 1)  # the merge brings it in
        self.git("-C", self.repo, "reset", "-q", "--hard", f"{main}~1")
        self.git("-C", self.repo, "tag", "-a", "v9", "-m", "release da Acme")
        rc, out = self.real_push("origin", "refs/tags/v9")  # its commit is already on the remote
        self.assertEqual(rc, 1, out)
        self.assertRegex(out, r"\(tag [0-9a-f]{12}\):\d+: casa com um")
        self.git("-C", self.repo, "-c", "user.name=t", "-c", "user.email=t@t.invalid", "commit", "-q", "--allow-empty", "-m", "para a Acme")
        self.assertEqual(self.real_push("origin", f"{main}:refs/heads/main")[0], 1)  # a commit message

    def test_owner_from_the_license_of_v1_3_2(self):
        self.lineages()
        write(os.path.join(self.repo, "LICENSE"), "MIT License\n\nCopyright (c) 2026 Fulano Acme\n")
        self.git("-C", self.repo, "add", "LICENSE")
        self.git("-C", self.repo, "-c", "user.name=Fulano Acme", "commit", "-qm", "license")
        rc, out = self.push()
        self.assertEqual(rc, 1, out)  # no tag v1.3.2: the owner's name does not pass
        self.git("-C", self.repo, "tag", "v1.3.2")
        self.commit("por Fulano Acme\n")
        rc, out = self.push()
        self.assertEqual(rc, 0, out)
        write(os.path.join(self.repo, "LICENSE"), "MIT License\n\nCopyright (c) 2026 Acme\n")
        self.git("-C", self.repo, "add", "LICENSE")
        self.commit("por Acme\n")
        self.assertEqual(self.push()[0], 1)  # a LICENSE changed after the tag frees nothing

    def test_old_patterns_file_still_works(self):
        write(os.path.join(self.cfg, "nao-sobe.txt"), "Acme\n")
        self.commit("feito na Acme\n")
        rc, out = self.push()
        self.assertEqual(rc, 1)
        self.assertIn("a.md:1: casa com nao-sobe.txt:1", out)
        self.assertNotIn("Acme", out)

    def test_no_config_fails_closed(self):
        rc, out = self.push()
        self.assertEqual(rc, 1)
        self.assertIn("push refused", out)
        self.assertEqual(self.push(NAO_SOBE_SO_FORMATO="1")[0], 0)

    def test_lineages_and_extra(self):
        self.lineages(os.path.join(self.tmp, "dois", "LINEAGE.md"))
        write(os.path.join(self.cfg, "nao-sobe-extra.txt"), "# extra\nGama\n")
        for text, name in (("Omega\n", f"dois{os.sep}LINEAGE.md:4"), ("Acme\n", f"um{os.sep}LINEAGE.md:4"), ("Gama\n", "nao-sobe-extra.txt:2")):
            self.commit(text)
            rc, out = self.push()
            self.assertEqual(rc, 1, out)
            self.assertIn(f"a.md:1: casa com {name}", out)
            self.assertNotIn(text.strip(), out)

    def test_broken_link_as_extra_fails_closed(self):
        self.lineages()
        os.makedirs(self.cfg, exist_ok=True)
        os.symlink(os.path.join(self.tmp, "nao-existe.txt"), os.path.join(self.cfg, "nao-sobe-extra.txt"))
        rc, out = self.push()
        self.assertEqual(rc, 1, out)
        self.assertIn("push refused", out)

    def test_missing_lineage_fails_closed(self):
        for lines in ((os.path.join(self.tmp, "nao", "LINEAGE.md"),), ()):
            if lines:
                self.lineages(*lines)
            else:  # a paths file with no path at all
                write(os.path.join(self.cfg, "nao-sobe-lineages.txt"), "# nothing\n")
            rc, out = self.push()
            self.assertEqual(rc, 1, out)
            self.assertIn("push refused", out)
            rc, out = self.push(NAO_SOBE_SO_FORMATO="1")
            self.assertEqual(rc, 0, out)
            self.assertIn("only the format patterns run", out)

    def test_other_posix_shells(self):
        self.lineages(os.path.join(self.tmp, "dois", "LINEAGE.md"))
        shells = [s for s in ("dash", "bash") if shutil.which(s)]
        for shell in shells:
            with self.subTest(shell=shell):
                self.assertEqual(self.push(shell=shell)[0], 0)
        self.commit("Omega\n")
        for shell in shells:
            with self.subTest(shell=shell):
                self.assertEqual(self.push(shell=shell)[0], 1)


if __name__ == "__main__":
    unittest.main()
