[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$SourceViewPath,

    [Parameter(Mandatory = $true)]
    [string]$DestinationRepository,

    [string]$Vob,

    [string]$InventoryDirectory,

    [string]$GitHubUrl,

    [string]$CommitMessage = "Initial migration from ClearCase snapshot",

    [string]$CommitAuthorName,

    [string]$CommitAuthorEmail,

    [switch]$Push,

    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Test-CommandAvailable {
    param([Parameter(Mandatory = $true)][string]$Name)
    return $null -ne (Get-Command $Name -ErrorAction SilentlyContinue)
}

function Invoke-ClearTool {
    param([Parameter(Mandatory = $true)][string[]]$Arguments)

    $output = & cleartool @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "cleartool $($Arguments -join ' ') failed: $($output -join [Environment]::NewLine)"
    }
    return $output
}

function Save-ClearToolOutput {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string[]]$Arguments
    )

    $path = Join-Path $InventoryDirectory $Name
    try {
        $output = Invoke-ClearTool -Arguments $Arguments
        $output | Set-Content -LiteralPath $path -Encoding utf8
    }
    catch {
        "NOT_AVAILABLE: $($_.Exception.Message)" | Set-Content -LiteralPath $path -Encoding utf8
    }
}

if (-not (Test-CommandAvailable "cleartool")) {
    throw "cleartool is not available. Run this script from a machine with IBM ClearCase and a populated view."
}
if (-not (Test-CommandAvailable "git")) {
    throw "git is not available in PATH."
}

$SourceViewPath = [IO.Path]::GetFullPath($SourceViewPath)
$DestinationRepository = [IO.Path]::GetFullPath($DestinationRepository)

if (-not (Test-Path -LiteralPath $SourceViewPath -PathType Container)) {
    throw "The ClearCase view path does not exist: $SourceViewPath"
}

$sourcePrefix = $SourceViewPath.TrimEnd('\', '/')
$destinationPrefix = $DestinationRepository.TrimEnd('\', '/')
if ($DestinationRepository -eq $SourceViewPath -or $DestinationRepository.StartsWith($sourcePrefix + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw "DestinationRepository must be outside SourceViewPath."
}

if ([string]::IsNullOrWhiteSpace($InventoryDirectory)) {
    $parent = Split-Path -Parent $DestinationRepository
    $base = Split-Path -Leaf $DestinationRepository
    $InventoryDirectory = Join-Path $parent ("{0}-clearcase-inventory" -f $base)
}
$InventoryDirectory = [IO.Path]::GetFullPath($InventoryDirectory)
New-Item -ItemType Directory -Force -Path $InventoryDirectory | Out-Null

Write-Host "Collecting ClearCase inventory..."
Save-ClearToolOutput -Name "pwv.txt" -Arguments @("pwv", "-short")
Save-ClearToolOutput -Name "config-spec.txt" -Arguments @("catcs")
Save-ClearToolOutput -Name "checkouts.txt" -Arguments @("lscheckout", "-all", "-cview", "-long")

if (-not [string]::IsNullOrWhiteSpace($Vob)) {
    Save-ClearToolOutput -Name "branches.txt" -Arguments @("lstype", "-kind", "brtype", "-invob", $Vob, "-short")
    Save-ClearToolOutput -Name "labels.txt" -Arguments @("lstype", "-kind", "lbtype", "-invob", $Vob, "-short")
    Save-ClearToolOutput -Name "projects.txt" -Arguments @("lsproject", "-invob", $Vob, "-short")
    Save-ClearToolOutput -Name "streams.txt" -Arguments @("lsstream", "-invob", $Vob, "-short")
    Save-ClearToolOutput -Name "activities.txt" -Arguments @("lsactivity", "-invob", $Vob, "-short")
    Save-ClearToolOutput -Name "baselines.txt" -Arguments @("lsbl", "-invob", $Vob, "-short")
}

$sourceFiles = Get-ChildItem -LiteralPath $SourceViewPath -Recurse -File -ErrorAction SilentlyContinue
$sourceSize = ($sourceFiles | Measure-Object -Property Length -Sum).Sum
if ($null -eq $sourceSize) { $sourceSize = 0 }

$manifest = [ordered]@{
    exportedAt = (Get-Date).ToUniversalTime().ToString("o")
    sourceViewPath = $SourceViewPath
    destinationRepository = $DestinationRepository
    vob = $Vob
    fileCount = $sourceFiles.Count
    sourceSizeBytes = [long]$sourceSize
    migrationMode = "snapshot"
}
$manifest | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $InventoryDirectory "manifest.json") -Encoding utf8

if ($DryRun) {
    Write-Host "Dry run complete. No files were copied and no Git repository was created."
    Write-Host "Inventory: $InventoryDirectory"
    exit 0
}

if (Test-Path -LiteralPath $DestinationRepository) {
    $items = Get-ChildItem -LiteralPath $DestinationRepository -Force -ErrorAction SilentlyContinue
    if ($items.Count -gt 0) {
        throw "DestinationRepository is not empty: $DestinationRepository"
    }
}
else {
    New-Item -ItemType Directory -Force -Path $DestinationRepository | Out-Null
}

Write-Host "Copying snapshot from the ClearCase view..."
& robocopy $SourceViewPath $DestinationRepository /E /COPY:DAT /R:2 /W:1 /XD .git
$robocopyExitCode = $LASTEXITCODE
if ($robocopyExitCode -ge 8) {
    throw "Snapshot copy failed with robocopy exit code $robocopyExitCode."
}

$gitIgnorePath = Join-Path $DestinationRepository ".gitignore"
$gitIgnoreBlock = @"

# ClearCase migration exclusions
*.contrib
*.keep
*.working
*.nfs*
"@
if (-not (Test-Path -LiteralPath $gitIgnorePath)) {
    Set-Content -LiteralPath $gitIgnorePath -Value $gitIgnoreBlock.TrimStart() -Encoding utf8
}
else {
    $existing = Get-Content -LiteralPath $gitIgnorePath -Raw
    if (-not $existing.Contains("# ClearCase migration exclusions")) {
        Add-Content -LiteralPath $gitIgnorePath -Value $gitIgnoreBlock -Encoding utf8
    }
}

Write-Host "Initializing Git repository..."
& git -C $DestinationRepository init -b main
if ($LASTEXITCODE -ne 0) { throw "git init failed." }

& git -C $DestinationRepository add -A
if ($LASTEXITCODE -ne 0) { throw "git add failed." }

$status = & git -C $DestinationRepository status --short
if ($status.Count -eq 0) {
    Write-Host "No files were added; commit and push skipped."
}
else {
    $commitArguments = @("-C", $DestinationRepository)
    if ($CommitAuthorName -and $CommitAuthorEmail) {
        $commitArguments += @("-c", "user.name=$CommitAuthorName", "-c", "user.email=$CommitAuthorEmail")
    }
    $commitArguments += @("commit", "-m", $CommitMessage)

    & git @commitArguments
    if ($LASTEXITCODE -ne 0) { throw "git commit failed." }
}

if ($Push) {
    if ([string]::IsNullOrWhiteSpace($GitHubUrl)) {
        throw "GitHubUrl is required when -Push is used."
    }
    & git -C $DestinationRepository remote add origin $GitHubUrl
    if ($LASTEXITCODE -ne 0) { throw "Adding the origin remote failed." }
    & git -C $DestinationRepository push -u origin main
    if ($LASTEXITCODE -ne 0) { throw "git push failed." }
}

Write-Host "Migration snapshot prepared at: $DestinationRepository"
Write-Host "ClearCase inventory: $InventoryDirectory"
