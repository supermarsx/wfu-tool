$wfuRoot = Split-Path $PSScriptRoot -Parent
$launcherPath = Join-Path $wfuRoot 'launch-wfu-tool.ps1'
$enginePath = Join-Path $wfuRoot 'wfu-tool.ps1'
$tokens = $null
$parseErrors = $null
$launcherAst = [System.Management.Automation.Language.Parser]::ParseFile($launcherPath, [ref]$tokens, [ref]$parseErrors)
Assert-Equal 0 @($parseErrors).Count 'Consent: launcher parses'

$confirmation = $launcherAst.Find({
        param($astNode)
        $astNode -is [System.Management.Automation.Language.FunctionDefinitionAst] -and
        $astNode.Name -eq 'Resolve-WfuConfirmationAction'
    }, $true)
Assert-NotNull $confirmation 'Consent: confirmation selector found'
if ($confirmation) {
    . ([scriptblock]::Create($confirmation.Extent.Text))
    foreach ($value in @('Y', 's', ' C ', 'D', ' N ', 'nonsense', 'Yes please', 'later', '', $null)) {
        $expected = if ($value -in @('Y', 's')) { $value.ToUpperInvariant() }
        elseif ($value -eq ' C ') { 'C' }
        elseif ($value -eq 'D') { 'D' }
        else { 'N' }
        Assert-Equal $expected (Resolve-WfuConfirmationAction -InputText $value) "Consent: input [$value]"
    }
}

$launcherSource = Get-Content -LiteralPath $launcherPath -Raw
$choiceOffset = $launcherSource.IndexOf('$confirm = Resolve-WfuConfirmationAction')
$launchGate = $launcherSource.IndexOf('if ($confirm -notin')
$cleanupOffset = $launcherSource.IndexOf('# Delete cached ISO/ESD if requested')
$invokeOffset = $launcherSource.IndexOf('& $upgradeScript @upgradeParams')
Assert-Equal $true ($choiceOffset -ge 0 -and $choiceOffset -lt $launchGate -and
    $launchGate -lt $cleanupOffset -and $cleanupOffset -lt $invokeOffset) 'Consent: cache deletion and invocation are after the affirmative gate'

$engineSource = Get-Content -LiteralPath $enginePath -Raw
$enginePrefixEnd = $engineSource.IndexOf('# Use strict mode but handle errors ourselves')
Assert-Equal $true ($enginePrefixEnd -gt 0) 'Preview: startup boundary located'
if ($enginePrefixEnd -gt 0) {
    # Never run actual upgrade code. Replace the entire operational body with a harmless sentinel.
    $mockTail = "throw 'Preview entered the operational body'"
    $previewScript = [scriptblock]::Create($engineSource.Substring(0, $enginePrefixEnd) + $mockTail)
    $previewReturned = $false
    try {
        $null = & $previewScript -Mode Headless -TargetVersion 25H2 -LogPath 'unused.log' -DownloadPath '.' -WhatIf
        $previewReturned = $true
    }
    catch {
        Write-Host "    Mock preview raised: $($_.Exception.Message)" -ForegroundColor Red
    }

    Assert-Equal $true $previewReturned 'Preview: returns before executing the mocked engine'
}
