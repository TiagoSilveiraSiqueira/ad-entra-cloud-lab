# Governança cloud: decisões pequenas e verificáveis

Este blueprint demonstra como registrar decisões de rede, responsabilidade e revisão em código. É um exercício local e fictício: não declara experiência em produção, adoção empresarial ou resultados operacionais.

O arquivo [foundation.bicep](../cloud/foundation.bicep) tem escopo `resourceGroup` e descreve uma VNet com uma subnet e um NSG associado. A compilação produz [foundation.json](../cloud/foundation.json), sem criar recursos ou exigir conta Azure. O exemplo [lab.bicepparam](../cloud/lab.bicepparam) usa nomes, tags e endereços fictícios; sua compilação está em [lab.parameters.json](../cloud/lab.parameters.json).

**Não implantar neste exercício.** A revisão realizada foi de fonte, compilação e contrato do JSON. Não houve conexão a subscription, Azure ou Microsoft Graph, nem alteração de rede da máquina.

## Decisões do blueprint

| Decisão | Implementação | Limite a considerar |
|---|---|---|
| Escopo delimitado | `targetScope = 'resourceGroup'`; dois recursos | Não cria organização, subscriptions ou estrutura de gestão |
| Plano privado fictício | VNet `10.42.0.0/16`, subnet `10.42.1.0/24`, ambos RFC1918 | Os defaults são verificados; outros CIDRs exigem revisão de validade, contenção e sobreposição |
| Responsabilidade explícita | Tags `owner`, `environment`, `costCenter` iguais na VNet e no NSG | Tags não aplicam autorização, orçamento ou rateio automático |
| Controle de entrada | Regra `Deny-Internet-Inbound`, prioridade 100, origem `Internet`, direção `Inbound`, ação `Deny`, qualquer porta/protocolo | A service tag delimita endereços; não substitui autenticação, desenho de fluxo ou controles de aplicação |
| Associação rastreável | A subnet referencia o ID do NSG; Bicep gera a dependência | A eficácia de um fluxo real não foi testada |
| Outputs para revisão | IDs de VNet/NSG/subnet, região, plano de endereços e tags | São expressões do template; não comprovam recursos existentes |

Os parâmetros possuem descrições; `environment` aceita apenas `lab` ou `sandbox`. `owner = fictional-owner` e `costCenter = CC-LAB-001` identificam o exemplo. O centro de custo é uma etiqueta fictícia, não um preço ou custo medido. O campo de região no exemplo é `brazilsouth`; ele não afirma disponibilidade de recursos em uma conta específica.

As restrições de tipo e tamanho do Bicep não validam semanticamente um CIDR. Os testes locais verificam os endereços de exemplo e a contenção da subnet na VNet; não analisam um inventário de redes ou qualquer conectividade existente.

## NSG e fluxos precisam ser revisados juntos

O NSG contém uma regra customizada que nega entrada com origem `Internet`. Essa regra explicita uma decisão do laboratório. O NSG também tem regras padrão do Azure, que não aparecem como recursos customizados neste JSON.

Bloquear entrada da Internet não equivale a bloquear saída. A documentação Microsoft descreve a regra padrão `AllowInternetOutBound`; este blueprint não define regras customizadas de egress. Também é necessário considerar tráfego entre redes, regras padrão, rotas e serviços de plataforma. Um NSG não substitui desenho de fluxo, segurança de aplicação ou políticas de identidade.

Antes de propor permissões, uma revisão de arquitetura deve registrar para cada fluxo: origem, destino, protocolo/porta, finalidade, papel responsável e evidência que justifica a necessidade. Alterações precisam ser avaliadas em conjunto com DNS, roteamento e controles de identidade apropriados ao caso. Nada disso foi configurado ou validado em um ambiente real neste exercício.

O blueprint não contém VM, IP público ou credenciais. Ele não provisiona AD DS, sincronização com Entra ID, políticas de acesso, firewall, conectividade híbrida, DNS, observabilidade ou gestão de orçamento. Esses componentes exigem decisões próprias e não podem ser inferidos da presença de uma VNet e um NSG.

**Não é uma landing zone completa.** A orientação de Azure landing zones abrange áreas como identidade, organização de recursos, conectividade, segurança, gestão e governança. Este código aborda apenas uma base pequena de rede e a identificação de responsabilidade por tags.

## Fluxo de revisão e planejamento

1. **Definir o caso de uso.** Registrar o objetivo do laboratório, limites e informações ainda ausentes. Descrever necessidades de identidade e rede sem usar dados internos no exemplo público.
2. **Revisar endereçamento e fluxos.** Checar RFC1918, contenção, sobreposição e requisitos de comunicação. Não assumir que endereços privados comprovam isolamento ou segurança.
3. **Compilar com versão fixada.** Revisar o Bicep e o diff do JSON gerado. A compilação detecta problemas da linguagem e das referências de tipos; não comprova aceitação por um ambiente Azure ou correção de políticas organizacionais.
4. **Executar os testes locais.** Conferir tipos e contagem de recursos, ausência dos recursos/atributos proibidos neste exemplo, tags, associação, regra de entrada, parâmetros e outputs. Esses checks não simulam tráfego nem substituem a compilação real.
5. **Planejar custos hipotéticos.** Usar o [Cloud FinOps Toolkit](https://github.com/TiagoSilveiraSiqueira/cloud-finops-toolkit) para documentar hipóteses, unidades e cenários antes de adicionar serviços. Não apresentar um cenário como cobrança Azure observada. As tags deste blueprint não criam um orçamento ou limite de gasto.
6. **Registrar pendências.** Qualquer futura avaliação em um ambiente precisa de escopo, permissões e revisão próprios. A operação `what-if` descrita pela Microsoft depende de um contexto Azure autorizado e não foi executada aqui. Este exercício encerra na revisão local, sem implantação.

## Compilação realizada

Não havia Bicep CLI disponível no PATH ou no caminho usual de binário da Azure CLI. Foi obtido **somente o executável portátil** do projeto oficial [Azure/bicep, release v0.49.2](https://github.com/Azure/bicep/releases/tag/v0.49.2), fora do repositório e sem instalação global.

- Versão informada pelo executável: **Bicep CLI version 0.49.2 (b34271ac51)**.
- Versão registrada no JSON: **0.49.2.45890**.
- Binário oficial Windows x64: [bicep-win-x64.exe](https://github.com/Azure/bicep/releases/download/v0.49.2/bicep-win-x64.exe).
- SHA-256 calculado e comparado com o digest do asset no release oficial: `acfff0453c9bcf442aa97103acbcd845ef366634e6ea2a2ba5734514409ce9c3`.
- Local utilizado nesta revisão: `review-local/tools/bicep-v0.49.2-win-x64.exe`, em pasta externa ao checkout do laboratório.

Os comandos abaixo foram executados a partir da raiz do laboratório. Em outro checkout, ajuste apenas o caminho para o compilador portátil oficial:

```powershell
$bicepCompiler = '../review-local/tools/bicep-v0.49.2-win-x64.exe'
& $bicepCompiler --version
& $bicepCompiler build cloud/foundation.bicep --outfile cloud/foundation.json --no-restore
& $bicepCompiler build-params cloud/lab.bicepparam --outfile cloud/lab.parameters.json --no-restore
python -m unittest discover -s tests -p test_cloud_template.py -v
```

As duas compilações concluíram com código de saída 0, sem diagnósticos. O template gerado contém dois recursos e nove parâmetros. Dez testes sobre os artefatos compilados passaram no Python 3.13; o código dos testes usa apenas a biblioteca padrão e sintaxe compatível com Python 3.10+.

A compilação não acessou uma subscription. Os IDs nos outputs continuam como expressões ARM. Os testes verificam condições estáticas desse artefato; seus resultados não demonstram implantação, conectividade ou postura de segurança em produção.

## Fontes verificadas

Links Microsoft e do projeto FinOps verificados por resposta HTTP 200 em **28 de novembro de 2026**. A versão e o digest do compilador foram consultados no release oficial do repositório Azure/bicep.

- [Visão geral de Bicep](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/overview): linguagem declarativa e geração de templates ARM.
- [Comandos da Bicep CLI](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/bicep-cli): compilação e arquivos de parâmetros.
- [Referência VNet — API 2024-05-01](https://learn.microsoft.com/en-us/azure/templates/microsoft.network/2024-05-01/virtualnetworks): estrutura do recurso e da subnet.
- [Referência NSG — API 2024-05-01](https://learn.microsoft.com/en-us/azure/templates/microsoft.network/2024-05-01/networksecuritygroups): regras e propriedades utilizadas.
- [Network security groups](https://learn.microsoft.com/en-us/azure/virtual-network/network-security-groups-overview): regras padrão, prioridades e avaliação de tráfego.
- [Tags em recursos Azure](https://learn.microsoft.com/en-us/azure/azure-resource-manager/management/tag-resources): organização e limites das tags.
- [Azure landing zones](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/landing-zone/): áreas de desenho que excedem este blueprint.
- [What-if com Bicep](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/deploy-what-if): prévia de alterações em contexto autorizado; não realizada neste laboratório.
