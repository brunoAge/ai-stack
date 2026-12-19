# ADR

Decisões de plataforma do time. Quando gravar um ADR (os três testes): [`patterns/agentes.md`](../patterns/agentes.md#adr).

- Arquivo `NNNN-<slug>.md`, numerado em sequência a partir de `0001`. Copie [`0000-modelo.md`](0000-modelo.md).
- Título no presente, dizendo a decisão. Prosa curta: contexto, decisão, o que se descartou e por quê.
- ADR não se reescreve. Decisão nova que troca a antiga é um ADR novo que cita o antigo; o antigo ganha uma linha no topo: `Substituído por [ADR NNNN](NNNN-<slug>.md).`
- ADR de um sistema mora em `docs/adr/` no repo do sistema, não aqui.
- Sem Etiqueta, salvo se o ADR afirma um produto.

Primeiro ADR comum num repo como este: "Canônicos de sistema ficam no sistema" (a regra de [`patterns/documentacao.md`](../patterns/documentacao.md#alvo), se o time quiser o trade-off registrado).
