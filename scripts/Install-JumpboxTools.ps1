#requires -Version 5.1
param([switch]$VerifyOnly)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$root = Join-Path $env:ProgramData 'AdvantageMcp'
$pwsh = 'C:\Program Files\PowerShell\7\pwsh.exe'
New-Item -ItemType Directory -Force $root | Out-Null

function Install-SignedPackage($Url, $Name, $Arguments, $Publisher) {
    $file = Join-Path $root $Name
    Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $file
    $signature = Get-AuthenticodeSignature $file
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notlike "*$Publisher*") {
        throw "Invalid publisher signature: $Name"
    }
    if ($Name.EndsWith('.msi')) {
        $process = Start-Process msiexec.exe -ArgumentList "/i `"$file`" $Arguments" -Wait -PassThru
    } else {
        $process = Start-Process $file -ArgumentList $Arguments -Wait -PassThru
    }
    if ($process.ExitCode -notin @(0, 3010)) { throw "$Name failed: $($process.ExitCode)" }
    Remove-Item -LiteralPath $file
}

if (!(Test-Path $pwsh)) {
    if ($VerifyOnly) { throw 'PowerShell 7 is missing.' }
    Install-SignedPackage 'https://github.com/PowerShell/PowerShell/releases/download/v7.6.10/PowerShell-7.6.10-win-x64.msi' 'pwsh.msi' '/qn /norestart ADD_PATH=1' 'Microsoft Corporation'
}
# The Windows extension starts in Windows PowerShell; run the actual setup in PS7.
if ($PSVersionTable.PSVersion.Major -lt 7) {
    & $pwsh -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath -VerifyOnly:$VerifyOnly
    exit $LASTEXITCODE
}

$python = 'C:\Program Files\Python314\python.exe'
$dbx = Join-Path $root 'databricks.exe'
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
if (!(Test-Path $edge)) { $edge = "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe" }
if (!$VerifyOnly) {
    if (!(Test-Path 'C:\Program Files\Microsoft SDKs\Azure\CLI2\wbin\az.cmd')) {
        Install-SignedPackage 'https://aka.ms/installazurecliwindowsx64' 'az.msi' '/qn /norestart' 'Microsoft Corporation'
    }
    if (!(Test-Path $python)) {
        Install-SignedPackage 'https://www.python.org/ftp/python/3.14.3/python-3.14.3-amd64.exe' 'python.exe' '/quiet InstallAllUsers=1 PrependPath=1 Include_test=0 TargetDir="C:\Program Files\Python314"' 'Python Software Foundation'
    }
    if (!(Test-Path $edge)) {
        $products = Invoke-RestMethod 'https://edgeupdates.microsoft.com/api/products?view=enterprise'
        $release = ($products | Where-Object Product -eq 'Stable').Releases |
            Where-Object { $_.Platform -eq 'Windows' -and $_.Architecture -eq 'x64' } |
            Sort-Object { [version]$_.ProductVersion } -Descending | Select-Object -First 1
        $url = ($release.Artifacts | Where-Object ArtifactName -eq 'msi').Location
        Install-SignedPackage $url 'edge.msi' '/qn /norestart' 'Microsoft Corporation'
        $edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
    }
    if (!(Test-Path $dbx)) {
        $zip = Join-Path $root 'databricks.zip'
        Invoke-WebRequest 'https://github.com/databricks/cli/releases/download/v1.29.0/databricks_cli_1.29.0_windows_amd64.zip' -OutFile $zip
        if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne 'ed28ee0bca681397c2dff99625abbaa8d45902fff038919adcdb3f85d47d86c4') {
            throw 'Databricks CLI checksum mismatch.'
        }
        Expand-Archive $zip -DestinationPath $root -Force
        Remove-Item -LiteralPath $zip
    }
    $path = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    if ($root -notin ($path -split ';')) { [Environment]::SetEnvironmentVariable('Path', "$path;$root", 'Machine') }
}
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine')
foreach ($file in @($python, $dbx, $edge)) {
    if (!(Test-Path $file)) { throw "Required tool missing: $file" }
}
$azVersionJson = & az version --output json
if ($LASTEXITCODE) { throw 'Azure CLI verification failed.' }
$azVersion = ($azVersionJson -join "`n" | ConvertFrom-Json).'azure-cli'
$pyVersion = & $python -c 'import sys; assert sys.version_info >= (3, 11); print(sys.version.split()[0])'
if ($LASTEXITCODE) { throw 'Python verification failed.' }
$dbxVersion = & $dbx version
if ($LASTEXITCODE) { throw 'Databricks CLI verification failed.' }
$urls = @(
    'https://login.microsoftonline.com/organizations/v2.0/.well-known/openid-configuration',
    'https://management.azure.com/metadata/endpoints?api-version=2020-06-01'
)
foreach ($url in $urls) {
    if ((Invoke-WebRequest $url -TimeoutSec 30).StatusCode -ne 200) { throw "Outbound test failed: $url" }
}
if (!(Get-NetTCPConnection -LocalPort 3389 -State Listen)) { throw 'RDP is not listening.' }
$result = @{
    powerShell = $PSVersionTable.PSVersion.ToString()
    azureCli = $azVersion
    python = $pyVersion
    databricks = $dbxVersion
    edge = (Get-Item $edge).VersionInfo.ProductVersion
    outboundHttps = 'Passed: Entra discovery and ARM metadata'
    rdpListener = 'Listening; Bastion browser sign-in still requires a human check'
}
$result | ConvertTo-Json | Set-Content (Join-Path $root 'verification.json')
$result | ConvertTo-Json -Compress
