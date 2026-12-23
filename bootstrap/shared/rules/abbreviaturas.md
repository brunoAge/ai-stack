---
description: Em prosa, evite jargão abreviado; se usar, expanda entre parênteses na primeira ocorrência.
alwaysApply: true
---
# Abreviaturas

Em chat, review, comentário de PR e explicação: não use abreviatura específica do domínio (serviço AWS, padrão de plataforma, sigla interna) sem o significado.

Na primeira ocorrência, escreva a forma curta e o significado entre parênteses. Depois pode repetir só a sigla.

```
❌ o pod lê o bucket via IRSA
✅ o pod lê o bucket via IRSA (IAM Roles for Service Accounts)

❌ se o tópico ainda não existe no MSK
✅ se o tópico ainda não existe no MSK (Amazon Managed Streaming for Apache Kafka)
```

Não expanda: identificador de código, nome de resource, chave de chamado, path. Siglas do dia a dia (PR, AWS, IAM) podem ficar sem parênteses.
