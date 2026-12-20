# Documentação do time `<time>`

Vocabulário da documentação do time: o que é um documento, quem lê, e o que vence quando as cópias divergem.

## Termos do dia a dia

Para ler e gravar no repo, bastam estes. A definição completa de cada um está em [Language](#language), abaixo; onde gravar cada um: [Onde gravar](AGENTS.md#onde-gravar).

- **Documento**: o texto em git que ainda deve ser verdade amanhã.
- **Rascunho**: a saída da Sessão que não vira Documento nem Caso; fica em `_scratch/`, sem commit.
- **Padrão**: como o time trabalha; afirma o Alvo.
- **Alvo**: o estado que o Padrão afirma, já decidido pelo time.
- **Runbook**: o procedimento que se abre quando a atividade acontece.
- **Guia**: o passo a passo para quem não é do time fazer sozinho.
- **Caso**: a narrativa datada de uma atividade; não é o estado atual.
- **ADR**: a decisão difícil de reverter, com o trade-off ([regra](patterns/agentes.md#adr)).
- **To-do**: o trabalho que falta, um arquivo em `todo/`.
- **Mapa**: os sistemas já revisados, com status, dono e Documentos, um arquivo por sistema em `systems/`.
- **Etiqueta**: o produto que o Documento cobre, no frontmatter `tags:`.

O resto de [Language](#language) é só se precisar: quem escreve regra, revisa ou mexe no modelo.

## Language

### O que vence

**Documento canônico**:
A versão em git que vence quando diverge de qualquer outra cópia. Pode viver no repo do sistema ou no repo de docs; o que a define é o git, não o hospedeiro.
_Avoid_: página da wiki, fonte da verdade (ambíguo entre "o repo de docs" e "qualquer git")

**Publicação**:
Recorte derivado, gerado a partir de documentos canônicos. Destino: `<destino da Publicação>`. É o que outro time **deve** ler, não este clone, mesmo que a hospedagem do git deixe abrir.
_Avoid_: documentação (como se a Publicação fosse o original), dual-write, mandar o outro time clonar este repo

**Leitor primário**:
O time `<time>`, dono deste repo, inclusive quem ainda não entrou.
_Avoid_: agente de IA, outros times (são leitores derivados; a interface deles é a Publicação ou o handoff colado)

### Tipos de texto

**Documento**:
Afirmação em git que ainda deve ser verdadeira amanhã.
_Avoid_: relatório, investigação (quando são evidência datada)

**Caso**:
Narrativa datada de uma atividade, guardada no arquivo do repo de docs, que não é o estado vigente.
_Avoid_: diário de chamado, Documento

**Rascunho**:
Saída de Sessão que não passou na Portaria. Fica em `_scratch/` e não se commita ([Portaria](patterns/agentes.md#portaria)).
_Avoid_: deixar na raiz do repo operacional

**Evidência**:
Arquivo que prova o que um Runbook ou Caso afirma (saída de comando, log, export, captura de tela). Fica fora do git: no card ou num lugar de acesso restrito. O Documento aponta para ela.
_Avoid_: anexo no repo, saída de comando colada no Documento

**Vigente**:
A parte do repo de docs que afirma o estado atual do time. Parte-se em prateleiras: Bootstrap, Padrão, Runbook, Guia, Mapa e ADRs de plataforma.
_Avoid_: arquivo de Caso, Publicação (Publicação é recorte do Vigente)

**Portaria**:
O julgamento no fim da Sessão que manda cada texto novo para Documento, Caso ou Rascunho. Acontece antes de qualquer `git add`.
_Avoid_: mover a pasta inteira, commitar a saída do agente como está

### Prateleiras do Vigente

**Prateleira**:
Cada parte do Vigente, com pasta própria. Documento de prateleira é o de `bootstrap/`, `patterns/`, `runbooks/`, `guias/` ou `adr/`.
_Avoid_: tipo de texto (Documento, Caso e Rascunho são tipos)

**Molde**:
O arquivo de uma prateleira que se copia para nascer um Documento: o `modelo*.md` da pasta, `adr/0000-modelo.md`, o esqueleto de `cases/README.md`. Fica fora do índice do README.
_Avoid_: modelo (é o repo inteiro, antes de preenchido), template

**Bootstrap**:
Recorte do Vigente que se lê uma vez por máquina ou formatação. Continua Documento.
_Avoid_: Caso, kit, pontual (como tipo de texto)

**Padrão**:
Recorte do Vigente que descreve como o time trabalha, sem ser o procedimento de uma atividade. Afirma o Alvo já decidido, mesmo com leftover no ar. Nasce **preguiçoso**: só quando a área tem Alvo, leftover ou Runbook que nenhum Padrão aponta.
_Avoid_: Runbook, Bootstrap, catálogo do produto, stub por serviço

**Runbook**:
Recorte do Vigente que se abre quando a atividade acontece, inclusive problema conhecido, até essa prateleira doer.
_Avoid_: Caso, investigação

**Go/No-go**:
A condição no fim de cada fase de um Runbook: Go segue para a próxima fase; No-go para e, se a fase mudou algo, volta atrás.
_Avoid_: checkpoint, aprovação (quando é só a conferência do resultado)

**Guia**:
Recorte do Vigente escrito para quem não é do time fazer sozinho uma tarefa no próprio computador: passo a passo pela tela, com o terminal só como opção avançada. É o Documento canônico da sua Publicação, que sai igual a ele.
_Avoid_: Runbook (o leitor é o time), Bootstrap, tutorial, página da wiki (como original)

**ADR**:
Decisão de plataforma difícil de reverter, surpreendente sem o contexto e com trade-off real, num arquivo de `adr/`. A de um sistema mora em `docs/adr/` no repo dele.
_Avoid_: ata, Padrão (o Padrão afirma o Alvo; o ADR guarda o porquê)

**Mapa**:
Índice no Vigente de cada sistema já revisado (remote, dono, uma frase, os Documentos dele, canônico no próprio repo, o que está no ar): um arquivo por sistema em `systems/`, e o índice gerado `systems.md`. Clone local e pasta sem git não entram sozinhos.
_Avoid_: stub por repo, cópia do README do sistema, inventário automático, Alvo

**Alvo**:
Estado que o Padrão afirma, já decidido pelo time, ainda que haja leftover no ar.
_Avoid_: Snapshot, inventário, To-do

**Leftover**:
O que ainda está no ar fora do Alvo de um Padrão. O Padrão o lista numa seção própria, e cada item vira To-do. Some quando o To-do fecha.
_Avoid_: exceção (quando o Alvo não a prevê), `legado` (o status do Mapa)

**Referência**:
O primeiro sistema de uma família que já corre no Alvo, uma vez. Os donos dos outros copiam dele. O time não migra o lote.
_Avoid_: migração em lote, piloto (quando já é o Alvo)

**Snapshot**:
Recorte datado do que está no ar. A data vai no título ou em `Verificado em`. Não é o Alvo.
_Avoid_: foto, inventário sem data, servidor ativo (use o status, como `running`)

**Verificado em**:
A data (`AAAA-MM-DD`) em que um humano abriu o oficial daquela seção e confirmou que o recorte do Documento ainda bate.
_Avoid_: último acesso, acessado em, data do pull request

**To-do**:
Trabalho que fecha o intervalo entre o Mapa e o Alvo, inclusive o que se adia de propósito para fora de um Caso, para ele não perder o foco. Cada To-do é um arquivo em `todo/`, com o Padrão a que pertence e a chave do card se houver; o índice [`todo.md`](todo.md) é gerado desses arquivos. A linha do Mapa só carrega o status (`running`, `descontinuado`, `legado`).
_Avoid_: Pendência, lista de To-do no fim do Padrão, Caso, Documento

### Incidente (só se o time usar incidente)

O time que não registra incidente pode apagar esta seção e o [`patterns/incidente.md`](patterns/incidente.md), onde está a regra.

**Caso aberto**:
Caso de incidente que nasce no meio da crise, antes do Documento da conclusão. Vive numa pasta própria com a Passagem até fechar.
_Avoid_: incidente (como tipo de texto), Rascunho

**Passagem**:
Estado do trabalho em curso de um Caso aberto, para a próxima Sessão continuar: fontes, Pendências, pessoas. Sai quando o Caso fecha.
_Avoid_: handoff, Caso, To-do

**Pendência**:
Ação aberta que nasce nas Sessões de um Caso e se resolve dentro dele. Mora na Passagem, não no Caso.
_Avoid_: To-do

### Descoberta

**Etiqueta**:
Metadado do Documento que classifica pelas tecnologias principais do contexto, atravessando as prateleiras.
_Avoid_: tag de recurso de nuvem, tipo de Documento (isso é a prateleira), vendor solto, ferramenta de passagem

**Vínculo**:
Referência de um Documento a outro Documento deste repo.
_Avoid_: wikilink, link oficial do vendor

**Fronteira**:
Os assuntos vizinhos que um Documento nomeia sem cobrir, cada um com Vínculo para o Documento dele (no Padrão, a seção "O que não é este Padrão").
_Avoid_: escopo (o que o Documento cobre)

### Agente

**Sessão**:
Uma conversa com um agente de IA ([Claude Code](https://code.claude.com/docs/en/overview), [Cursor](https://cursor.com/docs) ou outro) que produz ou altera Documento. Termina na Portaria.
_Avoid_: chat, thread (como tipo de texto)

**Workspace**:
O clone aberto na Sessão: o repo dono do Documento que a Sessão vai gravar.
_Avoid_: pasta da sessão, janela (como tipo de texto)

**Ponteiro**:
O trecho no repo operacional que nomeia este repo (`<nome do repo>`) e os ramos do Vigente que o agente deve ler. O artefato é um `AGENTS.md` curto ([`patterns/ponteiro.md`](patterns/ponteiro.md)).
_Avoid_: protocolo copiado em cada repo, skill só na máquina, misturar isso no `CONTEXT.md` do sistema, how-to do time no README do sistema

**Revisão cega**:
Leitura de um Documento, antes do commit, por um agente novo que recebe só o arquivo, quem é o leitor e a checklist, sem a conversa nem a conclusão de quem escreveu. Aponta; não reescreve.
_Avoid_: review (de pull request), revisão do próprio autor, segunda opinião sobre uma decisão

**Ensaio**:
Antes do commit, rodar de verdade, num ambiente real (o mais baixo que o Documento cobre), os comandos que só leem de um Documento, e checar a sintaxe dos que escrevem.
_Avoid_: dry-run, teste (quando o Runbook tem uma fase de teste, ela é o procedimento, não o Ensaio)

**Registro**:
A linha no commit (ou no pull request, com merge squash) que diz as rodadas da Revisão cega e o que o Ensaio rodou ([formato](patterns/revisao-cega.md#escopo-e-rodadas)).
_Avoid_: log, ata

### Árvore de repos

Os termos ficam em inglês, como no [glossário do ai-stack](https://github.com/brunoAge/ai-stack/blob/main/GLOSSARY.md#docs-repos); a explicação é esta. Onde este repo está na árvore: o `LINEAGE.md`.

**Docs template**:
O modelo: este repo antes de preenchido, que o ai-stack guarda em `templates/docs-repo/`. Não é o Molde (o arquivo de uma prateleira).
_Avoid_: esqueleto, repo base

**Parent repo**:
O repo de que este nasceu e para cuja versão ele foi atualizado por último: o ai-stack ou um Template repo. Cada repo tem um só; o arquivo de respostas do copier o grava, e o `LINEAGE.md` o repete. Sempre "Parent repo", nunca "parent" sozinho (no git, é um commit).
_Avoid_: origem, upstream, fonte

**Template repo**:
Repo que só guarda o Docs template, sem Documento, para outros repos nascerem dele (em geral um por organização). Pode ter Org layer.
_Avoid_: repo do meio, hub

**Docs repo**:
Repo com os Documentos de um time, projeto ou pessoa. Nunca é Parent repo de outro.
_Avoid_: vault

**Base stack**:
A stack de IA que o ai-stack define para qualquer um (rules, subagentes, skills, hooks), numa pasta por ferramenta em `bootstrap/` ([Bootstrap](bootstrap/README.md)); o `install.sh` a instala no HOME. Não é o Bootstrap (a prateleira).
_Avoid_: stack do time

**Org layer**:
O que um Template repo acrescenta à Base stack para todos os repos que nascem dele (skills e rules da organização). Vem ligado. Cada peça é obrigatória (`required`) ou opcional (`optional`) no `bootstrap/org-layer.txt` do Template repo; o time pode tirar uma opcional quando o repo nasce.
_Avoid_: stack da empresa, camada compartilhada

**Team layer**:
O que este repo acrescenta para o time: todo arquivo que não existe no mesmo caminho do Parent repo. Fica no repo, em cópia inteira.
_Avoid_: overlay, stack da empresa

**Child repo**:
Repo cujo Parent repo é o repo de que se fala: um Template repo ou Docs repo que nasceu do ai-stack, ou um Docs repo que nasceu de um Template repo. Sempre em par com Parent repo.
_Avoid_: downstream, fork

**Inherited file**:
Arquivo que existe no mesmo caminho do Parent repo, mudado pelo time ou não. A Template update o mantém em dia.
_Avoid_: arquivo base, arquivo do upstream

**Override**:
Inherited file que o time reescreveu. A Template update mescla nele o que mudou no Parent repo e só para onde os dois mexeram nas mesmas linhas.
_Avoid_: fork, customização

**Sibling**:
Repo que nasceu do mesmo Parent repo que outro, com as mesmas respostas e uma cópia única da Team layer dele (`Copied from` no `LINEAGE.md`). Irmãos nunca se atualizam.
_Avoid_: clone, fork

**Document language**:
O idioma em que o agente escreve os Documentos deste repo, escolhido quando o repo nasce (`Document language` no `LINEAGE.md`). O do modelo é o do Template repo; o do chat, a rule de cada pessoa.
_Avoid_: idioma do repo

**Template update**:
Trazer para este repo o que mudou no Parent repo desde a versão gravada, até a última tag dele, só nos Inherited files, com diff e o ok do dono (skill `update-docs-repo`). Só desce.
_Avoid_: sync, pull

**Promotion**:
Levar uma mudança daqui para o Parent repo, num pull request lá, genérica e conferida antes contra o `Never promote` do `LINEAGE.md` (`bootstrap/scripts/nao_sobe.py`). Sobe um nível por vez, e é o único caminho de uma mudança até outro repo.
_Avoid_: backport, upstreaming
