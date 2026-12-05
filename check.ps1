[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet("all", "manifests", "tests", "brief", "sidecars", "links", "attributions", "room", "cluster")]
    [string]$Command = "all",

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$RemainingArgs
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $RepoRoot

$Python = Join-Path $RepoRoot ".venv\Scripts\python.exe"
$ManifestBudget = "manifests\12_interiors_furniture.json"

function Ensure-Python {
    if (-not (Test-Path $Python)) {
        Write-Host "Creating project virtual environment..."
        & python -m venv .venv
        if ($LASTEXITCODE -ne 0) { throw "Could not create .venv (exit $LASTEXITCODE)." }
    }

    & $Python -c "import jsonschema" 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Installing pinned validation dependencies..."
        & $Python -m pip install -r requirements-dev.txt
        if ($LASTEXITCODE -ne 0) { throw "Dependency installation failed (exit $LASTEXITCODE)." }
    }
}

function Invoke-SidecarChecks {
    $SidecarDir = if ($env:SIDECARS) { $env:SIDECARS } else { "assets" }
    if (-not (Test-Path $SidecarDir)) { Write-Host "Skipped: no sidecar directory '$SidecarDir'."; return }
    $Files = Get-ChildItem -Path $SidecarDir -Filter "*.sidecar.json" -File -Recurse
    if (-not $Files) { Write-Host "Skipped: no *.sidecar.json files in '$SidecarDir'."; return }
    foreach ($File in $Files) { Invoke-PythonCheck @("scripts/validate_asset_sidecar.py", $File.FullName) }
}

function Invoke-BriefCheck {
    $Brief = if ($env:PROJECT_BRIEF) { $env:PROJECT_BRIEF } else { "docs/project-brief.json" }
    if (-not (Test-Path $Brief)) { throw "Missing $Brief. Copy templates/project-brief.example.json and fill confirmed values first." }
    Invoke-PythonCheck @("scripts/validate_project_brief.py", $Brief)
}

function Invoke-PythonCheck {
    param([string[]]$PythonArguments)
    & $Python @PythonArguments
    if ($LASTEXITCODE -ne 0) { throw "Validation command failed (exit $LASTEXITCODE): python $($PythonArguments -join ' ')" }
}

Ensure-Python

switch ($Command) {
    "all" {
        Write-Host "== Manifest validation =="
        Invoke-PythonCheck @("scripts/validate_manifests.py")
        Write-Host "== Unit tests =="
        Invoke-PythonCheck @("-m", "unittest", "discover", "-s", "tests", "-v")
        $BriefPath = if ($env:PROJECT_BRIEF) { $env:PROJECT_BRIEF } else { "docs/project-brief.json" }
        if (Test-Path $BriefPath) { Write-Host "== G0 project brief =="; Invoke-BriefCheck } else { Write-Host "G0 brief skipped: $BriefPath not created yet." }
        Write-Host "== Link checks =="
        Invoke-PythonCheck (@("scripts/check_links.py") + $RemainingArgs)
        Write-Host "== Provenance sidecars =="; Invoke-SidecarChecks
        Write-Host "== Attributions =="
        $SidecarDir = if ($env:SIDECARS) { $env:SIDECARS } else { "assets" }
        if (Test-Path $SidecarDir) {
            Invoke-PythonCheck @("scripts/attributions.py", "--sidecars", $SidecarDir, "--out", "ATTRIBUTIONS.md")
        } else {
            Write-Host "Skipped: no sidecar directory '$SidecarDir' exists yet."
        }
    }
    "manifests" { Invoke-PythonCheck @("scripts/validate_manifests.py") }
    "tests" { Invoke-PythonCheck @("-m", "unittest", "discover", "-s", "tests", "-v") }
    "brief" { Invoke-BriefCheck }
    "sidecars" { Invoke-SidecarChecks }
    "links" { Invoke-PythonCheck (@("scripts/check_links.py") + $RemainingArgs) }
    "attributions" {
        $SidecarDir = if ($env:SIDECARS) { $env:SIDECARS } else { "assets" }
        if (Test-Path $SidecarDir) {
            Invoke-PythonCheck (@("scripts/attributions.py", "--sidecars", $SidecarDir, "--out", "ATTRIBUTIONS.md") + $RemainingArgs)
        } else {
            Write-Host "Skipped: no sidecar directory '$SidecarDir' exists yet."
        }
    }
    "room" {
        if (-not $RemainingArgs -or $RemainingArgs.Count -lt 1) { throw "Usage: .\check.ps1 room path\to\room.glb" }
        Invoke-PythonCheck @("scripts/audit_glb.py", $RemainingArgs[0], "--room", "--budget-from", $ManifestBudget)
    }
    "cluster" {
        if (-not $RemainingArgs -or $RemainingArgs.Count -lt 1) { throw "Usage: .\check.ps1 cluster street.glb room1.glb ..." }
        Invoke-PythonCheck (@("scripts/audit_cluster.py") + $RemainingArgs + @("--budget-from", $ManifestBudget))
    }
}

Write-Host "AS check '$Command' completed. Any skipped/unverified gates are listed above."
