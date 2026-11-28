# Arquitetura conceitual e limites

Os diagramas representam opções de desenho, não recursos implantados. O laboratório usa snapshots fictícios e revisão de código declarativo. Conceitos e capacidades estão fundamentados nas [fontes oficiais](FONTES.md), verificadas em 28/11/2026.

## Separar os planos de identidade

```mermaid
flowchart TB
  subgraph local["AD DS autogerenciado — conceitual"]
    pc["Windows ingressado no domínio"]
    ad["AD DS, DNS e replicação"]
    legacy["Aplicação legada local"]
    pc -->|"Logon de domínio"| ad
    legacy -->|"LDAP / Kerberos"| ad
  end
  subgraph sync["Alternativas de sincronização — escolher o caminho adequado"]
    cs["Cloud Sync: agentes e orquestração cloud"]
    ec["Connect Sync: motor de sincronização"]
  end
  ad --> cs
  ad --> ec
  cs --> entra["Microsoft Entra ID"]
  ec --> entra
  entra --> access["MFA e Conditional Access, quando aplicáveis"]
  access --> modern["Aplicação moderna OIDC / SAML"]
  entra -->|"Sincronização unidirecional específica"| ds["Microsoft Entra Domain Services — opcional"]
  azurelegacy["Aplicação legada em Azure"] -->|"LDAP / Kerberos / domain join"| ds
```

As duas alternativas de sync estão desenhadas para comparação. Não significam que o mesmo escopo deve ser sincronizado por ambas.

**AD DS local:** contas de domínio, controladores, DNS e replicação têm dependências e operação próprias. **Entra ID:** autenticação e acesso cloud têm sinais e políticas próprios. **Entra Domain Services:** atende necessidades de domínio gerenciado e não representa cópia integral da floresta local. Fontes **S01, S02, S12**.

GPOs e computadores locais não migram automaticamente para Domain Services através da sincronização de identidades. Um dispositivo hybrid joined no Entra também não está automaticamente ingressado nesse domínio gerenciado.

## Sincronização não é validação de senha

```mermaid
flowchart LR
  user["Usuário acessando aplicação Entra"] --> entra["Microsoft Entra ID"]
  entra -->|"Alternativa PHS"| phs["Validação cloud com hash sincronizado"]
  entra -->|"Alternativa PTA"| agent["Agente de autenticação"]
  agent --> ad["AD DS: validação local"]
  phs --> controls["Controles cloud aplicáveis"]
  ad --> controls
  controls --> app["Resultado do sign-in da aplicação"]
```

Este é um diagrama lógico simplificado, não uma especificação de troca de mensagens ou um roteiro de implantação. PHS/PTA e Cloud Sync/Connect Sync são escolhas diferentes; requisitos e configuração devem ser avaliados separadamente. **S06, S09**.

No PHS, o tempo de sincronização importa para mudanças recentes. No PTA, disponibilidade de agentes, DCs e conectividade importa na validação. Um status “sync saudável” não comprova que todas as autenticações cloud vão funcionar.

## Fundação Azure declarativa

`cloud/foundation.bicep` é o ponto de partida declarativo da entrega: uma VNet com subnet e NSG, além de tags e outputs para revisão. A compilação local e seus artefatos estão registrados em [GOVERNANCA-CLOUD.md](GOVERNANCA-CLOUD.md). Consulte também [USO-SCRIPTS.md](USO-SCRIPTS.md). Não há implantação de assinatura nos exercícios.

Uma fundação Azure não cria automaticamente uma identidade híbrida funcional. A integração exige requisitos de aplicativos, escopo, protocolos, desenho de autenticação, sincronização e validação operacional. Compilar Bicep também não confirma permissões ou comportamento de recursos reais.

## O que um snapshot permite concluir

| Evidência | Permite observar | Não confirma sozinha |
| --- | --- | --- |
| Resultado do logon local | Uma tentativa de logon teve o resultado registrado | Validação online por DC, disponibilidade cloud ou MFA Entra |
| Estado de sincronização | Resultado e momento do processo observado | Inclusão de um usuário no escopo ou sucesso de seu sign-in |
| Estado de ingresso do dispositivo | Estado registrado no recorte | Compliance ou atendimento de toda política de acesso |
| Última replicação bem-sucedida | Um marco de tempo de um parceiro/escopo | Falha atual sem conhecer intervalo, topologia, origem e coleta |
| Consulta DNS | Resultado de uma pergunta a um resolvedor | Saúde de todo DNS, de todos os DCs ou de toda a replicação |
| Regra didática do validador | Compatibilidade com o critério configurado no exemplo | Diagnóstico causal ou regra universal para produção |

## Decidir e comunicar

Para cada alternativa, registre:

1. Necessidade do serviço e protocolos necessários.
2. Dependências de disponibilidade e de gerenciamento.
3. Capacidades verificadas, limitações e licenças ainda pendentes.
4. Evidências e critérios para um teste em ambiente autorizado.
5. Quem revisa e qual decisão permanece pendente.

O [caso de desenho híbrido](CASOS.md#caso-03--desenho-de-integração-híbrida) exemplifica esse registro sem propor uma mudança real.
