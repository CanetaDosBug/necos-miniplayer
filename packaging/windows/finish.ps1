# Finishes the folder that windeployqt filled: adds the one thing it can't (the Visual C++ runtime
# as plain files, so the app opens on a fresh Windows without installing anything else) and takes
# out what the app never loads.
#
#     packaging/windows/finish.ps1 <folder of the app>
#
# Run it where msvc-dev-cmd (or a Visual Studio prompt) has set VCToolsRedistDir.
param([Parameter(Mandatory)][string]$App)
$ErrorActionPreference = 'Stop'

$runtime = @(Get-Item (Join-Path $env:VCToolsRedistDir 'x64\Microsoft.VC*.CRT'))
if ($runtime.Count -ne 1) { throw "$($runtime.Count) Visual C++ runtimes in $env:VCToolsRedistDir" }
Copy-Item (Join-Path $runtime[0].FullName '*.dll') $App
foreach ($name in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
    if (-not (Test-Path (Join-Path $App $name))) { throw "$name is missing" }
}

$unused = @(
    'vc_redist.x64.exe'                                  # the installer of the files copied above
    'opengl32sw.dll', 'dxcompiler.dll', 'dxil.dll'       # the app draws with Direct3D 11
    'qmltooling', 'generic', 'position'                  # QML debugger, touch tables, GPS
    'styles'                                             # Windows' looks for the menus: the app has its own
    'resources\qtwebengine_devtools_resources.pak'       # Chromium's developer tools
    # The styles of Qt's controls besides the one used (Fusion, which builds on Basic).
    'qml\QtQuick\NativeStyle'
    foreach ($style in 'FluentWinUI3', 'Imagine', 'Material', 'Universal', 'Windows') {
        "qml\QtQuick\Controls\$style"
        "Qt6QuickControls2$style.dll"
        "Qt6QuickControls2${style}StyleImpl.dll"
    }
)
foreach ($name in $unused) {
    $path = Join-Path $App $name
    if (Test-Path $path) { Remove-Item $path -Recurse -Force }
}

# The app speaks English and Portuguese; Chromium falls back to en-US by itself.
Get-ChildItem (Join-Path $App 'translations\qt_*.qm') |
    Where-Object Name -NotIn 'qt_en.qm', 'qt_pt_BR.qm' | Remove-Item
Get-ChildItem (Join-Path $App 'translations\qtwebengine_locales\*.pak') |
    Where-Object Name -NotIn 'en-US.pak', 'pt-BR.pak' | Remove-Item

$size = (Get-ChildItem $App -Recurse -File | Measure-Object Length -Sum).Sum
'{0}: {1:N0} MB' -f $App, ($size / 1MB)
