targetScope = 'resourceGroup'

// Blueprint didático. Nomes, tags e endereços abaixo são fictícios.
// Não implantar neste exercício. Não inclui cargas de trabalho ou credenciais.

@description('Região a revisar no planejamento; por padrão, usa a região do resource group de um eventual contexto autorizado.')
param location string = resourceGroup().location

@description('Nome fictício da VNet. Não identifica uma rede existente.')
@minLength(1)
@maxLength(64)
param virtualNetworkName string = 'vnet-identity-lab'

@description('Nome fictício do NSG associado à única subnet do exemplo.')
@minLength(1)
@maxLength(64)
param networkSecurityGroupName string = 'nsg-identity-lab'

@description('Nome fictício da subnet; não declara função de produção.')
@minLength(1)
@maxLength(64)
param subnetName string = 'workload-lab'

@description('CIDR IPv4 privado RFC1918 proposto. Revisar sobreposição, roteamento e plano de endereçamento antes de qualquer implantação autorizada.')
@minLength(9)
@maxLength(18)
param virtualNetworkAddressPrefix string = '10.42.0.0/16'

@description('CIDR IPv4 privado RFC1918 da subnet, contido na VNet proposta. O tipo string não valida semanticamente o CIDR.')
@minLength(9)
@maxLength(18)
param subnetAddressPrefix string = '10.42.1.0/24'

@description('Identificador de responsabilidade fictício para governança. Não inserir dados pessoais ou internos em exemplos públicos.')
@minLength(1)
@maxLength(128)
param owner string = 'fictional-owner'

@description('Ambiente didático permitido. Estes valores não declaram prontidão para produção.')
@allowed([
  'lab'
  'sandbox'
])
param environment string = 'lab'

@description('Centro de custo fictício para demonstrar rastreabilidade; não é valor financeiro.')
@minLength(1)
@maxLength(64)
param costCenter string = 'CC-LAB-001'

var governanceTags = {
  owner: owner
  environment: environment
  costCenter: costCenter
}

resource foundationNsg 'Microsoft.Network/networkSecurityGroups@2024-05-01' = {
  name: networkSecurityGroupName
  location: location
  tags: governanceTags
  properties: {
    securityRules: [
      {
        name: 'Deny-Internet-Inbound'
        properties: {
          description: 'Lab: bloquear origem Internet no sentido inbound. Revisar fluxos e regras padrão separadamente.'
          priority: 100
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

resource foundationVnet 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: virtualNetworkName
  location: location
  tags: governanceTags
  properties: {
    addressSpace: {
      addressPrefixes: [
        virtualNetworkAddressPrefix
      ]
    }
    subnets: [
      {
        name: subnetName
        properties: {
          addressPrefix: subnetAddressPrefix
          networkSecurityGroup: {
            id: foundationNsg.id
          }
        }
      }
    ]
  }
}

output virtualNetworkId string = foundationVnet.id
output networkSecurityGroupId string = foundationNsg.id
output subnetId string = '${foundationVnet.id}/subnets/${subnetName}'
output region string = location
output privateAddressPlan object = {
  virtualNetwork: virtualNetworkAddressPrefix
  subnet: subnetAddressPrefix
}
output appliedTags object = governanceTags
