[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateSet("Inventory", "Convert", "Import", "Validate", "Push")]
    [string]$Action = "Inventory",

    [Parameter(Mandatory = $true)]
    [string]$MigrationRoot,

    [string]$SourceViewPath,
    [string]$Vob,
    [string]$FastImportFile,
    [string]$BareRepository,
    [string]$ValidationRepository,
    [string]$GitHubUrl,
    [string]$ConverterExecutable,
    [string[]]$ConverterArguments,
    [switch]$DryRun,
    [switch]$Mirror
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Assert-Command {
    param([Parameter(Mandatory = $true)][string]$Name)
    if ($null -eq (Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "$Name is not available in PATH."
    }
}

function Invoke-Native {
    param(
        [Parameter(Mandatory = $true)][string]$Executable,
        [string[]]$Arguments = @(),
        [string]$Description = $Executable
    )

    & $Executable @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Description failed with exit code $LASTEXITCODE."
    }
}

function Set-ClearToolOutput {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string[]]$Arguments
    )

    $path = Join-Path $Paths.inventory $Name
    try {
        $output = & cleartool @Arguments 2>&1
        if ($LASTEXITCODE -ne 0) {
            throw $output -join [Environment]::NewLine
        }
        $output | Set-Content -LiteralPath $path -Encoding utf8
    }
    catch {
        "NOT_AVAILABLE: $($_.Exception.Message)" |
            Set-Content -LiteralPath $path -Encoding utf8
    }
}

function Test-BareRepository {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        throw "Bare repository does not exist: $Path"
    }
    $bare = & git -C $Path rev-parse --is-bare-repository
    if ($LASTEXITCODE -ne 0 -or $bare -ne "true") {
        throw "Destination is not a bare Git repository: $Path"
    }
}

Assert-Command -Name git

$MigrationRoot = [IO.Path]::GetFullPath($MigrationRoot)
$Paths = [ordered]@{
    inventory = Join-Path $MigrationRoot "inventory"
    mapping = Join-Path $MigrationRoot "mapping"
    export = Join-Path $MigrationRoot "export"
    validation = Join-Path $MigrationRoot "validation"
}

foreach ($path in $Paths.Values) {
    New-Item -ItemType Directory -Force -Path $path | Out-Null
}

if ([string]::IsNullOrWhiteSpace($BareRepository)) {
    $BareRepository = Join-Path $MigrationRoot "repo.git"
}
if ([string]::IsNullOrWhiteSpace($FastImportFile)) {
    $FastImportFile = Join-Path $Paths.export "export.fi"
}
if ([string]::IsNullOrWhiteSpace($ValidationRepository)) {
    $ValidationRepository = Join-Path $Paths.validation "repo"
}

$FastImportFile = [IO.Path]::GetFullPath($FastImportFile)
$BareRepository = [IO.Path]::GetFullPath($BareRepository)
$ValidationRepository = [IO.Path]::GetFullPath($ValidationRepository)

switch ($Action) {
    "Inventory" {
        Assert-Command -Name cleartool
        if ([string]::IsNullOrWhiteSpace($SourceViewPath)) {
            throw "-SourceViewPath is required for Inventory."
        }
        if ([string]::IsNullOrWhiteSpace($Vob)) {
            throw "-Vob is required for Inventory."
        }

        $SourceViewPath = [IO.Path]::GetFullPath($SourceViewPath)
        if (-not (Test-Path -LiteralPath $SourceViewPath -PathType Container)) {
            throw "Source view does not exist: $SourceViewPath"
        }

        Push-Location $SourceViewPath
        try {
            Set-ClearToolOutput -Name "pwv.txt" -Arguments @("pwv", "-short")
            Set-ClearToolOutput -Name "config-spec.txt" -Arguments @("catcs")
            Set-ClearToolOutput -Name "checkouts.txt" -Arguments @("lscheckout", "-all", "-cview", "-long")
            Set-ClearToolOutput -Name "branches.txt" -Arguments @("lstype", "-kind", "brtype", "-invob", $Vob, "-short")
            Set-ClearToolOutput -Name "labels.txt" -Arguments @("lstype", "-kind", "lbtype", "-invob", $Vob, "-short")
            Set-ClearToolOutput -Name "projects.txt" -Arguments @("lsproject", "-invob", $Vob, "-short")
            Set-ClearToolOutput -Name "streams.txt" -Arguments @("lsstream", "-invob", $Vob, "-short")
            Set-ClearToolOutput -Name "activities.txt" -Arguments @("lsactivity", "-invob", $Vob, "-short")
            Set-ClearToolOutput -Name "baselines.txt" -Arguments @("lsbl", "-invob", $Vob, "-short")

            $elementOutput = & cleartool find $Vob -all -print 2>&1
            if ($LASTEXITCODE -ne 0) { throw $elementOutput -join [Environment]::NewLine }
            $elementOutput | Set-Content -LiteralPath (Join-Path $Paths.inventory "all-elements.txt") -Encoding utf8
        }
        finally {
            Pop-Location
        }

        $mappingTemplates = [ordered]@{
            "branches.csv" = @"
ClearCaseRef,GitRef,Include
main,refs/heads/main,true
int,refs/heads/develop,true
"@
            "tags.csv" = @"
ClearCaseRef,GitTag,Include
RELEASE_1,release/1.0,true
"@
            "authors.csv" = @"
ClearCaseUser,GitName,GitEmail
jsmith,Jane Smith,jane.smith@example.com
"@
            "ucm.csv" = @"
UcmType,ClearCaseName,GitTarget,Include
stream,mainstream,refs/heads/main,true
baseline,BASELINE_1.0,tags/baseline/1.0,true
"@
        }

        foreach ($mapping in $mappingTemplates.GetEnumerator()) {
            $mappingPath = Join-Path $Paths.mapping $mapping.Key
            if (-not (Test-Path -LiteralPath $mappingPath)) {
                Set-Content -LiteralPath $mappingPath -Value $mapping.Value -Encoding utf8
            }
        }

        $manifest = [ordered]@{
            createdAtUtc = (Get-Date).ToUniversalTime().ToString("o")
            action = "Inventory"
            migrationMode = "history"
            sourceViewPath = $SourceViewPath
            vob = $Vob
            bareRepository = $BareRepository
            fastImportFile = $FastImportFile
        }
        $manifest | ConvertTo-Json -Depth 4 |
            Set-Content -LiteralPath (Join-Path $Paths.inventory "manifest.json") -Encoding utf8

        Write-Host "ClearCase history inventory written to: $($Paths.inventory)"
    }

    "Convert" {
        if ([string]::IsNullOrWhiteSpace($ConverterExecutable)) {
            throw "-ConverterExecutable is required for Convert."
        }
        if (-not (Test-Path -LiteralPath $ConverterExecutable -PathType Leaf)) {
            throw "Converter executable was not found: $ConverterExecutable"
        }

        $requiredMappings = @("branches.csv", "tags.csv", "authors.csv")
        foreach ($name in $requiredMappings) {
            $path = Join-Path $Paths.mapping $name
            if (-not (Test-Path -LiteralPath $path)) {
                throw "Required mapping file is missing: $path"
            }
        }

        $logPath = Join-Path $Paths.export "converter.log"
        if ($PSCmdlet.ShouldProcess($ConverterExecutable, "Run ClearCase history converter")) {
            if ($DryRun) {
                Write-Host "DryRun: converter not executed."
            }
            else {
                & $ConverterExecutable @ConverterArguments 2>&1 |
                    Tee-Object -FilePath $logPath
                if ($LASTEXITCODE -ne 0) {
                    throw "ClearCase history converter failed with exit code $LASTEXITCODE."
                }
            }
        }

        if (-not $DryRun -and -not (Test-Path -LiteralPath $FastImportFile -PathType Leaf)) {
            throw "Converter did not produce fast-import file: $FastImportFile"
        }
    }

    "Import" {
        if (-not (Test-Path -LiteralPath $FastImportFile -PathType Leaf)) {
            throw "Fast-import file was not found: $FastImportFile"
        }

        $escapedFile = $FastImportFile.Replace('"', '""')
        $escapedRepo = $BareRepository.Replace('"', '""')

        if (Test-Path -LiteralPath $BareRepository) {
            $entries = Get-ChildItem -LiteralPath $BareRepository -Force -ErrorAction SilentlyContinue
            if ($entries.Count -gt 0) {
                throw "BareRepository must be empty: $BareRepository"
            }
        }
        else {
            New-Item -ItemType Directory -Force -Path $BareRepository | Out-Null
        }

        if ($PSCmdlet.ShouldProcess($BareRepository, "Initialize and import history")) {
            if (-not $DryRun) {
                Invoke-Native -Executable "git" -Arguments @("init", "--bare", "--initial-branch=main", $BareRepository) -Description "git init --bare"

                $command = "git fast-import --stats --done < `"$escapedFile`""
                Push-Location $BareRepository
                try {
                    & cmd.exe /d /c $command
                    if ($LASTEXITCODE -ne 0) {
                        throw "git fast-import failed with exit code $LASTEXITCODE."
                    }

                    Invoke-Native -Executable "git" -Arguments @("fsck", "--full", "--strict") -Description "git fsck --full --strict"
                }
                finally {
                    Pop-Location
                }
            }
            else {
                Write-Host "DryRun: bare repository and fast-import not created."
            }
        }
    }

    "Validate" {
        Test-BareRepository -Path $BareRepository

        if ($PSCmdlet.ShouldProcess($BareRepository, "Validate and clone history")) {
            Push-Location $BareRepository
            try {
                & git show-ref
                if ($LASTEXITCODE -ne 0) { throw "git show-ref failed." }

                & git fsck --full --strict
                if ($LASTEXITCODE -ne 0) { throw "git fsck --full --strict failed." }

                $refs = & git for-each-ref --format="%(refname)"
                if ($refs.Count -eq 0) {
                    throw "Imported repository contains no refs."
                }

                $branches = & git for-each-ref --format="%(refname:short)" refs/heads
                $tags = & git tag --list
                $report = [ordered]@{
                    validatedAtUtc = (Get-Date).ToUniversalTime().ToString("o")
                    bareRepository = $BareRepository
                    fastImportFile = $FastImportFile
                    refCount = $refs.Count
                    branchCount = $branches.Count
                    tagCount = $tags.Count
                    branches = @($branches)
                    tags = @($tags)
                }
                $report | ConvertTo-Json -Depth 4 |
                    Set-Content -LiteralPath (Join-Path $Paths.validation "validation.json") -Encoding utf8
            }
            finally {
                Pop-Location
            }

            if (-not $DryRun) {
                if (Test-Path -LiteralPath $ValidationRepository) {
                    throw "ValidationRepository must not already exist: $ValidationRepository"
                }
                Invoke-Native -Executable "git" -Arguments @("clone", $BareRepository, $ValidationRepository) -Description "git clone"
            }
        }

        Write-Host "History validation complete. Review validation.json and perform source comparison/build/tests."
    }

    "Push" {
        Test-BareRepository -Path $BareRepository
        if ([string]::IsNullOrWhiteSpace($GitHubUrl)) {
            throw "-GitHubUrl is required for Push."
        }

        if ($PSCmdlet.ShouldProcess($GitHubUrl, "Push reviewed history to GitHub")) {
            if ($DryRun) {
                Write-Host "DryRun: no push performed."
            }
            else {
                Push-Location $BareRepository
                try {
                    $remotes = & git remote
                    if ($remotes -notcontains "origin") {
                        Invoke-Native -Executable "git" -Arguments @("remote", "add", "origin", $GitHubUrl) -Description "git remote add"
                    }

                    if ($Mirror) {
                        Invoke-Native -Executable "git" -Arguments @("push", "--mirror", "origin") -Description "git push --mirror"
                    }
                    else {
                        Invoke-Native -Executable "git" -Arguments @("push", "--all", "origin") -Description "git push --all"
                        Invoke-Native -Executable "git" -Arguments @("push", "--tags", "origin") -Description "git push --tags"
                    }

                    Invoke-Native -Executable "git" -Arguments @("ls-remote", "--heads", "origin") -Description "git ls-remote heads"
                    Invoke-Native -Executable "git" -Arguments @("ls-remote", "--tags", "origin") -Description "git ls-remote tags"
                }
                finally {
                    Pop-Location
                }
            }
        }
    }
}
