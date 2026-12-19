---
description: Horários em -03 (America/Sao_Paulo); fonte em UTC é convertida antes de escrever.
alwaysApply: true
---
# Horários e fusos

Eu leio em horário de Brasília (America/Sao_Paulo, -03, sem horário de verão). Toda hora em mensagem, comentário, documento e resposta vai em -03.

- Timestamp com `Z` ou `+00:00`, e epoch (como o `timestamp` do log do WAF), é UTC: converta antes de escrever. Costumam vir assim APIs de git hosting e CI (Bitbucket `created_on`, GitHub `created_at`), AWS (CloudTrail, CloudWatch, logs de ALB, WAF e CloudFront) e `kubectl`. Timestamp com outro offset: converta dele para -03.
- Hora mostrada sem fuso (console, print, log de servidor como `/var/log/secure`): confira de onde vem antes de usar. No servidor, `date` mostra o fuso do host.
- Na dúvida, escreva as duas: "13:15 (16:15 UTC)".
- Data em dd/mm. Console em inglês mostra mm/dd: "12/04/2026" é 04/12.
