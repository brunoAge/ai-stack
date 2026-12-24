import contextlib, io, os, shutil, tempfile, unittest
import indices as ix

MARCAS = f"# X\n\nmanual\n\n{ix.GERADO_INI}\nvelho\n{ix.GERADO_FIM}\n"


def ler(raiz, caminho):
    with open(os.path.join(raiz, caminho), encoding="utf-8") as f:
        return f.read()


def roda(*args, err=None):
    with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(err or io.StringIO()):
        return ix.main(list(args))


def grava(raiz, caminho, texto):
    p = os.path.join(raiz, caminho)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w", encoding="utf-8") as f:
        f.write(texto)


class Test(unittest.TestCase):
    def setUp(self):
        self.raiz = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.raiz)
        grava(self.raiz, "todo.md", MARCAS)
        grava(self.raiz, "systems.md", MARCAS)
        grava(self.raiz, "todo/eks-b.md", "- **To-do:** Ver [`eks.md`](../patterns/eks.md#to-do)\n- **Padrão:** [`eks.md`](../patterns/eks.md)\n- **Jira:** —\n\nDetalhe | com barra.\n")
        grava(self.raiz, "todo/eks-a.md", "- **To-do:** Primeiro\n- **Padrão:** [`eks.md`](../patterns/eks.md)\n- **Card:** [ABC-1](https://x/ABC-1)\n")
        grava(self.raiz, "systems/01-ci/_secao.md", "# CI\n\n- **Colunas:** Sistema | Onde\n\nAntes.\n\n<!-- tabela -->\n\nVer [Legado](../../systems.md#legado).\n")
        grava(self.raiz, "systems/01-ci/jenkins.md", "- **Sistema:** `jenkins`\n- **Onde:** a \\| b e [rb](../../runbooks/r.md)\n\nNota livre.\n")

    def test_gera_e_confere(self):
        grava(self.raiz, "systems.md", MARCAS.replace("manual", "manual\n\n## Legado"))  # alvos dos links do setUp
        grava(self.raiz, "patterns/eks.md", "# EKS\n\n## To-do\n")
        grava(self.raiz, "runbooks/r.md", "# R\n")
        self.assertEqual(roda("--raiz", self.raiz, "--check"), 1)
        self.assertEqual(roda("--raiz", self.raiz), 0)
        self.assertEqual(roda("--raiz", self.raiz, "--check"), 0)
        todo = ler(self.raiz, "todo.md")
        self.assertTrue(todo.startswith("# X\n\nmanual\n"))
        self.assertIn("## [`patterns/eks.md`](patterns/eks.md)\n\n| To-do | Padrão | Card |", todo)
        self.assertIn("| Primeiro [→](todo/eks-a.md) | [`eks.md`](patterns/eks.md) | [ABC-1](https://x/ABC-1) |", todo)
        self.assertNotIn("velho", todo)
        self.assertLess(todo.index("Primeiro"), todo.index("Ver "))  # ordem pelo nome do arquivo
        self.assertIn("| Ver [`eks.md`](patterns/eks.md#to-do) [→](todo/eks-b.md) | [`eks.md`](patterns/eks.md) | — |", todo)
        sis = ler(self.raiz, "systems.md")
        self.assertIn("## CI\n\nAntes.\n\n| Sistema | Onde |", sis)
        self.assertIn("| [`jenkins`](systems/01-ci/jenkins.md) | a \\| b e [rb](runbooks/r.md) |", sis)
        self.assertIn("[Legado](systems.md#legado)", sis)

    def test_readme(self):
        grava(self.raiz, "README.md", MARCAS)
        grava(self.raiz, "runbooks/b.md", "---\ntags: [x]\n---\n\n# Título B\n")
        grava(self.raiz, "runbooks/a.md", "# Título A\n")
        roda("--raiz", self.raiz)
        grava(self.raiz, "runbooks/modelo-em-fases.md", "# Molde\n")
        grava(self.raiz, "adr/0000-modelo.md", "# Molde ADR\n")
        grava(self.raiz, "cases/README.md", "# Casos\n")
        grava(self.raiz, "cases/2026/queda.md", "# Queda (2026-01-02)\n")
        grava(self.raiz, "cases/2026/incidente/caso.md", "# Incidente (2026-03-04)\n")
        grava(self.raiz, "cases/2026/incidente/passagem.md", "# Passagem\n")
        roda("--raiz", self.raiz)
        readme = ler(self.raiz, "README.md")
        self.assertIn("### Runbook\n\n- [Título A](runbooks/a.md)\n- [Título B](runbooks/b.md)\n", readme)
        self.assertNotIn("Molde", readme)  # moldes fora do índice
        self.assertIn(f"### ADR\n\n{ix.VAZIO}\n", readme)  # prateleira vazia mantém o cabeçalho
        self.assertIn("### Caso\n\n- [Incidente (2026-03-04)](cases/2026/incidente/caso.md)\n- [Queda (2026-01-02)](cases/2026/queda.md)", readme)
        self.assertNotIn("Passagem", readme)

    def test_frase_no_readme(self):
        grava(self.raiz, "README.md", MARCAS)
        grava(self.raiz, "patterns/x.md", "---\ntags:\n  - k\n---\n\n# X\n\n<!-- comentário\nde duas linhas -->\n\n- lista\n\n```zsh\ncomando.\n```\n\nComo o time usa [o `k.md`](../runbooks/k.md) e\noutro. Segunda frase.\n")
        grava(self.raiz, "patterns/y.md", "# Y\n\n| tabela |\n")
        grava(self.raiz, "patterns/z.md", "# Z\n\n* item\n\n~~~zsh\nDentro da cerca.\n~~~\n\n**Negrito** abre a frase. Outra.\n")
        roda("--raiz", self.raiz)
        readme = ler(self.raiz, "README.md")
        self.assertIn("- [X](patterns/x.md) — Como o time usa o `k.md` e outro.\n- [Y](patterns/y.md)\n- [Z](patterns/z.md) — **Negrito** abre a frase.\n", readme)

    def test_etiqueta_fora_da_lista(self):
        lista = "# Etiquetas registradas\n\n- `antes`\n\n## Lista\n\n- (nenhuma)\n\n```markdown\n- `cercada`\n```\n\n## Depois\n\n- `depois`\n"
        grava(self.raiz, "patterns/etiquetas.md", lista)
        grava(self.raiz, "runbooks/r.md", "---\ntags:\n  - kafka\n  - cercada\n---\n\n# R\n")
        grava(self.raiz, "guias/g.md", "---\ntags: [depois]\n---\n\n# G\n")
        grava(self.raiz, "runbooks/modelo-em-fases.md", "---\ntags:\n  - <etiqueta>\n---\n\n# Molde\n")
        err = io.StringIO()
        self.assertEqual(roda("--raiz", self.raiz, "--check", err=err), 1)  # o 1 é do índice velho; Etiqueta só avisa
        avisos = [l for l in err.getvalue().splitlines() if "Etiqueta" in l]
        self.assertEqual(avisos, [
            "Aviso: runbooks/r.md: Etiqueta kafka fora da lista de patterns/etiquetas.md.",
            "Aviso: runbooks/r.md: Etiqueta cercada fora da lista de patterns/etiquetas.md.",
            "Aviso: guias/g.md: Etiqueta depois fora da lista de patterns/etiquetas.md."])
        grava(self.raiz, "patterns/etiquetas.md", lista.replace("- (nenhuma)", "- `cercada`\n- `depois`: produto\n- kafka"))
        err = io.StringIO()
        self.assertEqual(roda("--raiz", self.raiz, err=err), 0)
        self.assertNotIn("Etiqueta", err.getvalue())

    def test_barra_no_todo(self):
        grava(self.raiz, "todo/eks-p.md", "- **To-do:** a | b\n- **Padrão:** [`eks.md`](../patterns/eks.md)\n- **Card:** X|1\n")
        roda("--raiz", self.raiz)
        self.assertIn("| a \\| b [→](todo/eks-p.md) | [`eks.md`](patterns/eks.md) | X\\|1 |", ler(self.raiz, "todo.md"))

    def test_pasta_faltando(self):
        shutil.rmtree(os.path.join(self.raiz, "todo"))
        with self.assertRaises(SystemExit) as e:
            roda("--raiz", self.raiz)
        self.assertIn("todo/: a pasta não existe", str(e.exception))

    def test_prefixo_e_titulo_por_caminho(self):
        grava(self.raiz, "todo/eks-r.md", "- **To-do:** Do Runbook\n- **Padrão:** [`eks.md`](../runbooks/eks.md)\n- **Jira:** X-9\n")
        grava(self.raiz, "todo/outro.md", "- **To-do:** Sem prefixo\n- **Padrão:** [`eks.md`](../patterns/eks.md)\n- **Card:** —\n")
        err = io.StringIO()
        self.assertEqual(roda("--raiz", self.raiz, err=err), 0)  # aviso, não erro
        avisos = "\n".join(l for l in err.getvalue().splitlines() if l.startswith("Aviso"))  # os alvos dos links não existem aqui
        self.assertIn("todo/outro.md", avisos)
        self.assertNotIn("eks-r.md", avisos)
        todo = ler(self.raiz, "todo.md")
        self.assertIn("## [`runbooks/eks.md`](runbooks/eks.md)\n\n| To-do | Padrão | Card |\n|---|---|---|\n| Do Runbook [→](todo/eks-r.md) | [`eks.md`](runbooks/eks.md) | X-9 |", todo)
        self.assertLess(todo.index("## [`patterns/eks.md`]"), todo.index("## [`runbooks/eks.md`]"))

    def test_vazio_e_secao_sem_meta(self):
        for nome in os.listdir(os.path.join(self.raiz, "todo")):
            os.remove(os.path.join(self.raiz, "todo", nome))
        grava(self.raiz, "README.md", MARCAS)
        os.makedirs(os.path.join(self.raiz, "systems/02-vazia"))
        with self.assertRaises(SystemExit) as e:
            roda("--raiz", self.raiz)
        self.assertIn("systems/02-vazia/: falta o _secao.md", str(e.exception))
        os.rmdir(os.path.join(self.raiz, "systems/02-vazia"))
        roda("--raiz", self.raiz)
        self.assertIn(f"{ix.GERADO_INI}\n\n{ix.VAZIO}\n\n{ix.GERADO_FIM}", ler(self.raiz, "todo.md"))
        readme = ler(self.raiz, "README.md")
        for nome in ("Padrão", "Runbook", "Guia", "Bootstrap", "ADR", "Caso"):
            self.assertIn(f"### {nome}\n\n{ix.VAZIO}\n", readme)

    def test_placeholders(self):
        grava(self.raiz, "README.md", "# Time `<time>`\n\n<!-- MODELO_INI -->\n| `<dono do repo>` | x |\n<!-- MODELO_FIM -->\n\nVerificado em `<AAAA-MM-DD>` (`<o que foi conferido>`).\n")
        grava(self.raiz, "patterns/a.md", "Caminho `todo/<dono>-<assunto>.md`, troque cada `<...>`, a linha `<!-- tabela -->`, entre `<!-- MODELO_INI` e `<!-- MODELO_FIM`.\n<!-- comentário <c> `<d>` -->\nSolto: <nome do repo>, <br>, <https://x>.\n\n````markdown\n```zsh\n<cmd>\n```\n`<dentro>`\n````\n\nFim `<depois>`.\n")
        grava(self.raiz, "patterns/modelo.md", "`<molde>`\n")
        grava(self.raiz, "_scratch/x.md", "`<rascunho>`\n")
        grava(self.raiz, "systems/02-x/_secao.md", "# Exemplo\n\n- **Colunas:** Sistema\n")
        grava(self.raiz, "systems/02-x/exemplo-sistema.md", "- **Sistema:** `e`\n")
        grava(self.raiz, "systems/03-x/_secao.md", "# Exemplo\n\n- **Colunas:** Sistema\n")
        grava(self.raiz, "systems/03-x/exemplo-sistema.md", "- **Sistema:** `e`\n")  # só o exemplo: não acusa
        grava(self.raiz, "systems/02-x/real.md", "- **Sistema:** `r`\n")
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(ix.main(["--raiz", self.raiz, "--placeholders"]), 1)
        self.assertEqual(out.getvalue().splitlines(), [
            "README.md:1: `<time>`", "README.md:7: `<AAAA-MM-DD>`", "README.md:7: `<o que foi conferido>`",
            "patterns/a.md:3: <nome do repo>", "patterns/a.md:12: `<depois>`", "systems/02-x/_secao.md:1: # Exemplo"])
        os.remove(os.path.join(self.raiz, "README.md"))
        os.remove(os.path.join(self.raiz, "patterns/a.md"))
        grava(self.raiz, "systems/02-x/_secao.md", "# Real\n\n- **Colunas:** Sistema\n")
        self.assertEqual(roda("--raiz", self.raiz, "--placeholders"), 0)

    def test_placeholders_no_bloco(self):
        bloco = "# R\n\n```zsh\n<comando que escreve> > $D/x.txt\ncat <<EOF\nsort <in.txt >out.txt\n<valor>\n<div class=\"x\">\nMap<String, Integer>\n- <linha antes>\n```\n"
        for rel in ("runbooks/r.md", "patterns/eks.md", "cases/2026/q.md", "runbooks/README.md", "patterns/agentes.md", "runbooks/modelo-em-fases.md"):
            grava(self.raiz, rel, bloco)
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(ix.main(["--raiz", self.raiz, "--placeholders"]), 1)
        # Documento de prateleira e Caso contam; README, regra do modelo (NOTACAO) e molde, não
        self.assertEqual(out.getvalue().splitlines(), [
            "cases/2026/q.md:4: <comando que escreve>", "cases/2026/q.md:10: <linha antes>",
            "patterns/eks.md:4: <comando que escreve>", "patterns/eks.md:10: <linha antes>",
            "runbooks/r.md:4: <comando que escreve>", "runbooks/r.md:10: <linha antes>"])

    def test_placeholders_molde_copiado(self):
        molde = "---\ntags:\n  - <etiqueta>\n---\n\n# Modelo de Padrão\n\n<!-- Molde. Copie para patterns/<assunto>.md. -->\n\nTexto pronto.\n"
        for rel in ("patterns/deploy.md", "patterns/modelo.md", "patterns/README.md", "systems/01-x/s.md"):
            grava(self.raiz, rel, molde)
        grava(self.raiz, "patterns/dados.md", "---\ntags: [<etiqueta>, k]\n---\n\n# Modelo de dados\n\n```markdown\n# Modelo de Guia\n<!-- Molde -->\n```\n")
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(ix.main(["--raiz", self.raiz, "--placeholders"]), 1)
        # frontmatter conta em qualquer .md fora do molde; título e comentário de molde, só na prateleira; "Modelo de dados" e o bloco, não
        self.assertEqual(out.getvalue().splitlines(), [
            "patterns/README.md:3: <etiqueta>",
            "patterns/dados.md:2: <etiqueta>",
            "patterns/deploy.md:3: <etiqueta>", "patterns/deploy.md:6: # Modelo de Padrão", "patterns/deploy.md:8: <!-- Molde",
            "systems/01-x/s.md:3: <etiqueta>"])

    def test_stack_fora(self):
        """A stack em bootstrap/shared, cursor, claude-code e kiro não é Documento: nem placeholder nem link."""
        grava(self.raiz, "bootstrap/shared/skills/x/SKILL.md", "Run `<dest>` and see [x](../../../../nada.md).\n")
        grava(self.raiz, "bootstrap/shared/rules/r.md", "`<repo>`\n")
        grava(self.raiz, "bootstrap/kiro/steering/y.md", "`<repo>`\n")
        self.assertEqual([r for r, _ in ix.arquivos_md(self.raiz) if r.startswith("bootstrap/")], [])
        grava(self.raiz, "bootstrap/outro/z.md", "`<repo>`\n")
        self.assertIn("bootstrap/outro/z.md", [r for r, _ in ix.arquivos_md(self.raiz)])

    def test_links_quebrados(self):
        grava(self.raiz, "systems.md", MARCAS.replace("manual", "manual\n\n## Legado"))
        roda("--raiz", self.raiz)
        grava(self.raiz, "patterns/eks.md", "# EKS\n\n## To-do\n")
        grava(self.raiz, "runbooks/r.md", "# R\n")
        grava(self.raiz, "patterns/a.md", "# A\n\n## Etiqueta e `Vínculo`\n\n## Repete\n\n## Repete\n\n"
              "Bons: [x](#etiqueta-e-vínculo), [y](#repete-1), [z](eks.md#to-do), [w](../systems/), [u](https://x/y.md), [m](mailto:a@b), [e](eks.md#to%2Ddo).\n"
              "Notação: [`<dono>.md`](../patterns/<dono>.md), [adr](../adr/NNNN-<slug>.md), `[c](nao.md)`.\n<!-- [h](nao.md) -->\n\n```markdown\n[f](nao.md)\n```\n\n"
              "Ruins: [r](nao.md), [s](#nao), [t](eks.md#nao), [v](#repete-2), [q](falta.md \"título\"). Bom: [b](eks.md \"t\").\n")
        err = io.StringIO()
        self.assertEqual(roda("--raiz", self.raiz, "--check", err=err), 1)
        self.assertEqual([l for l in err.getvalue().splitlines() if l.startswith("Link")], [
            "Link quebrado: patterns/a.md:17: nao.md", "Link quebrado: patterns/a.md:17: #nao",
            "Link quebrado: patterns/a.md:17: eks.md#nao", "Link quebrado: patterns/a.md:17: #repete-2",
            "Link quebrado: patterns/a.md:17: falta.md"])
        self.assertEqual(roda("--raiz", self.raiz), 0)  # sem --check, só avisa
        grava(self.raiz, "patterns/a.md", "# A\n")
        self.assertEqual(roda("--raiz", self.raiz, "--check"), 0)

    def test_anexos_fora(self):
        for arq in ("guias/vpn.md", "guias/README.md.tmpl", "guias/anexos/vpn/menu.png", "guias/anexos/vpn/sub/a.sh", "adr/0001-x.md", "adr/.gitkeep", "guias/.obsidian/app.json",
                    "adr/anexos/0001-x/d.svg", "bootstrap/certs/ca.pem", "cases/2026/c/caso.md", "cases/2026/c/i.csv"):
            grava(self.raiz, arq, "# T\n")
        os.makedirs(os.path.join(self.raiz, "runbooks/anexos/vazia"))  # o git não guarda pasta vazia
        self.assertEqual(ix.anexos_fora(self.raiz), [])
        for arq in ("guias/solta.png", "guias/anexos/solta.sh", "runbooks/img/r/1.jpg", "runbooks/anexos/velho/1.png", "runbooks/anexos/velho/sub/2.png"):
            grava(self.raiz, arq, "x")
        self.assertEqual([r for r, _ in ix.anexos_fora(self.raiz)],
                         ["runbooks/anexos/velho/", "runbooks/img/r/1.jpg", "guias/solta.png", "guias/anexos/solta.sh"])
        grava(self.raiz, "patterns/eks.md", "# EKS\n\n## To-do\n")  # alvos dos links do setUp
        grava(self.raiz, "runbooks/r.md", "# R\n")
        grava(self.raiz, "systems.md", MARCAS.replace("manual", "manual\n\n## Legado"))
        err = io.StringIO()
        self.assertEqual(roda("--raiz", self.raiz, err=err), 0)  # sem --check, só avisa
        self.assertIn("Anexo fora do lugar: guias/solta.png: mova com git mv para guias/anexos/<documento>/", err.getvalue())
        self.assertEqual(roda("--raiz", self.raiz, "--check"), 1)
        for arq in ("guias/solta.png", "guias/anexos/solta.sh", "runbooks/img/r/1.jpg", "runbooks/anexos/velho/1.png", "runbooks/anexos/velho/sub/2.png"):
            os.remove(os.path.join(self.raiz, arq))
        self.assertEqual(roda("--raiz", self.raiz, "--check"), 0)

    def test_campo_faltando(self):
        grava(self.raiz, "todo/eks-c.md", "- **Padrão:** x\n")
        with self.assertRaises(SystemExit):
            roda("--raiz", self.raiz)


if __name__ == "__main__":
    unittest.main()
