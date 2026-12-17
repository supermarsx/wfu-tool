<#
.SYNOPSIS
    Preview the upgrade request without running preflight, reading configuration,
    downloading media, changing the system, or creating log files.
#>
param(
    [string]$TargetVersion = '25H2'
)

$projectRoot = Split-Path $PSScriptRoot -Parent
& (Join-Path $projectRoot 'wfu-tool.ps1') -Mode Headless -TargetVersion $TargetVersion -WhatIf
