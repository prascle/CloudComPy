# J1b - build "leger" CloudComPy pour CI GitHub Actions (Windows, Conda 3.12)
#
# Differences avec la procedure de reference build.ps1 :
#  - pas de dependances externes non-Conda (cork, FBX SDK, libigl, RDB SDK) :
#    les plugins qui les exigent sont desactives (QFBX, QRDB, QCORK, QMESH_BOOLEAN)
#  - PYTHONAPI_TRACES=1 obligatoire (cf. ci_linux_lean.sh)
#  - BUILD_REFERENCE_DOC=0 : pas de generation de documentation
#  - BUILD_PYPI=1 comme build.ps1 (preset wheel-windows) : le CMake installe le pyd,
#    envCloudComPy.bat et les wrappers de plugins directement dans le package
#  - pas de packaging wheel/7z ni de batterie CTest : pris en charge par le workflow
#  - smoke test d'import a la place des tests complets
#  - INSTALL_PREREQUISITE_LIBRARIES=0 comme build.ps1 (prerequis fournis par l'environnement Conda)
#
# Le script suppose l'environnement Conda deja active (micromamba activate CloudComPy312)
# et le toolkit MSVC charge depuis vcvars64 (via vswhere).

param([string]$PyMinor = "12")

$ErrorActionPreference = "Stop"

$CondaEnvName = "CloudComPy3$PyMinor"
$CondaRoot = $env:CONDA_PREFIX
$Library = Join-Path $CondaRoot "Library"

$ROOT = Split-Path -Parent $PSScriptRoot
$BUILD = Join-Path $ROOT "build-ci"
$INSTALL = Join-Path $ROOT "install-ci"
$CloudCompareVersion = "2.14.beta"

Write-Host "# --- J1b build leger CloudComPy (CI Windows) ---"
Write-Host "sources : $ROOT"
Write-Host "build   : $BUILD"
Write-Host "install : $INSTALL"
Write-Host "conda   : $CondaRoot ($CondaEnvName)"

# --- neutralisation du Qt Conda dans PATH (cf. build.ps1) ---
$env:PATH = ($env:PATH -split ';' | Where-Object { $_ -notmatch 'Library\\bin\\[Qq]t' }) -join ';'
Remove-Item Env:CMAKE_PREFIX_PATH -ErrorAction Ignore

# --- environnement MSVC (vcvars64) ---
$vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
if (-not (Test-Path $vswhere)) { throw "vswhere introuvable : $vswhere" }
$vsPath = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
$vcvars = Join-Path $vsPath "VC\Auxiliary\Build\vcvars64.bat"
if (-not (Test-Path $vcvars)) { throw "vcvars64.bat introuvable : $vcvars" }
$output = cmd /c "`"$vcvars`" && set"
foreach ($line in $output) {
    if ($line -match "^([^=]*)=(.*)$") {
        $name = $Matches[1]
        $value = $Matches[2].TrimEnd("`r")
        if ($name -match "^(PATH|INCLUDE|LIB|LIBPATH|TMP|TEMP|CMAKE|C|CXX)[^=]*$") {
            Set-Item -Path "env:$name" -Value $value
        }
    }
}
$cl = Get-Command cl.exe -ErrorAction SilentlyContinue
if ($null -eq $cl) {
    Write-Host "PATH : $env:PATH"
    throw "cl.exe introuvable apres chargement de vcvars64"
}
Write-Host "cl.exe : $($cl.Source)"

# --- mise a jour de la liste conda-list (diagnostics cote utilisateur) ---
$condaList = Join-Path $ROOT "building\conda-list_Windows11_3$PyMinor"
& micromamba list | Out-File -FilePath $condaList -Encoding utf8

if (Test-Path $BUILD) { Remove-Item -Recurse -Force $BUILD }
if (Test-Path $INSTALL) { Remove-Item -Recurse -Force $INSTALL }
New-Item -ItemType Directory -Force $BUILD | Out-Null

# EXPERIENCE CLASSE C (audit J2a 8.4), TERMINEE le 27/11/2026 : la pre-allocation
# Qt6_DIR a ete retiree (resolution identique via CMAKE_PREFIX_PATH prouvee par les
# runs reference/classe C). LECON DU RUN #65 (LNK2019 x19 dans qDracoIO) :
# DRACO_INCLUDE_DIRS/DRACO_LIBRARIES ne sont PAS redondants (le find_package(Draco)
# du paquet conda resout Draco_DIR mais ne fournit pas DRACO_LIBRARIES) -> classe B
# passee ci-dessous. Cf. audit 8.4 : un *_DIR utilise ne prouve pas que
# l autodetection suffit.

# J2c : le panneau constant des drapeaux est consomme via le preset
# ci-windows-lean (CMakePresets.json, resolution DJ4) ; le script ne passe
# plus que les chemins machine et la classe B (INSTALL_PREREQUISITE_LIBRARIES
# est porte par le preset, cf. D13).

$cmakeArgs = @(
    "-DCLOUDCOMPARE_VERSION=$CloudCompareVersion",
    "-DCONDA_BASE_DIRECTORY=$env:MAMBA_ROOT_PREFIX",
    "-DCONDA_ENV_NAME=$CondaEnvName",
    "-DCONDA_ROOT_DIRECTORY=$CondaRoot",
    "-DCMAKE_PREFIX_PATH=$Library",
    "-DCMAKE_INSTALL_PREFIX=$INSTALL",
    # J3c3 : meme mode de build que build.ps1 -All (preset wheel-windows) : le CMake
    # installe le pyd directement dans le package cloudComPy\ (BUILD_REFERENCE_DOC=0
    # garde les scripts d install postInstallPyPI - genBundle/genSphinxDoc - hors jeu).
    "-DBUILD_PYPI=1",
    # classe B depuis le run #65 : sans DRACO_LIBRARIES explicite, le plugin
    # qDracoIO compile mais ne lie pas draco.lib (LNK2019). Cf. audit 8.4 :
    # un *_DIR utilise ne prouve pas que l autodetection suffit.
    "-DDRACO_INCLUDE_DIRS=$Library/include",
    "-DDRACO_LIBRARIES=$Library/lib/draco.lib",
    "-DEIGEN_ROOT_DIR=$Library/include/eigen3",
    "-DOPENCASCADE_INC_DIR=$Library/include/opencascade",
    "-DOPENCASCADE_LIB_DIR=$Library/lib",
    "-DOPENCASCADE_DLL_DIR=$Library/bin",
    "-DOPENCASCADE_TBB_DLL_DIR=$Library/bin",
    "-DPYTHON_PREFERED_VERSION=3.$PyMinor",
    # stub neutre a la place du windeployqt Conda (Qt >= 6.9 refuse --openglwidgets/--concurrent)
    "-Dwin_deploy_qt=$ROOT\building\ci_windeployqt_stub.cmd"
)

Write-Host "# --- configuration CMake ---"
& cmake --preset ci-windows-lean @cmakeArgs
if ($LASTEXITCODE -ne 0) { throw "echec de la configuration CMake" }

Write-Host "# --- compilation (ninja) ---"
& cmake --build $BUILD
if ($LASTEXITCODE -ne 0) { throw "echec de la compilation" }

Write-Host "# --- installation ---"
& cmake --install $BUILD
if ($LASTEXITCODE -ne 0) { throw "echec de l'installation" }

Write-Host "# --- smoke test : import cloudComPy ---"
# __init__-Windows.py est concu pour le layout wheel : le package cloudComPy doit
# contenir le runtime complet (pyd, CloudCompare.exe, dll CloudCompare, plugins\,
# 5 dll Qt), car le chargeur Windows ne cherche les dependances du pyd que dans
# son propre dossier (plus les add_dll_directory de __init__) : une copie
# partielle limitee au pyd echoue avec l erreur 126 (DLL load failed).
# J3c3 : en BUILD_PYPI le sous-module CloudCompare installe son runtime
# (exe, dll, plugins) DIRECTEMENT dans $INSTALL\cloudComPy
# (CLOUDCOMPARE_DEST_FOLDER du fork) : le dossier CloudCompare\ n existe pas,
# aucun deplacement n est necessaire, l arbre installe suit deja le layout
# wheel des livrables. Garde defensive : si un CloudCompare\ existait
# (layout non-PyPI), on deplace son contenu dans le package.
$pkg = Join-Path $INSTALL "cloudComPy"
if (-not (Test-Path (Join-Path $pkg "_cloudComPy*.pyd"))) { throw "pyd absent du package a l install" }
$ccDir = Join-Path $INSTALL "CloudCompare"
if (Test-Path $ccDir) {
    Get-ChildItem -Path $ccDir -Force | Move-Item -Destination $pkg -Force
}
if (-not (Test-Path (Join-Path $pkg "CCCoreLib.dll"))) { throw "runtime CloudCompare absent du package (CCCoreLib.dll introuvable)" }
if (-not (Test-Path (Join-Path $pkg "plugins"))) { throw "dossier plugins absent du package" }
# dll Qt absentes de l arbre installe (windeployqt neutralise en CI) : les prendre
# dans l environnement Conda et les deposer dans le package.
$qtDlls = @("Qt6Core", "Qt6Gui", "Qt6Widgets", "Qt6OpenGL", "Qt6OpenGLWidgets")
foreach ($d in $qtDlls) {
    Copy-Item (Join-Path $Library ("bin\" + $d + ".dll")) $pkg -Force
}
# J3c3 : en BUILD_PYPI, $INSTALL\cloudComPy EST le package (plus un dossier
# fantome non-PyPI a supprimer) et BUILD_REFERENCE_DOC=0 n installe aucune
# doc : rien a consolider ici.

# smoke test instrumente : le run precedent a gelé sans aucune sortie (tué après 3 h).
# - sortie non bufferisée + jalons d'impression pour localiser l'étape bloquante ;
# - chien de garde : au bout de 10 minutes le processus est tué et la sortie partielle
#   est affichée ;
# - QT_QPA_PLATFORM=offscreen pour éviter toute dépendance à un plugin plateforme
#   si un QApplication est créé à l'init.
# J3c3 : le smoke test passe UNIQUEMENT par le package : son __init__ importe le
# module natif en relatif (from ._cloudComPy) et appelle lui-meme initCC/initCloudCompare.
# Un import absolu prealable de _cloudComPy chargerait le pyd une seconde fois dans le
# meme processus (double initialisation native : segfault 0xC0000005).
$env:PYTHONPATH = $INSTALL
$env:QT_QPA_PLATFORM = "offscreen"
$smoke = Join-Path $BUILD "smoke_test_ci.py"
$smokeOut = Join-Path $BUILD "smoke_test_ci.out"
$smokeErr = Join-Path $BUILD "smoke_test_ci.err"
# J3c3 : verdict du run precedent (j3c3-19) : qoffscreen.dll EST present dans
# le conda (Library\plugins), mais l essai A a gele quand meme. EXPLIQUE AU
# CODE (pybind11/__init__-Windows.py.in, section 4) : le __init__ du package
# ECRASE QT_QPA_PLATFORM_PLUGIN_PATH avec <package>\platforms (dossier
# inexistant en CI) : la variable d env positionnee avant l import etait
# neutralisee par l import lui-meme. Le layout wheel ATTEND donc un dossier
# platforms\ dans le package. Autre lecon du run : l essai B (QT_DEBUG_PLUGINS)
# est reste muet car sans console Windows, Qt route ses messages vers
# OutputDebugString, invisibles dans le pipe stderr ; il faut
# QT_ASSUME_STDERR_HAS_CONSOLE=1 pour les capturer.
# Experience TEMPORAIRE en un seul run :
#  - copier les plugins plateforme Qt du conda dans <package>\platforms
#    (le test du layout vise, pas un contournement) ;
#  - essai A : import complet SANS variable d env supplementaire (le
#    __init__ configure lui-meme les chemins) : si l import passe, le
#    diagnostic est clos et le fix CI = embarquer platforms\ dans le package ;
#  - essai B (si A echoue) : QT_DEBUG_PLUGINS=1 + QT_ASSUME_STDERR_HAS_CONSOLE=1
#    pour lister les chemins reellement explores par Qt, cette fois visibles.
# recherche du plugin plateforme Qt dans l environnement Conda (layout variable
# selon le paquet qt6 : plugins\, lib\qt6\plugins\, ...)
$qtPlugRoot = ""
$qtPlatform = "offscreen"
foreach ($cand in @((Join-Path $Library "plugins"), (Join-Path $Library "lib\qt6\plugins"))) {
    if (Test-Path (Join-Path $cand "platforms\qoffscreen.dll")) { $qtPlugRoot = $cand; break }
}
if (-not $qtPlugRoot) {
    $hit = Get-ChildItem -Path $Library -Recurse -Filter "qoffscreen.dll" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($hit) { $qtPlugRoot = Split-Path -Parent (Split-Path -Parent $hit.FullName) }
}
if (-not $qtPlugRoot) {
    $hit = Get-ChildItem -Path $Library -Recurse -Filter "qwindows.dll" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($hit) { $qtPlugRoot = Split-Path -Parent (Split-Path -Parent $hit.FullName); $qtPlatform = "windows" }
}
if ($qtPlugRoot) {
    Write-Host "plugin plateforme Qt conda : $qtPlugRoot (plateforme $qtPlatform)"
} else {
    Write-Host "plugin plateforme Qt conda : INTROUVABLE (ni qoffscreen.dll ni qwindows.dll sous $Library)"
}
# j3c3-20 : le layout wheel attend <package>\platforms : on y copie les plugins
# plateforme Qt du conda (qoffscreen.dll, qwindows.dll, ...) avant le smoke.
$pkgPlatforms = Join-Path $pkg "platforms"
if ($qtPlugRoot -and (Test-Path (Join-Path $qtPlugRoot "platforms"))) {
    New-Item -ItemType Directory -Force $pkgPlatforms | Out-Null
    Copy-Item -Path (Join-Path $qtPlugRoot "platforms\*.dll") -Destination $pkgPlatforms -Force
    Write-Host "package platforms\ : $((Get-ChildItem $pkgPlatforms | Select-Object -ExpandProperty Name) -join ', ') (copies depuis $qtPlugRoot\platforms)"
} else {
    Write-Host "package platforms\ : aucune copie possible (plugins Qt du conda introuvables)"
}
Set-Content -Path $smoke -Value @(
    "import os",
    "import subprocess",
    "import sys",
    "import time",
    "_builddir = os.path.normpath(r'$BUILD')",
    "_child = os.path.join(_builddir, 'smoke_child_ci.py')",
    "# enfant : import complet du package, pile dumpee toutes les 60 s si gel",
    "_src = [",
    "    'import faulthandler',",
    "    'faulthandler.dump_traceback_later(60, repeat=True)',",
    "    'import cloudComPy as cc',",
    "    'faulthandler.cancel_dump_traceback_later()',",
    "    'print(cc._cloudComPy.__file__, flush=True)',",
    "    'print(cc.getScalarType(), flush=True)',",
    "    'print(' + chr(39) + 'IMPORT OK' + chr(39) + ', flush=True)',",
    "]",
    "with open(_child, 'w') as _f:",
    "    _f.write(chr(10).join(_src) + chr(10))",
    "_TIMEOUT = 150",
    "_deadline = time.time() + 20 * 60",
    "def _run(label, extra_env):",
    "    if time.time() > _deadline:",
    "        print('>>> %s : essai non joue (budget temps epuise)' % label, flush=True)",
    "        return None",
    "    print('=== essai %s ===' % label, flush=True)",
    "    _env = dict(os.environ)",
    "    _env.update(extra_env)",
    "    try:",
    "        _r = subprocess.run([sys.executable, '-u', _child], capture_output=True, text=True, timeout=_TIMEOUT, env=_env)",
    "        print(_r.stdout, flush=True)",
    "        if _r.stderr:",
    "            print(_r.stderr, flush=True)",
    "        _ok = (_r.returncode == 0) and ('IMPORT OK' in _r.stdout)",
    "    except subprocess.TimeoutExpired as _e:",
    "        _out = _e.stdout if isinstance(_e.stdout, str) else (_e.stdout or b'').decode('utf-8', 'replace')",
    "        _err = _e.stderr if isinstance(_e.stderr, str) else (_e.stderr or b'').decode('utf-8', 'replace')",
    "        print(_out, flush=True)",
    "        if _err:",
    "            print(_err, flush=True)",
    "        _ok = False",
    "    print('>>> %s : %s' % (label, 'PASS' if _ok else 'GEL'), flush=True)",
    "    return _ok",
    "_okA = _run('A : import avec le dossier platforms du package complete', {})",
    "if _okA:",
    "    print('VERDICT : le gel etait bien le plugin plateforme Qt ; il manquait le dossier platforms dans le package ; fix CI acquis', flush=True)",
    "    sys.exit(0)",
    "if _okA is None:",
    "    print('VERDICT : budget temps epuise', flush=True)",
    "    sys.exit(1)",
    "_b_extra = {'QT_DEBUG_PLUGINS': '1', 'QT_ASSUME_STDERR_HAS_CONSOLE': '1'}",
    "_okB = _run('B : diagnostic QT_DEBUG_PLUGINS avec sortie Qt forcee vers stderr', _b_extra)",
    "if _okB:",
    "    print('VERDICT : import OK avec QT_DEBUG_PLUGINS : inattendu, a analyser', flush=True)",
    "    sys.exit(0)",
    "print('VERDICT : gel persistant meme avec le dossier platforms dans le package : lire la sortie de B (chemins Qt), hypothese a revoir', flush=True)",
    "sys.exit(1)"
)
Write-Host "# --- smoke test : import cloudComPy (package platforms complete, watchdog 45 min) ---"
$proc = Start-Process -FilePath "python" -ArgumentList "-u", "`"$smoke`"" -NoNewWindow -PassThru `
    -RedirectStandardOutput $smokeOut -RedirectStandardError $smokeErr
if (-not $proc.WaitForExit(2700000)) {
    try { $proc.Kill() } catch { Stop-Process -Id $proc.Id -Force -ErrorAction Ignore }
    Write-Host "### SMOKE TEST : TIMEOUT (ETAPE BLOQUANTE VOIR CI-DESSOUS) ###"
    Write-Host "--- stdout partiel ---"
    Get-Content $smokeOut -ErrorAction Ignore
    Write-Host "--- stderr partiel ---"
    Get-Content $smokeErr -ErrorAction Ignore
    throw "timeout du smoke test d'import cloudComPy (etape bloquante voir ci-dessus)"
}
Write-Host "--- stdout ---"
Get-Content $smokeOut -ErrorAction Ignore
Write-Host "--- stderr ---"
Get-Content $smokeErr -ErrorAction Ignore
if ($proc.ExitCode -ne 0) { throw "echec du smoke test d'import cloudComPy (code $($proc.ExitCode))" }

Write-Host "# --- J1b Windows : build leger termine avec succes ---"
