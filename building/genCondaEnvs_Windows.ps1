# Build or update the conda environments for the Windows builds, from the .yml files.
# Windows analogue of genCondaEnvs_Ubuntu.sh (milestone J2d for the Linux loop,
# J3a for the conda-list reference): same create-then-update fallback, same
# solver/channel settings, and the committed reference conda-list_Windows11_3xx
# is refreshed from the environment actually built.
#
# Usage: .\genCondaEnvs_Windows.ps1 [PYMINOR ...]     (default: all supported versions 11 12 13 14 15)

param(
    [Parameter(Position=0, ValueFromRemainingArguments=$true)]
    [string[]]$PyMinors = @()
)

$ErrorActionPreference = 'Stop'

Write-Host "# --- build conda environments ---"

Set-Location $PSScriptRoot

# conda installation, same convention as build.ps1
$CondaBase = "$Home/miniconda3"
if (-not (Test-Path $CondaBase)) {
    $CondaBase = "$Home/anaconda3"
}
if (-not (Test-Path $CondaBase)) {
    Write-Host "Error: conda installation not found (expected $Home/miniconda3 or $Home/anaconda3)" -ForegroundColor Red
    exit 1
}

# conda commands available in this PowerShell session (idempotent)
& "$CondaBase\shell\condabin\conda-hook.ps1"

conda install -y -n base mamba -c conda-forge
conda update -y -n base -c defaults conda
conda config --set solver libmamba
conda config --set channel_priority strict

function Error-Exit([string]$message) {
    Write-Host "Error $message" -ForegroundColor Red
    exit 1
}

if ($PyMinors.Count -eq 0) {
    $PyMinors = @("11", "12", "13", "14", "15")
}

foreach ($py in $PyMinors) {
    $CondaEnv = "CloudComPy3$py"                                                          # conda environment name
    $YmlFile = "CloudComPy3${py}Qt6_Windows.yml"
    Write-Host "# --- conda environment $CondaEnv ---"
    if (-not (Test-Path $YmlFile)) {
        Error-Exit "missing $YmlFile, environment $CondaEnv cannot be built"
    }
    conda activate
    mamba env create -y -n $CondaEnv -f $YmlFile
    if ($LASTEXITCODE -ne 0) {
        Write-Host "env create failed (existing environment?), fallback to env update"
        mamba env update -y -n $CondaEnv -f $YmlFile
        if ($LASTEXITCODE -ne 0) {
            Error-Exit "conda environment $CondaEnv cannot be built"
        }
    }
    conda activate $CondaEnv
    conda list > "conda-list_Windows11_3$py"
    conda deactivate
}

Write-Host "# --- done ---"
