# Bootstrap

Bootstrap é o recorte do Vigente que se lê uma vez por máquina ou formatação: sistema e shell, git, ferramentas de linha de comando, a stack de IA. Continua Documento: o que muda no time muda aqui.

- Um arquivo por assunto, `bootstrap/<assunto>.md`. Nomes de exemplo, que o modelo não traz: `workstation.md`, `ai-stack.md`.
- Novo: `cp bootstrap/modelo.md bootstrap/<assunto>.md` e troque cada `<...>` ([`modelo.md`](modelo.md)).
- Cada item numa camada: **Obrigatório** (precisa estar ok para trabalhar nos repos do time), **Recomendado** (alinha com o resto do time), **Pessoal** (fora do Bootstrap) e **Fora** (não instalar, com o motivo).
- Cada seção termina com **Pronto quando** e o comando que confere.
- Cada ferramenta com o link oficial e `Verificado em` ([`patterns/agentes.md`](../patterns/agentes.md#links-em-documentos-vigentes)).
- Etiqueta e Vínculo: [`patterns/agentes.md`](../patterns/agentes.md#etiqueta-e-vínculo).

## Scripts

`bootstrap/scripts/` guarda os scripts do próprio repo. Rode na raiz.

- [`indices.py`](scripts/indices.py) gera os índices ([`patterns/indices.md`](../patterns/indices.md)): `python3 bootstrap/scripts/indices.py`.
- `python3 bootstrap/scripts/indices.py --check` só confere, sem gravar: sai 1 se um índice está velho ou se um link relativo de `.md` (arquivo ou `#âncora`, no formato do GitHub) não acha o alvo. Link em bloco ou trecho de código, URL e notação com `<` (`<dono>.md`) ficam fora. Com ou sem `--check`, avisa no stderr cada Etiqueta de Documento de prateleira ou Caso fora da lista de [`patterns/etiquetas.md`](../patterns/etiquetas.md) (lista `(nenhuma)` e Documento com Etiqueta: avisa), sem mudar a saída. Não vê placeholder (é do `--placeholders`) nem o Vínculo (é da [Revisão cega](../patterns/revisao-cega.md)).
- `python3 bootstrap/scripts/indices.py --placeholders` lista cada placeholder esquecido (`arquivo:linha: placeholder`) e sai 1 se achar algum. Conta o placeholder sozinho entre crases e o solto no texto, e no frontmatter qualquer `<...>` (como o `- <etiqueta>` do molde). No Documento de prateleira e no Caso, acusa também o molde copiado sem trocar: o título `Modelo de` seguido da prateleira (`# Modelo de Padrão`) e a linha que começa com o comentário `<!-- Molde`; e a seção do Mapa (`systems/*/_secao.md`) com o título `Exemplo` que já tem sistema além de `exemplo-sistema.md`. Em bloco de código, conta só no Documento de prateleira e no Caso (fora README e as regras do modelo em `patterns/`, onde é notação), e só o `<...>` que começa com letra e tem espaço (como o comando que só lê do molde de Runbook), para não pegar shell como `<<EOF` ou `<arquivo`. Não conta: comentário HTML, moldes (`modelo*.md`, `0000-*.md`), o trecho do README entre as linhas `<!-- MODELO_INI` e `<!-- MODELO_FIM`, nem caminho com placeholder no meio (`todo/<dono>-<assunto>.md`), que é notação.
- Teste: `python3 -m unittest discover -s bootstrap/scripts`.
