![AD, Entra ID e Cloud: identidade, diagnóstico e governança](assets/banner.svg)

# AD, Entra ID e Cloud Lab

[![Validação do laboratório](https://github.com/TiagoSilveiraSiqueira/ad-entra-cloud-lab/actions/workflows/validate.yml/badge.svg)](https://github.com/TiagoSilveiraSiqueira/ad-entra-cloud-lab/actions/workflows/validate.yml)

Identidade híbrida explicada com evidências, documentação e código declarativo. Um laboratório para compreender **Active Directory Domain Services**, **Microsoft Entra ID** e **Microsoft Entra Domain Services**, avaliar alternativas e comunicar decisões técnicas.

Criado por [Tiago Silveira Siqueira](https://github.com/TiagoSilveiraSiqueira), com foco em supervisão de TI, infraestrutura e cloud. Os casos são fictícios e não representam uma implantação, certificação ou resultado de uma organização.

**Os exemplos usam somente dados fictícios.** Nenhum AD, tenant, conta, inventário ou registro de uma empresa foi consultado para este laboratório. As páginas Microsoft são referências técnicas.

## O que você encontra

| Trilha | Entrega |
| --- | --- |
| [AD e Entra: diferenças](docs/AD-ENTRA-DIFERENCAS.md) | Serviços, protocolos, ingresso de dispositivos, sincronização e autenticação |
| [Arquitetura](docs/ARQUITETURA.md) | Diagramas conceituais, limites e registro de decisões |
| [Casos práticos](docs/CASOS.md) | Login local/cloud, replicação/DNS e desenho híbrido com evidências incompletas |
| [Uso dos scripts](docs/USO-SCRIPTS.md) | Validação offline dos snapshots fictícios e instruções de revisão do código declarativo |
| [Governança cloud](docs/GOVERNANCA-CLOUD.md) | Fundação de rede, tags, limites e evidência de compilação do Bicep |
| [Fontes verificadas](docs/FONTES.md) | Documentação pública oficial Microsoft e data de consulta |

## Comece em cerca de 10 minutos

1. Leia a primeira tabela de [diferenças](docs/AD-ENTRA-DIFERENCAS.md). AD DS, Entra ID e Entra Domain Services atendem a necessidades distintas.
2. Abra [o caso de login local que funciona e aplicação cloud que falha](docs/CASOS.md#caso-01--login-local-funciona-aplicação-cloud-falha). Separe o que está confirmado do que ainda precisa de evidência.
3. Siga [USO-SCRIPTS.md](docs/USO-SCRIPTS.md) para analisar os arquivos de snapshot e política fictícios disponíveis em `samples/`. O validador trabalha com arquivos locais, não com seu domínio ou tenant.
4. Compare o resultado com os critérios do caso. Um alerta produzido por uma regra didática não confirma a causa de um incidente.
5. Leia o [diagrama de arquitetura](docs/ARQUITETURA.md) e registre qual informação falta antes de escolher uma solução.

O tempo é uma referência para o primeiro exercício, não uma medição de desempenho.

## Cloud como código

`cloud/foundation.bicep` descreve uma fundação Azure para revisão. O blueprint foi compilado localmente em `cloud/foundation.json`, junto dos parâmetros do laboratório, sem implantação em uma assinatura. A [documentação de governança](docs/GOVERNANCA-CLOUD.md) registra versão do compilador, artefatos e limites da revisão.

Compilação verifica a estrutura declarativa e produz um artefato para revisão. Não comprova disponibilidade de recursos, permissões, licenças, custo, autenticação funcional ou adequação de uma arquitetura em produção. Consulte [USO-SCRIPTS.md](docs/USO-SCRIPTS.md) para os requisitos e a evidência de validação registrada na entrega.

## Como conectar técnica e supervisão

- **Investigar com contexto:** registrar horário, origem, escopo e limitações de cada evidência.
- **Decidir com critérios:** comparar dependências, continuidade, protocolos e requisitos antes de escolher uma tecnologia.
- **Documentar para o time:** explicar próximos passos, pendências e critérios de conclusão.
- **Revisar uso de IA:** utilizar a IA para organizar informações e apontar lacunas, com verificação humana das conclusões.

Os documentos não fornecem instruções de mudança direta em produção, alteração de autenticação ou desvio de controles. Nenhuma senha, token, domínio real, identidade de tenant ou informação interna é necessária para executar os exemplos.

## Um ponto importante da documentação atual

Fontes verificadas em **28/11/2026** indicam suporte a sincronização de dispositivos para hybrid join também no Cloud Sync, mediante configuração própria. Capacidade da plataforma e elegibilidade da ferramenta guiada de migração são questões diferentes. Da mesma forma, escolher Cloud Sync ou Connect Sync não determina, por si só, se a validação de senha usa PHS ou PTA. Veja as [diferenças e condições](docs/AD-ENTRA-DIFERENCAS.md).

## Validação e contribuição

O revisor foi exercitado em 20 casos de teste, tanto em Windows PowerShell 5.1 quanto em PowerShell 7. O blueprint e os parâmetros foram compilados com Bicep 0.49.2, e dez testes verificaram os artefatos resultantes. Esses checks usam exclusivamente os arquivos fictícios do repositório e não acessam ou alteram ambientes.

A [automação](.github/workflows/validate.yml) repete a revisão de identidade e a compilação, com testes cloud em Python 3.10 e 3.13. Veja [USO-SCRIPTS.md](docs/USO-SCRIPTS.md), [GOVERNANCA-CLOUD.md](docs/GOVERNANCA-CLOUD.md) e [CONTRIBUTING.md](CONTRIBUTING.md).

## Fontes e direitos

O texto é autoral e as fontes estão em [FONTES.md](docs/FONTES.md). Código e conteúdo autoral sob [licença MIT](LICENSE). Publicações, imagens, marcas e materiais externos permanecem sujeitos aos direitos e termos dos respectivos titulares.
