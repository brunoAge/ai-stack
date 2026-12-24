# Runbooks

Runbook é o recorte do Vigente que se abre quando a atividade acontece, inclusive problema conhecido. O leitor é o time.

- Um arquivo por atividade, `runbooks/<atividade>.md`. Copie [`modelo-simples.md`](modelo-simples.md) para uma fase só (Antes, Passos, Conferir, Voltar atrás, Histórico), ou [`modelo-em-fases.md`](modelo-em-fases.md) para várias fases ou passo que não volta: variáveis no início, Go/No-go por fase, histórico em apêndice.
- Passo fora do git tem console e CLI com o mesmo efeito; mudança que entra por git vai por pull request ([`patterns/agentes.md`](../patterns/agentes.md#runbook)).
- Etiqueta e Vínculo: [`patterns/agentes.md`](../patterns/agentes.md#etiqueta-e-vínculo).
- Antes do commit: o [Caminho mínimo](../AGENTS.md#caminho-mínimo); se o time liga, Revisão cega com a checklist de Runbook e Ensaio ([`patterns/revisao-cega.md`](../patterns/revisao-cega.md), [`patterns/agentes.md`](../patterns/agentes.md#ensaio)).
- Depois de executar: uma linha no Histórico (data, ambiente, resultado, card) e, se conferiu o oficial, o `Verificado em`. O passo que não bateu se corrige no Runbook, no mesmo dia.
- Imagem ou outro arquivo do Runbook: em `runbooks/anexos/<runbook>/` ([Anexos](../patterns/agentes.md#anexos)). Comando, saída e config vão em bloco de código, não em imagem.
