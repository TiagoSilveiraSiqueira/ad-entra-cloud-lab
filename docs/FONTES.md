# Fontes oficiais e data de verificação

As páginas abaixo foram consultadas por **HTTP público, sem autenticação**, com resposta **200**, em **28/11/2026 (UTC)**. Elas fundamentam conceitos, não comprovam configuração, licenças ou resultados do leitor.

| ID | Fonte Microsoft | O que fundamenta |
| --- | --- | --- |
| S01 | [Compare Active Directory with Microsoft Entra ID](https://learn.microsoft.com/en-us/entra/fundamentals/compare) | Funções de AD DS/Entra, aplicações tradicionais e modernas, ingresso de dispositivos |
| S02 | [Compare self-managed AD DS, Entra ID and Entra Domain Services](https://learn.microsoft.com/en-us/entra/identity/domain-services/compare-identity-solutions) | Serviços distintos, domínio gerenciado, LDAP/Kerberos/NTLM e cenários modernos |
| S03 | [Microsoft Entra joined devices](https://learn.microsoft.com/en-us/entra/identity/devices/concept-directory-join) | Entra join, sign-in e acesso a recursos locais em cenários compatíveis |
| S04 | [Microsoft Entra hybrid joined devices](https://learn.microsoft.com/en-us/entra/identity/devices/concept-hybrid-join) | AD DS join + estado híbrido no Entra e dependência periódica de acesso a DCs |
| S05 | [What is Microsoft Entra Cloud Sync?](https://learn.microsoft.com/en-us/entra/identity/hybrid/cloud-sync/what-is-cloud-sync) | Orquestração cloud, agentes, sincronização e device sync |
| S06 | [Cloud Sync migration decision guide](https://learn.microsoft.com/en-us/entra/identity/hybrid/cloud-sync/connect-to-cloud-sync-decision-guide) | Comparação de capacidades, critérios de migração e limites da ferramenta guiada |
| S07 | [What is Conditional Access?](https://learn.microsoft.com/en-us/entra/identity/conditional-access/overview) | Sinais, controles, aplicação após primeiro fator e requisitos P1/P2 citados |
| S08 | [How it works: Entra multifactor authentication](https://learn.microsoft.com/en-us/entra/identity/authentication/concept-mfa-howitworks) | Fatores adicionais no sign-in Entra e relação com Conditional Access |
| S09 | [Choose the right authentication method](https://learn.microsoft.com/en-us/entra/identity/hybrid/connect/choose-ad-authn) | PHS/PTA, dependências, estados de conta, continuidade e separação de sync/autenticação |
| S10 | [Configure device sync with Cloud Sync](https://learn.microsoft.com/en-us/entra/identity/hybrid/cloud-sync/device-sync) | Sincronização de computadores, habilitação própria, requisitos e diferença da migração guiada |
| S11 | [OpenID Connect on the Microsoft identity platform](https://learn.microsoft.com/en-us/entra/identity-platform/v2-protocols-oidc) | OIDC sobre OAuth 2.0, autenticação/autorizações e papéis dos tokens |
| S12 | [How synchronization works in Entra Domain Services](https://learn.microsoft.com/en-us/entra/identity/domain-services/synchronization) | Fluxo unidirecional, objetos não sincronizados e hashes compatíveis específicos |
| S13 | [Diagnose AD replication failures](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/diagnose-replication-failures) | Dependências de replicação: rede, DNS, horário, topologia e mecanismo AD DS |
| S14 | [Cached domain logon information](https://learn.microsoft.com/en-us/troubleshoot/windows-server/user-profiles-and-logon/cached-domain-logon-information) | Logon usando informação em cache quando um DC não está disponível |

## Cuidados ao aplicar a documentação

- **Data importa:** Cloud Sync tem capacidades que podem diferir de artigos antigos. A verificação atual encontrou suporte a device sync; não significa que toda migração seja elegível para a ferramenta guiada.
- **Escopo importa:** um guia de um produto não comprova que uma função de outro produto esteja configurada. Um método de autenticação não é sinônimo da ferramenta de sincronização.
- **Requisito não é licença comprovada:** citar P1/P2 descreve a documentação, não a situação contratual de uma organização.
- **Conceito não é implantação:** os diagramas são explicativos. A compilação Bicep e o validador offline não testam sign-in, sincronização ou replicação reais.
- **Fonte não é roteiro de mudança:** páginas oficiais podem conter comandos de configuração. Este laboratório utiliza seus conceitos e não reproduz procedimentos para mudar controles ou ambientes de produção.

## Direitos dos materiais externos

As sínteses e os exercícios deste repositório são autorais. Textos integrais, imagens, exemplos, marcas e demais materiais das fontes externas pertencem aos respectivos titulares e seguem seus próprios direitos e termos. A licença do código ou texto autoral do projeto não relicencia essas publicações.
