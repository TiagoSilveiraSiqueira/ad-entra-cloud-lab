[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$SnapshotPath,
    [Parameter(Mandatory = $true)][string]$PolicyPath,
    [switch]$AsObject
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$invalidMessage = 'Entrada ou politica invalida. Use o schema de laboratorio e limites documentados; valores recebidos nao serao exibidos.'

function Stop-InvalidInput {
    throw 'Invalid laboratory input.'
}

function Test-UniqueJsonKeys {
    param([string]$Text)
    $stack = New-Object 'System.Collections.Generic.List[object]'
    $tokens = [regex]::Matches($Text, '"(?:\\.|[^"\\])*"|[{}\[\]:,]')
    foreach ($token in $tokens) {
        $value = $token.Value
        if ($value -eq '{' -or $value -eq '[') {
            if ($stack.Count -ge 16) { Stop-InvalidInput }
            $keys = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
            [void]$stack.Add(@{ kind = $value; expectKey = $true; keys = $keys })
        }
        elseif ($value -eq '}' -or $value -eq ']') {
            if ($stack.Count -eq 0) { Stop-InvalidInput }
            $stack.RemoveAt($stack.Count - 1)
        }
        elseif ($stack.Count -gt 0) {
            $current = $stack[$stack.Count - 1]
            if ($current.kind -eq '{') {
                if ($value -eq ',') { $current.expectKey = $true }
                elseif ($value -eq ':') { $current.expectKey = $false }
                elseif ($value.StartsWith('"') -and $current.expectKey) {
                    $key = ConvertFrom-Json -InputObject $value -ErrorAction Stop
                    if (-not $current.keys.Add([string]$key)) { Stop-InvalidInput }
                    $current.expectKey = $false
                }
            }
        }
    }
}

function Read-LaboratoryJson {
    param([string]$Path)
    $stream = $null
    try {
        $stream = [IO.File]::OpenRead($Path)
        $buffer = New-Object byte[] 65537
        $total = 0
        while ($total -lt $buffer.Length) {
            $read = $stream.Read($buffer, $total, $buffer.Length - $total)
            if ($read -eq 0) { break }
            $total += $read
        }
        if ($total -eq 0 -or $total -gt 65536) { Stop-InvalidInput }
        $utf8 = New-Object System.Text.UTF8Encoding($false, $true)
        $text = $utf8.GetString($buffer, 0, $total).TrimStart([char]0xFEFF)
        Test-UniqueJsonKeys -Text $text
        return (ConvertFrom-Json -InputObject $text -ErrorAction Stop)
    }
    finally {
        if ($null -ne $stream) { $stream.Dispose() }
    }
}

function Assert-Fields {
    param($Value, [string[]]$Required, [string[]]$Optional = @())
    if ($null -eq $Value -or -not ($Value -is [pscustomobject])) { Stop-InvalidInput }
    $names = @($Value.PSObject.Properties | ForEach-Object { $_.Name })
    foreach ($name in $Required) {
        if ($names -cnotcontains $name) { Stop-InvalidInput }
    }
    foreach ($name in $names) {
        if (@($Required + $Optional) -cnotcontains $name) { Stop-InvalidInput }
    }
}

function Get-OptionalValue {
    param($Value, [string]$Name)
    if (@($Value.PSObject.Properties.Name) -ccontains $Name) { return $Value.$Name }
    return $null
}

function Assert-Integer {
    param($Value, [long]$Minimum, [long]$Maximum, [switch]$AllowNull)
    if ($null -eq $Value) {
        if ($AllowNull) { return }
        Stop-InvalidInput
    }
    if (-not ($Value -is [int] -or $Value -is [long])) { Stop-InvalidInput }
    if ($Value -lt $Minimum -or $Value -gt $Maximum) { Stop-InvalidInput }
}

function Assert-Id {
    param($Value, [string]$Pattern)
    if (-not ($Value -is [string]) -or $Value -cnotmatch $Pattern) { Stop-InvalidInput }
}

function Assert-Array {
    param($Value, [int]$Maximum, [int]$Minimum = 0)
    if (-not ($Value -is [array]) -or $Value.Count -gt $Maximum -or $Value.Count -lt $Minimum) {
        Stop-InvalidInput
    }
}

function Assert-Snapshot {
    param($Snapshot)
    Assert-Fields $Snapshot @('schema_version', 'snapshot_id', 'domain', 'controllers', 'accounts', 'groups') @('replication')
    Assert-Integer $Snapshot.schema_version 1 1
    Assert-Id $Snapshot.snapshot_id '^S-[0-9]{3}$'
    if (-not ($Snapshot.domain -is [string]) -or $Snapshot.domain -cne 'lab.example.test') { Stop-InvalidInput }
    Assert-Array $Snapshot.controllers 10
    Assert-Array $Snapshot.accounts 100
    Assert-Array $Snapshot.groups 40
    $ids = @{}
    foreach ($controller in $Snapshot.controllers) {
        Assert-Id $controller '^DC-[A-Z]{1,3}$'
        if ($ids.ContainsKey($controller)) { Stop-InvalidInput }
        $ids[$controller] = $true
    }
    foreach ($account in $Snapshot.accounts) {
        Assert-Fields $account @('id', 'enabled') @('last_logon_timestamp_days')
        Assert-Id $account.id '^U-[0-9]{3}$'
        if ($ids.ContainsKey($account.id)) { Stop-InvalidInput }
        $ids[$account.id] = $true
        if (-not ($account.enabled -is [bool])) { Stop-InvalidInput }
        Assert-Integer (Get-OptionalValue $account 'last_logon_timestamp_days') 0 36500 -AllowNull
    }
    foreach ($group in $Snapshot.groups) {
        Assert-Fields $group @('id', 'members')
        Assert-Id $group.id '^G-[0-9]{3}$'
        if ($ids.ContainsKey($group.id)) { Stop-InvalidInput }
        $ids[$group.id] = $true
        Assert-Array $group.members 40
        $memberIds = @{}
        foreach ($member in $group.members) {
            Assert-Id $member '^[UG]-[0-9]{3}$'
            if ($memberIds.ContainsKey($member)) { Stop-InvalidInput }
            $memberIds[$member] = $true
        }
    }
    $replication = Get-OptionalValue $Snapshot 'replication'
    if ($null -ne $replication) {
        Assert-Array $replication 100
        foreach ($record in $replication) {
            Assert-Fields $record @('id', 'source', 'target') @('failure_count', 'window_minutes')
            Assert-Id $record.id '^R-[0-9]{3}$'
            Assert-Id $record.source '^DC-[A-Z]{1,3}$'
            Assert-Id $record.target '^DC-[A-Z]{1,3}$'
            if ($ids.ContainsKey($record.id) -or $record.source -ceq $record.target) { Stop-InvalidInput }
            $ids[$record.id] = $true
            Assert-Integer (Get-OptionalValue $record 'failure_count') 0 1000000 -AllowNull
            Assert-Integer (Get-OptionalValue $record 'window_minutes') 1 10080 -AllowNull
        }
    }
}

function Assert-Policy {
    param($Policy)
    Assert-Fields $Policy @('schema_version', 'policy_id', 'domain', 'replication', 'inactive_enabled', 'privileged_groups')
    Assert-Integer $Policy.schema_version 1 1
    Assert-Id $Policy.policy_id '^P-[0-9]{3}$'
    if (-not ($Policy.domain -is [string]) -or $Policy.domain -cne 'lab.example.test') { Stop-InvalidInput }
    Assert-Fields $Policy.replication @('required_window_minutes', 'max_failure_count')
    Assert-Integer $Policy.replication.required_window_minutes 1 10080
    Assert-Integer $Policy.replication.max_failure_count 0 1000000
    Assert-Fields $Policy.inactive_enabled @('max_last_logon_timestamp_days')
    Assert-Integer $Policy.inactive_enabled.max_last_logon_timestamp_days 0 36500
    Assert-Array $Policy.privileged_groups 10 1
    $ids = @{}
    foreach ($group in $Policy.privileged_groups) {
        Assert-Id $group '^G-[0-9]{3}$'
        if ($ids.ContainsKey($group)) { Stop-InvalidInput }
        $ids[$group] = $true
    }
}

function Add-Unresolved {
    param($Context, [string]$Code, [string[]]$Path)
    [void]$Context.unresolved.Add([pscustomobject][ordered]@{
        status = 'desconhecido'; issue_code = $Code; root_group_id = $Context.root;
        path = @($Path); evidence_ids = @($Context.snapshotId, $Context.policyId) + @($Path)
    })
}

function Visit-PrivilegedGroup {
    param($Context, [string]$GroupId, [string[]]$Path = @())
    if ($Context.limitReached) { return }
    if ($Context.visits -ge 5000 -or ($Context.memberships.Count + $Context.unresolved.Count) -ge 1000) {
        if (-not $Context.limitReached) {
            Add-Unresolved $Context 'traversal-limit' (@($Path) + @($GroupId))
            $Context.limitReached = $true
        }
        return
    }
    $Context.visits += 1
    $nextPath = @($Path) + @($GroupId)
    if (@($Path) -ccontains $GroupId) {
        Add-Unresolved $Context 'cycle-detected' $nextPath
        return
    }
    if (-not $Context.groups.ContainsKey($GroupId)) {
        Add-Unresolved $Context 'group-record-missing' $nextPath
        return
    }
    foreach ($member in $Context.groups[$GroupId].members) {
        if ($Context.limitReached) { break }
        if (($Context.memberships.Count + $Context.unresolved.Count) -ge 1000) {
            Add-Unresolved $Context 'traversal-limit' $nextPath
            $Context.limitReached = $true
            break
        }
        if ($member.StartsWith('G-')) {
            Visit-PrivilegedGroup $Context $member $nextPath
        }
        elseif ($Context.accounts.ContainsKey($member)) {
            $membershipPath = @($nextPath) + @($member)
            $association = 'nested'
            if ($nextPath.Count -eq 1) { $association = 'direct' }
            [void]$Context.memberships.Add([pscustomobject][ordered]@{
                status = 'revisar'; root_group_id = $Context.root; account_id = $member;
                account_enabled = $Context.accounts[$member].enabled; association = $association;
                path = $membershipPath;
                evidence_ids = @($Context.snapshotId, $Context.policyId) + $membershipPath
            })
        }
        else {
            Add-Unresolved $Context 'account-record-missing' (@($nextPath) + @($member))
        }
    }
}

function Get-StateCounts {
    param([object[]]$Rows)
    $counts = [ordered]@{ OK = 0; revisar = 0; desconhecido = 0 }
    foreach ($row in $Rows) { $counts[$row.status] = [int]$counts[$row.status] + 1 }
    return [pscustomobject]$counts
}

function Get-IdentityReview {
    param($Snapshot, $Policy)
    $replicationRows = New-Object 'System.Collections.Generic.List[object]'
    $activityRows = New-Object 'System.Collections.Generic.List[object]'
    $groupRows = New-Object 'System.Collections.Generic.List[object]'
    $memberships = New-Object 'System.Collections.Generic.List[object]'
    $unresolved = New-Object 'System.Collections.Generic.List[object]'
    $replication = Get-OptionalValue $Snapshot 'replication'
    if ($null -eq $replication -or @($replication).Count -eq 0) {
        [void]$replicationRows.Add([pscustomobject][ordered]@{
            indicator_id = 'I-REP-EMPTY'; status = 'desconhecido'; reason_code = 'replication-observation-missing';
            evidence_ids = @($Snapshot.snapshot_id, $Policy.policy_id)
        })
    }
    else {
        foreach ($record in $replication) {
            $failures = Get-OptionalValue $record 'failure_count'
            $window = Get-OptionalValue $record 'window_minutes'
            $status = 'desconhecido'; $reason = 'replication-metric-missing'
            if (@($Snapshot.controllers) -cnotcontains $record.source -or @($Snapshot.controllers) -cnotcontains $record.target) {
                $reason = 'controller-record-missing'
            }
            elseif ($null -ne $failures -and $null -ne $window) {
                if ($window -ne $Policy.replication.required_window_minutes) { $reason = 'window-not-comparable' }
                elseif ($failures -gt $Policy.replication.max_failure_count) { $status = 'revisar'; $reason = 'failure-limit-exceeded' }
                else { $status = 'OK'; $reason = 'within-declared-failure-limit' }
            }
            [void]$replicationRows.Add([pscustomobject][ordered]@{
                indicator_id = 'I-REP-' + $record.id; status = $status; reason_code = $reason;
                source_id = $record.source; target_id = $record.target; failure_count = $failures; window_minutes = $window;
                required_window_minutes = $Policy.replication.required_window_minutes;
                max_failure_count = $Policy.replication.max_failure_count;
                evidence_ids = @($Snapshot.snapshot_id, $record.id, $Policy.policy_id)
            })
        }
    }
    if ($Snapshot.accounts.Count -eq 0) {
        [void]$activityRows.Add([pscustomobject][ordered]@{
            indicator_id = 'I-ACT-EMPTY'; status = 'desconhecido'; applies = $false;
            reason_code = 'account-observations-missing'; evidence_ids = @($Snapshot.snapshot_id, $Policy.policy_id)
        })
    }
    foreach ($account in $Snapshot.accounts) {
        $days = Get-OptionalValue $account 'last_logon_timestamp_days'
        $status = 'desconhecido'; $reason = 'activity-observation-missing'
        if (-not $account.enabled) { $status = 'OK'; $reason = 'outside-enabled-account-scope' }
        elseif ($null -ne $days) {
            if ($days -gt $Policy.inactive_enabled.max_last_logon_timestamp_days) { $status = 'revisar'; $reason = 'approximate-timestamp-age-exceeded' }
            else { $status = 'OK'; $reason = 'within-declared-timestamp-age-limit' }
        }
        [void]$activityRows.Add([pscustomobject][ordered]@{
            indicator_id = 'I-ACT-' + $account.id; status = $status; reason_code = $reason;
            account_id = $account.id; enabled = $account.enabled; applies = $account.enabled;
            last_logon_timestamp_days = $days; max_last_logon_timestamp_days = $Policy.inactive_enabled.max_last_logon_timestamp_days;
            timestamp_is_approximate = $true; evidence_ids = @($Snapshot.snapshot_id, $account.id, $Policy.policy_id)
        })
    }
    $accountsById = @{}; $groupsById = @{}
    foreach ($account in $Snapshot.accounts) { $accountsById[$account.id] = $account }
    foreach ($group in $Snapshot.groups) { $groupsById[$group.id] = $group }
    foreach ($root in $Policy.privileged_groups) {
        $context = [pscustomobject]@{
            root = $root; snapshotId = $Snapshot.snapshot_id; policyId = $Policy.policy_id;
            accounts = $accountsById; groups = $groupsById; visits = 0; limitReached = $false;
            memberships = (New-Object 'System.Collections.Generic.List[object]');
            unresolved = (New-Object 'System.Collections.Generic.List[object]')
        }
        Visit-PrivilegedGroup $context $root
        $status = 'OK'; $reason = 'no-account-path-in-provided-group'
        if ($context.unresolved.Count -gt 0) { $status = 'desconhecido'; $reason = 'association-graph-incomplete' }
        elseif ($context.memberships.Count -gt 0) { $status = 'revisar'; $reason = 'privileged-associations-provided' }
        [void]$groupRows.Add([pscustomobject][ordered]@{
            root_group_id = $root; status = $status; reason_code = $reason;
            known_account_paths = $context.memberships.Count; unresolved_paths = $context.unresolved.Count;
            evidence_ids = @($Snapshot.snapshot_id, $root, $Policy.policy_id)
        })
        foreach ($row in $context.memberships) { [void]$memberships.Add($row) }
        foreach ($row in $context.unresolved) { [void]$unresolved.Add($row) }
    }
    return [pscustomobject][ordered]@{
        schema_version = 1; snapshot_id = $Snapshot.snapshot_id; policy_id = $Policy.policy_id; domain = $Snapshot.domain;
        scope = 'Offline review of supplied laboratory data; no collection, account changes or environment approval.';
        summary = [pscustomobject][ordered]@{
            replication = (Get-StateCounts $replicationRows.ToArray());
            activity = (Get-StateCounts $activityRows.ToArray());
            privileged_groups = (Get-StateCounts $groupRows.ToArray())
        };
        replication = $replicationRows.ToArray(); activity = $activityRows.ToArray();
        privilege_review = [pscustomobject][ordered]@{
            groups = $groupRows.ToArray(); memberships = $memberships.ToArray(); unresolved = $unresolved.ToArray()
        }
    }
}

try {
    $snapshotObject = Read-LaboratoryJson -Path $SnapshotPath
    $policyObject = Read-LaboratoryJson -Path $PolicyPath
    Assert-Snapshot $snapshotObject
    Assert-Policy $policyObject
    $review = Get-IdentityReview $snapshotObject $policyObject
    if ($AsObject) { return $review }
    $review | ConvertTo-Json -Depth 16
}
catch {
    if ($AsObject) { throw $invalidMessage }
    [pscustomobject][ordered]@{ status = 'erro'; message = $invalidMessage } | ConvertTo-Json -Depth 3
    exit 2
}
