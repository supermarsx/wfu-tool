$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tokens = $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile(
    (Join-Path $root 'wfu-tool.ps1'), [ref]$tokens, [ref]$errors)
if ($errors.Count -ne 0) { throw 'Source did not parse.' }
$branches = @($ast.FindAll({
    param($node)
    $node -is [System.Management.Automation.Language.IfStatementAst] -and
    $node.Clauses[0].Item1.Extent.Text -eq '-not $SkipDirectEsd -and $supportsDirectMetadata -and -not $isoDownloaded'
}, $true))
if ($branches.Count -ne 1) { throw 'Direct intake source did not resolve exactly once.' }
$gate = [scriptblock]::Create($branches[0].Extent.Text)
$calls = [System.Collections.Generic.List[string]]::new()
function Get-SystemLanguageCode { 'en-us' }
function Get-RegValue { 'professional' }
function Write-Log { param($Message, $Level) }
function Get-ReleaseEsd { param($Version, $Language, $Edition) $releaseFixture }
function Start-DownloadWithProgress {
    param($Url, $Destination, $Description)
    [void]$calls.Add('download')
    $true
}
function Test-Path { param($Path) $true }
function Test-FileHash {
    param($FilePath, $ExpectedHash, $Algorithm)
    if ($Algorithm -ne 'SHA1' -or $ExpectedHash -ne $releaseFixture.Sha1) { throw 'Wrong fixture digest.' }
    [void]$calls.Add('verify')
    $hashFixture
}
function Remove-Item { param($Path, [switch]$Force, $ErrorAction) [void]$calls.Add('remove-fixture') }
function Convert-EsdToIso { throw 'No conversion may run inside this source gate.' }
$SkipDirectEsd = $false
$supportsDirectMetadata = $true
$isoDownloaded = $false
$dlNum = 0
$dlTotal = 1
$Step = @{ To = 'fixture' }
$esdPath = 'fixture-only.esd'
$DownloadPath = 'fixture-only-dir'
$releaseFixture = @{ Url = 'https://example.invalid/fixture-only.esd'; Size = 4; Sha1 = $null }
foreach ($bad in @($null, '', ('x' * 40), ('A' * 39), ('A' * 41))) {
    $releaseFixture.Sha1 = $bad
    $calls.Clear()
    & $gate
    if ($calls.Count -ne 0) { throw 'Invalid metadata tried to acquire a file.' }
}
$releaseFixture.Sha1 = 'a' * 40
$hashFixture = $false
& $gate
if (($calls -join ',') -ne 'download,verify,remove-fixture') { throw 'Mismatch did not stop direct intake.' }
$calls.Clear()
$hashFixture = $true
& $gate
if (($calls -join ',') -ne 'download,verify') { throw 'Existing verified-media handling changed.' }
'Seven direct media metadata assertions passed (all operations mocked).'
