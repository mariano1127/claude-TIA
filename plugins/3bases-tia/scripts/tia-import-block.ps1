<#
  Importa un bloque SimaticML (XML) en el PLC indicado, sobre el proyecto abierto en TIA Portal V21, y muestra el error exacto de TIA si falla.
  Uso: powershell -ExecutionPolicy Bypass -File tia-import-block.ps1 -ProjectPath "C:\...\Proyecto.ap21" -XmlPath ".\FC_x.xml" [-PlcName PLC_1] [-GroupPath "Sector/Automatico"]
  Reemplaza el bloque con el mismo nombre (ImportOptions.Override). No guarda ni compila.
  Se usa en lugar de update_block_logic del MCP cuando el bloque es grande o es el OB1 (patch sobre OB1 colgó TIA).
#>
param(
    [Parameter(Mandatory)][string]$XmlPath,
    [Parameter(Mandatory)][string]$ProjectPath,
    [string]$PlcName = 'PLC_1',
    [string]$GroupPath = ''
)
$ErrorActionPreference = 'Stop'
$apiDir = 'C:\Program Files\Siemens\Automation\Portal V21\PublicAPI\V21\net48'
foreach ($dll in 'Siemens.Engineering.Base.dll', 'Siemens.Engineering.Step7.dll') {
    [void][Reflection.Assembly]::LoadFrom((Join-Path $apiDir $dll))
}
function Get-Service2($obj, [type]$t) {
    $m = [Siemens.Engineering.IEngineeringServiceProvider].GetMethod('GetService')
    $m.MakeGenericMethod($t).Invoke($obj, $null)
}
function Find-Plc($items) {
    foreach ($di in $items) {
        $sc = Get-Service2 $di ([Siemens.Engineering.HW.Features.SoftwareContainer])
        if ($sc -and $sc.Software -is [Siemens.Engineering.SW.PlcSoftware] -and $sc.Software.Name -eq $PlcName) { return $sc.Software }
        $r = Find-Plc $di.DeviceItems; if ($r) { return $r }
    }
    return $null
}
$file = Get-Item (Resolve-Path $XmlPath)
$proc = [Siemens.Engineering.TiaPortal]::GetProcesses() |
    Where-Object { $_.ProjectPath -and $_.ProjectPath.FullName -ieq $ProjectPath } | Select-Object -First 1
if (-not $proc) { throw "No hay un TIA Portal abierto con $ProjectPath." }
$portal = $proc.Attach()
try {
    $project = $portal.Projects | Where-Object { $_.Path.FullName -ieq $ProjectPath } | Select-Object -First 1
    $devs = @($project.Devices) + @($project.UngroupedDevicesGroup.Devices) + @($project.DeviceGroups | ForEach-Object { $_.Devices })
    $sw = $null
    foreach ($d in $devs) { if (-not $sw) { $sw = Find-Plc $d.DeviceItems } }
    if (-not $sw) { throw "No se encontró el PLC '$PlcName'." }
    $grp = $sw.BlockGroup
    if ($GroupPath) {
        foreach ($g in $GroupPath.Split('/')) {
            $next = $grp.Groups | Where-Object Name -eq $g | Select-Object -First 1
            if (-not $next) { throw "No existe la carpeta '$g' en '$GroupPath'." }
            $grp = $next
        }
    }
    Write-Host "[INFO] Importando $($file.Name) en $($sw.Name)/$GroupPath..."
    try {
        $res = $grp.Blocks.Import($file, [Siemens.Engineering.ImportOptions]::Override)
        Write-Host "[DONE] Importado: $(($res | ForEach-Object Name) -join ', ')"
    } catch {
        $e = $_.Exception
        while ($e) { Write-Host "[FAIL] $($e.GetType().Name): $($e.Message)"; $e = $e.InnerException }
        exit 2
    }
} finally { $portal.Dispose() }
