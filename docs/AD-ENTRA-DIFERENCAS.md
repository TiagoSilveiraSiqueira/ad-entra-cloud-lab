# AD DS, Entra ID e Entra Domain Services

Os três serviços compartilham temas de identidade, mas não são nomes diferentes para o mesmo diretório. As capacidades abaixo foram conferidas em documentação oficial Microsoft em **28/11/2026**; os IDs de fonte correspondem a [FONTES.md](FONTES.md).

## Escolher pelo problema

| Serviço | Função principal | Exemplos de uso | Limite importante |
| --- | --- | --- | --- |
| **Active Directory Domain Services — AD DS** | Serviço de domínio autogerenciado com contas, computadores, políticas e autenticação tradicional | Domínio Windows, aplicações LDAP/Kerberos, infraestrutura local ou AD DS hospedado em VMs | A organização administra controladores, DNS, topologia, replicação e operação |
| **Microsoft Entra ID** | Identidade e acesso para aplicações e recursos modernos | Sign-in de Microsoft 365/SaaS, aplicações OIDC/SAML, políticas de acesso e identidades de dispositivos | Não fornece, por si só, um controlador AD DS nem um servidor LDAP tradicional para substituir o domínio |
| **Microsoft Entra Domain Services** | Domínio gerenciado com um subconjunto de recursos AD DS | Aplicação legada em Azure que precisa de domain join, LDAP, Kerberos ou NTLM | Não equivale a uma floresta AD DS administrada integralmente pela organização |

Fontes: **S01, S02**. “Cloud” descreve onde uma solução opera; não transforma automaticamente uma aplicação LDAP em uma aplicação OIDC.

### Sincronização com o domínio gerenciado

O Entra Domain Services recebe sincronização unidirecional de usuários, grupos e hashes compatíveis a partir do Entra ID. Não sincroniza suas alterações de volta ao Entra ID. Políticas de grupo, conteúdo de SYSVOL e computadores do AD DS local não são simplesmente copiados para o domínio gerenciado. Objetos criados em OUs próprias do domínio gerenciado também não retornam ao Entra ID. **S12**.

Os hashes necessários para Kerberos/NTLM no domínio gerenciado têm requisitos específicos. Ter autenticação cloud com PHS não prova, sozinho, que esses requisitos foram atendidos. O laboratório não contém hashes reais nem instruções para alterá-los. **S09, S12**.

## Protocolos: diretório, autenticação e autorização

| Tecnologia | Papel neste contexto |
| --- | --- |
| **LDAP / LDAPS** | Consultar e operar informações de diretório; LDAPS protege o transporte. Não equivale a uma política de acesso cloud |
| **Kerberos** | Autenticação baseada em tickets, comum no domínio AD DS e em aplicações integradas |
| **NTLM** | Mecanismo tradicional presente em cenários legados; sua existência não justifica escolhê-lo para uma aplicação nova |
| **OpenID Connect — OIDC** | Camada de autenticação sobre OAuth 2.0, com ID token para representar o usuário autenticado |
| **OAuth 2.0** | Autorização para acesso a recursos/APIs; um access token não é intercambiável com um ID token |
| **SAML** | Troca de asserções em cenários de autenticação federada e SSO de aplicações |

Fontes: **S01, S02, S11**. O nome “SSO” não identifica sozinho protocolo, origem da identidade, política aplicada ou estado do dispositivo.

## Ingresso de dispositivos

| Estado | O que representa | O que não comprova |
| --- | --- | --- |
| **AD DS domain joined** | Computador ingressado no domínio AD DS | Não comprova registro/join no Entra, compliance ou aplicação de Conditional Access |
| **Microsoft Entra joined** | Dispositivo ingressado no Entra ID, com conta organizacional para sign-in | Não é um computador ingressado simultaneamente no domínio AD DS apenas por esse estado |
| **Microsoft Entra hybrid joined** | Dispositivo ingressado no AD DS local e registrado no Entra ID como hybrid joined | Não elimina dependências locais; a documentação aponta necessidade periódica de conectividade com DCs |
| **Microsoft Entra registered** | Registro de dispositivo no Entra, comum em cenários pessoais/BYOD | Não equivale a Entra join ou hybrid join |

Fontes: **S02, S03, S04**. Entra joined pode acessar recursos locais em cenários compatíveis; por isso, acesso local bem-sucedido também não identifica, sozinho, o tipo de ingresso.

## MFA e Conditional Access

MFA requer fatores adicionais na autenticação aplicável. Conditional Access utiliza sinais, como usuário, aplicação e estado do dispositivo, para decidir controles de acesso; suas políticas são aplicadas após a autenticação de primeiro fator. **S07, S08**.

**MFA no Entra e Conditional Access não equivalem ao logon AD DS local.** Configurar esses controles cloud não acrescenta, por si só, uma etapa MFA ao logon tradicional do domínio. Windows Hello for Business e integrações específicas têm seu próprio desenho e requisitos. Do mesmo modo, um logon local pode usar credenciais em cache e não comprova validação recente por um DC. **S14**.

Não interprete uma solicitação MFA como falha de sincronização sem observar o estágio da autenticação. Não interprete “hybrid joined” como “compliant”: são sinais distintos.

### Licenciamento verificado, sem presumir a licença do leitor

Na fonte **S07**, consultada em 28/11/2026:

- Conditional Access requer **Microsoft Entra ID P1**; a página também informa disponibilidade com Microsoft 365 Business Premium.
- Políticas baseadas em risco de usuário/sign-in requerem **Entra ID Protection**, recurso de **P2**.
- Produtos que interagem com políticas podem requerer licenças próprias; não se deve inferir que P1 cobre todo o desenho.

Esses pontos não comprovam a licença de um tenant, um usuário ou um recurso. Requisitos de cada produto e termos atuais devem ser conferidos antes de um projeto. Este laboratório não faz avaliação contratual nem coleta dados de licenciamento.

## Cloud Sync ou Connect Sync: decisão contextual

Sincronizar objetos e autenticar uma pessoa são processos diferentes.

| Aspecto | Cloud Sync | Connect Sync | Pergunta para decidir |
| --- | --- | --- | --- |
| Arquitetura | Orquestração cloud e agentes de provisionamento locais | Motor e configuração de sincronização administrados pela organização | Quem opera, monitora e mantém os componentes? |
| Continuidade | Suporta múltiplos agentes ativos | Continuidade precisa considerar o desenho dos servidores e procedimentos, incluindo staging quando aplicável | O que acontece se um componente estiver indisponível? |
| Florestas e regras | Suporta florestas desconectadas, com capacidades e limites próprios | Pode atender dependências de regras, relacionamentos e reconciliação que precisam ser avaliadas | Existe requisito crítico não atendido pela alternativa? |
| Dispositivos | A documentação atual suporta device sync para hybrid join, habilitado separadamente | Também suporta sincronização de dispositivos | A capacidade está configurada e o caminho de migração é compatível? |
| Migração | A elegibilidade da ferramenta guiada tem restrições próprias | Pode continuar sendo necessário se houver bloqueador confirmado ou ausência de caminho documentado | Capacidade da plataforma e capacidade da ferramenta foram verificadas separadamente? |

Fontes: **S05, S06, S10**. A Microsoft apresenta Cloud Sync como direção estratégica na documentação atual; isso não transforma todos os ambientes em candidatos imediatos à migração.

**Ponto que mudou:** fontes atuais indicam device sync no Cloud Sync. O guia também informa que a ferramenta guiada de migração lista device sync como bloqueador de migração. Isso não significa que a plataforma não tenha o recurso. Não reutilize uma tabela antiga sem conferir data e cenário.

Não proponha dois mecanismos sincronizando o mesmo escopo sem um projeto de coexistência suportado. Este laboratório compara alternativas; não configura um escopo real.

## PHS ou PTA: outra decisão

| Método | Onde ocorre a validação de senha do sign-in Entra | Dependência relevante | Critério de discussão |
| --- | --- | --- | --- |
| **Password Hash Synchronization — PHS** | No Entra ID, com representação derivada da senha sincronizada; não armazena senha em texto claro | Mudanças de senha/estado precisam chegar ao cloud; não há consulta ao DC para cada validação PHS | Menor dependência local no sign-in, com aceitação do comportamento e do tempo de sincronização |
| **Pass-through Authentication — PTA** | Com validação pelo AD DS através de agentes locais | Agentes, conectividade e DCs precisam estar disponíveis no momento da validação | Necessidade verificada de aplicar estados/políticas locais no sign-in e capacidade de operar a dependência |

Fonte: **S09**. A escolha de Cloud Sync ou Connect Sync não determina, por si só, o método de autenticação. O guia atual informa que PTA pode continuar após migração para Cloud Sync, com configuração administrada separadamente. **S06, S09**.

PHS não impõe imediatamente todo estado de conta local no Entra. PTA também não substitui MFA nem Conditional Access. Se PHS foi preparado como alternativa ao PTA, isso não significa failover automático: a fonte descreve troca de método como um procedimento separado. Este documento não instrui sua execução.

## Registro mínimo de decisão

```text
Problema e público afetado:
Protocolos que as aplicações realmente usam:
Estados de ingresso/compliance dos dispositivos:
Origem e escopo dos objetos:
Dependências de regras, florestas e integração:
Exigências de autenticação e continuidade:
Capacidades e requisitos confirmados nas fontes, com data:
Licenças e permissões ainda não confirmadas:
Alternativas consideradas e motivo:
Evidências necessárias antes de aprovação:
```

Uma decisão bem documentada pode terminar com “ainda falta evidência”. Isso é preferível a escolher uma ferramenta apenas pelo nome.
