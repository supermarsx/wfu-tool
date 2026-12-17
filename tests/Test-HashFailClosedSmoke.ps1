# Exercise only the extracted hash helper, not the media module or upgrade engine.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$media = Join-Path $root 'modules/Upgrade/MediaTools.ps1'
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($media, [ref]$tokens, [ref]$errors)
if ($errors.Count -ne 0) { throw 'MediaTools syntax failed.' }
$function = $ast.Find({
    param($element)
    $element -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $element.Name -eq 'Test-FileHash'
}, $false)
if ($null -eq $function) { throw 'Hash verification function not found.' }
function Write-Log { param([string]$Message, [string]$Level) }
. ([scriptblock]::Create($function.Extent.Text))
$work = Join-Path $env:RUNNER_TEMP ('wfu-hash-' + [guid]::NewGuid().ToString())
[void][System.IO.Directory]::CreateDirectory($work)
$file = Join-Path $work 'fixture[1].bin'
[System.IO.File]::WriteAllBytes($file, [byte[]](17, 29, 41, 53))
$sha = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
if (-not (Test-FileHash $file $sha.ToLowerInvariant() SHA256)) { throw 'Known SHA256 was rejected.' }
if (Test-FileHash $file ('0' * 64) SHA256) { throw 'Mismatched bytes were accepted.' }
if (Test-FileHash $file '' SHA256) { throw 'Missing digest was accepted.' }
if (Test-FileHash $file ('g' * 64) SHA256) { throw 'Malformed digest was accepted.' }
if (Test-FileHash $work $sha SHA256) { throw 'A directory was accepted as media.' }
& {
    function Get-FileHash { throw 'Synthetic file read failure' }
    if (Test-FileHash $file $sha SHA256) { throw 'Read failure was accepted.' }
}
'6 disposable hash assertions passed; no media or setup invoked.'
