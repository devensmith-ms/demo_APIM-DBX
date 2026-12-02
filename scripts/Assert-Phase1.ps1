#requires -Version 7.0
. (Join-Path $PSScriptRoot 'Phase1.Common.ps1')
Assert-Phase1Approval
Assert-Phase1Context
if ([string]::IsNullOrWhiteSpace($env:OPERATOR_OBJECT_ID)) { throw 'Missing OPERATOR_OBJECT_ID.' }
