# Usar o revisor offline de identidade

O [Test-IdentitySnapshot.ps1](../scripts/Test-IdentitySnapshot.ps1) compara um JSON escolhido com uma política declarada. Ele prepara indicadores e caminhos de associação para revisão humana. O exemplo usa somente IDs fictícios e o domínio reservado `lab.example.test`.

O script não usa o módulo ActiveDirectory, LDAP, Microsoft Graph ou Azure. Não consulta a máquina, coleta dados, lê outros arquivos indicados no JSON, altera contas ou grava um relatório. A saída representa somente o snapshot fornecido; ela não aprova um ambiente.

## Executar o exemplo

Na raiz do repositório, com PowerShell 7:

```powershell
pwsh -NoProfile -File ./scripts/Test-IdentitySnapshot.ps1 `
  -SnapshotPath ./samples/identity-snapshot.example.json `
  -PolicyPath ./samples/review-policy.example.json
```

No Windows PowerShell 5.1:

```powershell
powershell -NoProfile -File ./scripts/Test-IdentitySnapshot.ps1 `
  -SnapshotPath ./samples/identity-snapshot.example.json `
  -PolicyPath ./samples/review-policy.example.json
```

Para receber um objeto na sessão atual, sem transformar o resultado em texto JSON:

```powershell
$review = & ./scripts/Test-IdentitySnapshot.ps1 `
  -SnapshotPath ./samples/identity-snapshot.example.json `
  -PolicyPath ./samples/review-policy.example.json `
  -AsObject

$review.summary | ConvertTo-Json -Depth 5
```

Os dois caminhos são escolhas explícitas. O programa lê somente esses arquivos. Não há destino de exportação, credencial, conexão ou descoberta de domínio.

## Saída observada com os arquivos incluídos

O resumo abaixo foi obtido na execução local do exemplo:

```json
{
  "replication": {"OK": 0, "revisar": 1, "desconhecido": 2},
  "activity": {"OK": 2, "revisar": 1, "desconhecido": 1},
  "privileged_groups": {"OK": 0, "revisar": 0, "desconhecido": 1}
}
```

O resultado completo inclui `reason_code`, valores fornecidos, limites da política e `evidence_ids`. Esses IDs apontam para o snapshot, a observação ou conta e a política, por exemplo `S-001`, `R-001` e `P-001`.

| Elemento fictício | Resultado | Motivo |
|---|---|---|
| `R-001` | `revisar` | Uma falha em 60 minutos ultrapassa a meta declarada de zero |
| `R-002` | `desconhecido` | Não há contagem de falhas fornecida |
| `R-003` | `desconhecido` | A janela de 30 minutos não é comparável à meta para 60 minutos |
| `U-001` | `revisar` | Conta habilitada com idade aproximada de timestamp de 120 dias, acima do limite de 90 |
| `U-002` | `OK`, com `applies: false` | Conta desabilitada, fora do critério de contas habilitadas |
| `U-003` | `desconhecido` | Conta habilitada sem idade de timestamp informada |
| `U-004` | `OK` | Idade de 90 dias está exatamente no limite declarado |
| `G-001` | `desconhecido` | Há três caminhos conhecidos para contas, mas também um ciclo no grafo |

`OK` significa apenas que o critério específico não foi acionado pelos dados disponíveis. Não significa conta necessária, acesso apropriado, AD saudável ou ambiente seguro. No caso de `U-002`, ele representa exclusão do escopo, e não aprovação de atividade.

## Regras de revisão

### Replicação

A política declara uma janela e um máximo de falhas. A comparação é feita somente quando contagem, janela e registros dos controladores estão disponíveis. Uma janela diferente produz `desconhecido`; o programa não extrapola falhas nem normaliza observações de períodos distintos.

Com janela comparável, `failure_count > max_failure_count` resulta em `revisar`. O limite exato resulta em `OK` para esse critério. Coleção ausente ou vazia, métrica ausente ou controlador não fornecido continuam desconhecidos.

O campo é uma observação fornecida ao laboratório. O script não executa verificações de replicação, não usa `repadmin` e não interpreta códigos reais de erro do AD.

### Atividade de contas habilitadas

`last_logon_timestamp_days` representa a idade aproximada de um timestamp fornecido. `lastLogonTimestamp` não é uma prova exata de último uso: atualização e replicação do atributo tornam essa interpretação aproximada. O script não converte a observação em conclusão de abandono da conta.

Para contas habilitadas, idade acima do limite gera apenas `revisar`; idade ausente gera `desconhecido`. A política não aciona esse critério para contas desabilitadas, identificado por `applies: false`. Nenhuma conta é desabilitada, excluída ou alterada.

### Associação privilegiada direta e nested

A política informa quais IDs de grupos devem ser revisados. A partir de cada grupo, o script percorre associações declaradas entre grupos e contas. Um caminho com um grupo e uma conta é `direct`; um caminho com grupos intermediários é `nested`.

No exemplo, são preservados estes caminhos:

```text
G-001 > U-001                         direct
G-001 > G-002 > U-003                 nested
G-001 > G-002 > G-003 > U-004         nested
```

Cada associação conhecida fica como `revisar`, inclusive se uma conta estiver desabilitada: a existência da associação pode merecer conferência independentemente da regra de atividade.

O ciclo `G-001 > G-002 > G-003 > G-002` aparece em `unresolved` com `cycle-detected`. A prevenção de ciclos usa o caminho atual, preservando rotas independentes que passam pelo mesmo grupo. Registros de grupos ou contas ausentes produzem caminhos desconhecidos; não são considerados ausência comprovada de associação.

Há limites por grupo raiz de 5.000 visitas e 1.000 caminhos de revisão, além de um registro de aviso quando o limite é atingido. Ao interromper a travessia, o grupo fica `desconhecido`, sem fingir uma enumeração completa.

O grafo não calcula acesso efetivo, ACLs, SIDHistory, trusts, delegação, grupos dinâmicos ou elegibilidade/ativação de funções no Entra PIM. Ele também não confirma que um grupo seja privilegiado: essa seleção vem da política do laboratório.

## Contrato dos arquivos

Use os arquivos em [samples](../samples/identity-snapshot.example.json) como ponto de partida. Cada arquivo aceita até 64 KiB de JSON UTF-8. Campos extras, nomes de campo com caixa incorreta, chaves JSON repetidas e estruturas com mais de 16 níveis são rejeitados. Valores inválidos não são reproduzidos na mensagem de erro.

O snapshot exige `schema_version`, `snapshot_id`, `domain`, `controllers`, `accounts` e `groups`; `replication` é opcional. Os dados precisam seguir os formatos abaixo:

| Campo/coleção | Contrato |
|---|---|
| Versão | `schema_version: 1` |
| Domínio | Exatamente `lab.example.test` |
| Snapshot/política | `S-001` e `P-001`, com três dígitos |
| Controladores | Até 10 IDs como `DC-A`, com uma a três letras maiúsculas |
| Contas | Até 100 registros com `id: U-001` e `enabled` booleano |
| Idade do timestamp | `last_logon_timestamp_days` opcional ou `null`; inteiro de 0 a 36.500 |
| Grupos | Até 40 registros com `id: G-001` e `members`, até 40 IDs de contas/grupos |
| Replicação | Até 100 registros com `id: R-001`, `source` e `target` distintos |
| Falhas | `failure_count` opcional ou `null`; inteiro de 0 a 1.000.000 |
| Janela | `window_minutes` opcional ou `null`; inteiro de 1 a 10.080 |

IDs precisam ser únicos em suas coleções. Uma referência com formato válido pode não ter seu registro no snapshot; nesse caso ela permanece desconhecida. Os limites numéricos controlam a entrada do exercício, e não definem boas práticas operacionais universais.

A [política do exemplo](../samples/review-policy.example.json) exige os limites de replicação, o limite de idade e uma lista de 1 a 10 grupos privilegiados. Um limite ausente é uma política inválida, e não uma autorização para aprovar resultados. Ajuste as metas deliberadamente em uma cópia de laboratório.

Na execução como comando, uma entrada inválida retorna JSON com `status: erro`, mensagem geral e código de saída 2. Com `-AsObject`, o script lança uma exceção com a mesma mensagem geral, para que outro script possa tratá-la.

O schema rejeita campos como nomes pessoais, UPN, SID, senha e token. Isso **não garante pseudonimização, anonimização ou autorização de uso**: um grafo e suas métricas podem revelar informações por correlação mesmo com IDs substituídos. Os arquivos incluídos são integralmente fictícios. Não coloque snapshots internos ou identificadores reais neste repositório.

## Testes executados

O [test runner PowerShell](../tests/Test-IdentitySnapshot.Tests.ps1) é autocontido, sem Pester ou dependências:

```powershell
pwsh -NoProfile -File ./tests/Test-IdentitySnapshot.Tests.ps1
powershell -NoProfile -File ./tests/Test-IdentitySnapshot.Tests.ps1
```

Foram executados **20 casos em PowerShell 7** e **20 casos em Windows PowerShell 5.1**, todos aprovados. A execução do exemplo também foi conferida nas duas versões. Isso valida a lógica do laboratório, não comportamento de um domínio AD ou tenant Entra. Não são publicados identificadores ou detalhes da máquina usada na revisão.

Os casos exercitam limites exatos, conta habilitada/desabilitada, métrica ausente, janela não comparável, associação direta/nested, rotas independentes, ciclos, registros ausentes, travessia limitada, dados inválidos e preservação dos arquivos de entrada. O runner cria somente arquivos fictícios temporários dentro de `tests/` e remove sua própria pasta após verificar o destino.
