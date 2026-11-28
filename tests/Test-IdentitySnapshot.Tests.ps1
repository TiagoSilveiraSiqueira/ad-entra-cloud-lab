Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$script:passedCases = 0
$script:failedCases = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$reviewScript = Join-Path $projectRoot 'scripts/Test-IdentitySnapshot.ps1'
$snapshotFixture = Join-Path $projectRoot 'samples/identity-snapshot.example.json'
$policyFixture = Join-Path $projectRoot 'samples/review-policy.example.json'
$tempRoot = Join-Path $PSScriptRoot ('.tmp-' + [Guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($tempRoot)
$snapshotFile = Join-Path $tempRoot 'snapshot.json'
$policyFile = Join-Path $tempRoot 'policy.json'
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Get-Fixture {
    return (ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($snapshotFixture)))
}

function Get-Policy {
    return (ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($policyFixture)))
}

function Write-TestFiles {
    param($Snapshot, $Policy)
    [IO.File]::WriteAllText($snapshotFile, ($Snapshot | ConvertTo-Json -Depth 16), $utf8)
    [IO.File]::WriteAllText($policyFile, ($Policy | ConvertTo-Json -Depth 16), $utf8)
}

function Invoke-Review {
    param($Snapshot, $Policy = (Get-Policy))
    Write-TestFiles $Snapshot $Policy
    return (& $reviewScript -SnapshotPath $snapshotFile -PolicyPath $policyFile -AsObject)
}

function Assert-True {
    param([bool]$Condition)
    if (-not $Condition) { throw 'Assertion failed.' }
}

function Assert-Equal {
    param($Actual, $Expected)
    if ($Actual -cne $Expected) { throw 'Assertion failed.' }
}

function Assert-Invalid {
    param($Snapshot, $Policy = (Get-Policy), [string]$Marker = 'INVALID_VALUE_NOT_FOR_OUTPUT')
    Write-TestFiles $Snapshot $Policy
    $caught = $false; $message = ''
    try { & $reviewScript -SnapshotPath $snapshotFile -PolicyPath $policyFile -AsObject | Out-Null }
    catch { $caught = $true; $message = $_.Exception.Message }
    Assert-True $caught
    Assert-True ($message -notmatch [regex]::Escape($Marker))
    Assert-True ($message -match 'valores recebidos nao serao exibidos')
}

function Test-Case {
    param([string]$Name, [scriptblock]$Body)
    try {
        & $Body
        $script:passedCases += 1
        Write-Output ('PASS: ' + $Name)
    }
    catch {
        $script:failedCases += 1
        Write-Output ('FAIL: ' + $Name)
    }
}

try {
    Test-Case 'fixture preserves unknown replication and activity' {
        $result = Invoke-Review (Get-Fixture)
        Assert-Equal $result.summary.replication.revisar 1
        Assert-Equal $result.summary.replication.desconhecido 2
        Assert-Equal $result.summary.activity.desconhecido 1
    }

    Test-Case 'enabled old account reviewed and disabled account excluded' {
        $result = Invoke-Review (Get-Fixture)
        $enabled = @($result.activity | Where-Object { $_.account_id -eq 'U-001' })[0]
        $disabled = @($result.activity | Where-Object { $_.account_id -eq 'U-002' })[0]
        Assert-Equal $enabled.status 'revisar'
        Assert-True $enabled.applies
        Assert-Equal $disabled.status 'OK'
        Assert-True (-not $disabled.applies)
        Assert-Equal $disabled.reason_code 'outside-enabled-account-scope'
    }

    Test-Case 'exact timestamp limit accepted and one day above reviewed' {
        $snapshot = Get-Fixture
        $result = Invoke-Review $snapshot
        Assert-Equal (@($result.activity | Where-Object { $_.account_id -eq 'U-004' })[0].status) 'OK'
        $snapshot.accounts[3].last_logon_timestamp_days = 91
        $result = Invoke-Review $snapshot
        Assert-Equal (@($result.activity | Where-Object { $_.account_id -eq 'U-004' })[0].status) 'revisar'
    }

    Test-Case 'absent activity is not approval' {
        $result = Invoke-Review (Get-Fixture)
        $row = @($result.activity | Where-Object { $_.account_id -eq 'U-003' })[0]
        Assert-Equal $row.status 'desconhecido'
        Assert-True ($null -eq $row.last_logon_timestamp_days)
        Assert-True $row.timestamp_is_approximate
    }

    Test-Case 'failure count at policy limit accepted and above reviewed' {
        $snapshot = Get-Fixture; $policy = Get-Policy
        $policy.replication.max_failure_count = 1
        $result = Invoke-Review $snapshot $policy
        Assert-Equal $result.replication[0].status 'OK'
        $snapshot.replication[0].failure_count = 2
        $result = Invoke-Review $snapshot $policy
        Assert-Equal $result.replication[0].status 'revisar'
    }

    Test-Case 'mismatched or absent replication window remains unknown' {
        $snapshot = Get-Fixture
        $result = Invoke-Review $snapshot
        Assert-Equal $result.replication[2].status 'desconhecido'
        Assert-Equal $result.replication[2].reason_code 'window-not-comparable'
        $snapshot.replication[0].PSObject.Properties.Remove('window_minutes')
        $result = Invoke-Review $snapshot
        Assert-Equal $result.replication[0].status 'desconhecido'
    }

    Test-Case 'missing replication collection remains unknown' {
        $snapshot = Get-Fixture
        $snapshot.PSObject.Properties.Remove('replication')
        $result = Invoke-Review $snapshot
        Assert-Equal $result.replication.Count 1
        Assert-Equal $result.replication[0].status 'desconhecido'
    }

    Test-Case 'missing controller record blocks a positive replication result' {
        $snapshot = Get-Fixture
        $snapshot.controllers = @('DC-A')
        $snapshot.replication[0].failure_count = 0
        $result = Invoke-Review $snapshot
        Assert-Equal $result.replication[0].status 'desconhecido'
        Assert-Equal $result.replication[0].reason_code 'controller-record-missing'
    }

    Test-Case 'direct and nested membership include traceable paths' {
        $result = Invoke-Review (Get-Fixture)
        $direct = @($result.privilege_review.memberships | Where-Object { $_.account_id -eq 'U-001' })[0]
        $nested = @($result.privilege_review.memberships | Where-Object { $_.account_id -eq 'U-004' })[0]
        Assert-Equal $direct.association 'direct'
        Assert-Equal ($direct.path -join '>') 'G-001>U-001'
        Assert-Equal $nested.association 'nested'
        Assert-Equal ($nested.path -join '>') 'G-001>G-002>G-003>U-004'
        Assert-True (@($nested.evidence_ids) -contains 'P-001')
    }

    Test-Case 'cycle terminates traversal and marks group unknown' {
        $result = Invoke-Review (Get-Fixture)
        Assert-Equal $result.privilege_review.memberships.Count 3
        Assert-Equal $result.privilege_review.unresolved.Count 1
        Assert-Equal $result.privilege_review.unresolved[0].issue_code 'cycle-detected'
        Assert-Equal ($result.privilege_review.unresolved[0].path -join '>') 'G-001>G-002>G-003>G-002'
        Assert-Equal $result.privilege_review.groups[0].status 'desconhecido'
    }

    Test-Case 'independent nested routes are preserved instead of global visited suppression' {
        $snapshot = Get-Fixture
        $snapshot.groups[0].members = @('G-002', 'G-003')
        $result = Invoke-Review $snapshot
        $paths = @($result.privilege_review.memberships | Where-Object { $_.account_id -eq 'U-003' } | ForEach-Object { $_.path -join '>' })
        Assert-Equal $paths.Count 2
        Assert-True ($paths -contains 'G-001>G-002>U-003')
        Assert-True ($paths -contains 'G-001>G-003>G-002>U-003')
    }

    Test-Case 'unprovided account and privileged group records remain unknown' {
        $snapshot = Get-Fixture; $policy = Get-Policy
        $snapshot.groups[0].members = @('U-099')
        $result = Invoke-Review $snapshot
        Assert-Equal $result.privilege_review.unresolved[0].issue_code 'account-record-missing'
        Assert-Equal $result.privilege_review.groups[0].status 'desconhecido'
        $policy.privileged_groups = @('G-099')
        $result = Invoke-Review $snapshot $policy
        Assert-Equal $result.privilege_review.unresolved[0].issue_code 'group-record-missing'
    }

    Test-Case 'empty account set cannot become approved activity' {
        $snapshot = Get-Fixture; $snapshot.accounts = @()
        $result = Invoke-Review $snapshot
        Assert-Equal $result.activity[0].status 'desconhecido'
        Assert-Equal $result.summary.activity.OK 0
    }

    Test-Case 'extra personal identifier field is invalid without value echo' {
        $snapshot = Get-Fixture
        $snapshot.accounts[0] | Add-Member -NotePropertyName upn -NotePropertyValue 'INVALID_VALUE_NOT_FOR_OUTPUT'
        Assert-Invalid $snapshot
    }

    Test-Case 'unreserved domain and wrong scalar types are invalid' {
        $snapshot = Get-Fixture; $snapshot.domain = 'INVALID_VALUE_NOT_FOR_OUTPUT'
        Assert-Invalid $snapshot
        $snapshot = Get-Fixture; $snapshot.accounts[0].enabled = 'true'
        Assert-Invalid $snapshot
        $snapshot = Get-Fixture; $snapshot.accounts[0].last_logon_timestamp_days = -1
        Assert-Invalid $snapshot
        $snapshot = Get-Fixture; $snapshot.replication[0].failure_count = 0.5
        Assert-Invalid $snapshot
    }

    Test-Case 'undeclared policy limit is invalid' {
        $policy = Get-Policy; $policy.replication.PSObject.Properties.Remove('max_failure_count')
        Assert-Invalid (Get-Fixture) $policy
    }

    Test-Case 'duplicate JSON key rejected before schema review' {
        Write-TestFiles (Get-Fixture) (Get-Policy)
        $text = [IO.File]::ReadAllText($snapshotFile)
        $duplicate = [regex]::Replace($text, '"schema_version"\s*:\s*1', '"schema_version":1,"schema_version":1')
        [IO.File]::WriteAllText($snapshotFile, $duplicate, $utf8)
        $caught = $false
        try { & $reviewScript -SnapshotPath $snapshotFile -PolicyPath $policyFile -AsObject | Out-Null }
        catch { $caught = $true }
        Assert-True $caught
    }

    Test-Case 'oversized JSON rejected without displaying content' {
        Write-TestFiles (Get-Fixture) (Get-Policy)
        [IO.File]::WriteAllText($snapshotFile, ('INVALID_VALUE_NOT_FOR_OUTPUT' * 3000), $utf8)
        $caught = $false; $message = ''
        try { & $reviewScript -SnapshotPath $snapshotFile -PolicyPath $policyFile -AsObject | Out-Null }
        catch { $caught = $true; $message = $_.Exception.Message }
        Assert-True $caught
        Assert-True ($message -notmatch 'INVALID_VALUE_NOT_FOR_OUTPUT')
    }

    Test-Case 'review does not change snapshot or policy files' {
        Write-TestFiles (Get-Fixture) (Get-Policy)
        $beforeSnapshot = [IO.File]::ReadAllText($snapshotFile)
        $beforePolicy = [IO.File]::ReadAllText($policyFile)
        & $reviewScript -SnapshotPath $snapshotFile -PolicyPath $policyFile -AsObject | Out-Null
        Assert-Equal ([IO.File]::ReadAllText($snapshotFile)) $beforeSnapshot
        Assert-Equal ([IO.File]::ReadAllText($policyFile)) $beforePolicy
    }

    Test-Case 'dense graph reaches declared traversal limit without approval' {
        $snapshot = Get-Fixture
        $groups = New-Object 'System.Collections.Generic.List[object]'
        for ($level = 0; $level -lt 13; $level++) {
            for ($side = 0; $side -lt 2; $side++) {
                $id = 'G-' + (1 + $level * 2 + $side).ToString('000')
                $nextMembers = @('U-001')
                if ($level -lt 12) {
                    $nextMembers = @(('G-' + (3 + $level * 2).ToString('000')), ('G-' + (4 + $level * 2).ToString('000')))
                }
                [void]$groups.Add([pscustomobject]@{ id = $id; members = $nextMembers })
            }
        }
        $snapshot.groups = $groups.ToArray()
        $result = Invoke-Review $snapshot
        Assert-Equal $result.privilege_review.groups[0].status 'desconhecido'
        Assert-True (@($result.privilege_review.unresolved | Where-Object { $_.issue_code -eq 'traversal-limit' }).Count -eq 1)
        Assert-True ($result.privilege_review.memberships.Count -le 1000)
    }
}
finally {
    $resolvedTemp = [IO.Path]::GetFullPath($tempRoot)
    $allowedPrefix = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd([IO.Path]::DirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
    if ($resolvedTemp.StartsWith($allowedPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        Remove-Item -LiteralPath $resolvedTemp -Recurse -Force
    }
}

Write-Output ('PowerShell: ' + $PSVersionTable.PSVersion.ToString())
Write-Output ('Passed: ' + $script:passedCases + '; Failed: ' + $script:failedCases)
if ($script:failedCases -gt 0) { exit 1 }
exit 0
