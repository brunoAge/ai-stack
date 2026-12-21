# Escolhas do time

O que este time escolheu onde o modelo deixa a escolha: quem commita na `main` e as partes opcionais que ele liga.

Este arquivo é do time. O Parent repo o entrega uma vez, quando o repo nasce, e nunca mais o atualiza (`_skip_if_exists` do `copier.yml` do Parent repo): reescreva-o à vontade, que a Template update não mescla nada nele. Por isso os arquivos herdados ([`AGENTS.md`](../AGENTS.md#caminho-mínimo), [`documentacao.md`](documentacao.md#git)) apontam para cá em vez de guardar a escolha: escrita neles, ela os faria Override, e cada atualização do Parent repo viraria uma mescla. Troque cada placeholder uma vez; o `--placeholders` os acusa até lá.

## Git

Quem commita direto na `main` e quem abre pull request neste repo: `<regra de Git do time>`. O exemplo da seção [Git](documentacao.md#git) de `documentacao.md` serve como está: escreva só "o exemplo de `documentacao.md`".

## Partes opcionais

Este time liga: `<partes opcionais que o time usa>`. As opções são as do [Caminho mínimo](../AGENTS.md#caminho-mínimo) (Revisão cega e Ensaio, skills do Matt Pocock, grafo no Obsidian, Publicação, incidente), ou "nenhuma". Sem Publicação, a resposta `publish_to` do copier é "nenhum" e o Guia fica só neste repo. Sem incidente, apague também o que [`incidente.md`](incidente.md) diz.
