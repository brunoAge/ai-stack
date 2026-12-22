# Etiquetas registradas

A lista fechada de Etiquetas do repo: Etiqueta só vale se estiver aqui. A regra da Etiqueta (o que vira Etiqueta, o máximo, o frontmatter) está em [`agentes.md`](agentes.md#etiqueta-e-vínculo).

O primeiro Documento de um produto cria o slug e o registra na lista abaixo, no mesmo commit, em ordem alfabética: um item por linha, no formato `- <slug>: <produto, com o link oficial>` (o produto é opcional). No primeiro slug, troque a linha `(nenhuma)` por ele. Slug novo só nasce assim. Sem sinônimo: um slug por produto. O `indices.py` avisa cada Etiqueta de Documento que não está na lista ([`indices.md`](indices.md#regerar)).

A lista mora num arquivo próprio para que um produto novo não edite as regras de [`agentes.md`](agentes.md). No merge de dois branches deste repo, o [`.gitattributes`](../.gitattributes) junta as linhas dos dois lados (`merge=union`); confira a ordem alfabética e o slug repetido depois. Na Template update, não: o copier mescla com o [`git merge-file`](https://git-scm.com/docs/git-merge-file) fora de um merge do git, que não lê esse atributo, e a lista que o time e o Parent repo mudaram sai em conflito. Fique com as linhas dos dois lados.

## Lista

- (nenhuma)
