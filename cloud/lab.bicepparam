using './foundation.bicep'

// Parâmetros fictícios para leitura e revisão local. Não implantar neste exercício.
param location = 'brazilsouth'
param virtualNetworkName = 'vnet-identity-lab'
param networkSecurityGroupName = 'nsg-identity-lab'
param subnetName = 'workload-lab'
param virtualNetworkAddressPrefix = '10.42.0.0/16'
param subnetAddressPrefix = '10.42.1.0/24'
param owner = 'fictional-owner'
param environment = 'lab'
param costCenter = 'CC-LAB-001'
