<#
  Crea una conexión HMI entre un panel y un PLC del proyecto abierto en TIA Portal V21, usando
  CommunicationManagement.Connections.Create<HmiConnection>() (manual Openness V21: "Creating a Communication Connection").
  Sirve para paneles Classic (Comfort) y otros que expongan el servicio CommunicationManagement.
  Por defecto es VISTA PREVIA: muestra los extremos encontrados y las conexiones existentes, y no cambia nada.
  Con -Aplicar crea la conexión. No guarda ni compila.
  Uso: powershell -ExecutionPolicy Bypass -File tia-hmi-conexion.ps1 -ProjectPath "C:\...\Proyecto.ap21" -Panel HMI_Comfort -Plc PLC_1 [-Nombre HMI_Connection_2] [-Aplicar]
  -Panel: nombre del equipo HMI. -Plc: nombre del módulo CPU (device item), por ejemplo PLC_1.
#>
param(
    [Parameter(Mandatory)][string]$ProjectPath,
    [Parameter(Mandatory)][string]$Panel,
    [Parameter(Mandatory)][string]$Plc,
    [string]$Nombre = '',
    [switch]$Aplicar
)
$ErrorActionPreference = 'Stop'
$apiDir = 'C:\Program Files\Siemens\Automation\Portal V21\PublicAPI\V21\net48'
[void][Reflection.Assembly]::LoadFrom((Join-Path $apiDir 'Siemens.Engineering.Base.dll'))

function Get-Svc($obj, [type]$t) {
    $m = [Siemens.Engineering.IEngineeringServiceProvider].GetMethod('GetService')
    $m.MakeGenericMethod($t).Invoke($obj, $null)
}
function Get-AllItems($items) { foreach ($i in $items) { $i; Get-AllItems $i.DeviceItems } }
function Get-EthNode($items) {
    foreach ($i in (Get-AllItems $items)) {
        $ni = Get-Svc $i ([Siemens.Engineering.HW.Features.NetworkInterface])
        if ($ni) { foreach ($n in $ni.Nodes) { if ("$($n.NodeType)" -eq 'Ethernet') { return $n } } }
    }
    return $null
}

$proc = [Siemens.Engineering.TiaPortal]::GetProcesses() |
    Where-Object { $_.ProjectPath -and $_.ProjectPath.FullName -ieq $ProjectPath } | Select-Object -First 1
if (-not $proc) { throw "No hay un TIA Portal abierto con $ProjectPath." }
$portal = $proc.Attach()
try {
    $project = $portal.Projects | Where-Object { $_.Path.FullName -ieq $ProjectPath } | Select-Object -First 1
    $devs = @($project.Devices) + @($project.UngroupedDevicesGroup.Devices) + @($project.DeviceGroups | ForEach-Object { $_.Devices }) | Where-Object { $_ }

    $hmiDev = $devs | Where-Object Name -eq $Panel | Select-Object -First 1
    if (-not $hmiDev) { throw "No existe el equipo '$Panel'." }
    $plcItem = $null; $plcDev = $null
    foreach ($d in $devs) { $x = Get-AllItems $d.DeviceItems | Where-Object Name -eq $Plc | Select-Object -First 1; if ($x) { $plcItem = $x; $plcDev = $d; break } }
    if (-not $plcItem) { throw "No existe el módulo '$Plc'." }

    # Servicio de conexiones del panel: debe ser el del módulo de runtime (el que contiene el software HMI,
    # p. ej. HMI_RT_1). Verificado 2026-12-14: la conexión integrada que funciona cuelga de HMI_RT_1;
    # crearla desde la raíz del equipo da EngineeringTargetInvocationException.
    $cm = $null; $cmItem = $null
    foreach ($i in (Get-AllItems $hmiDev.DeviceItems)) {
        $sc = Get-Svc $i ([Siemens.Engineering.HW.Features.SoftwareContainer])
        if ($sc -and $sc.Software) {
            $s = Get-Svc $i ([Siemens.Engineering.HW.Features.CommunicationManagement])
            if ($s) { $cm = $s; $cmItem = $i; break }
        }
    }
    if (-not $cm) { throw "El panel '$Panel' no expone el servicio CommunicationManagement." }

    $hmiNode = Get-EthNode $hmiDev.DeviceItems
    $plcNode = Get-EthNode $plcItem.DeviceItems
    if (-not $hmiNode) { throw "El panel no tiene una interfaz Ethernet." }
    if (-not $plcNode) { throw "El PLC no tiene una interfaz Ethernet." }
    $ipH = $hmiNode.GetAttribute('Address'); $ipP = $plcNode.GetAttribute('Address')
    $subH = $hmiNode.ConnectedSubnet; $subP = $plcNode.ConnectedSubnet

    Write-Host "[INFO] Servicio de conexiones en: $($cmItem.Name)"
    Write-Host "[INFO] Panel: $Panel  nodo $($hmiNode.Name)  IP $ipH  subred $(if ($subH) { $subH.Name } else { '<ninguna>' })"
    Write-Host "[INFO] PLC:   $Plc  nodo $($plcNode.Name)  IP $ipP  subred $(if ($subP) { $subP.Name } else { '<ninguna>' })"
    Write-Host "[INFO] Conexiones existentes en el panel: $(@($cm.Connections).Count)"
    foreach ($c in $cm.Connections) { Write-Host "       - $($c.ConnectionType)  válida=$($c.IsValid)  socio=$($c.PartnerTarget.Name)" }
    if (-not $subH -or -not $subP -or $subH.Name -ne $subP.Name) { throw "El panel y el PLC no están en la misma subred." }

    if (-not $Aplicar) { Write-Host "[PREVIEW] Se crearía una HmiConnection $Panel -> $Plc$(if ($Nombre) { " llamada '$Nombre'" }). Ejecutar con -Aplicar para crearla."; return }

    $create = $cm.Connections.GetType().GetMethod('Create').MakeGenericMethod([Siemens.Engineering.HW.CommunicationConnections.HmiConnection])
    try {
        # PowerShell envuelve los objetos en PSObject; Invoke necesita los objetos .NET reales.
        $argsCreate = [object[]]@($hmiNode.psobject.BaseObject, $plcItem.psobject.BaseObject, $plcNode.psobject.BaseObject)
        $conn = $create.Invoke($cm.Connections.psobject.BaseObject, $argsCreate)
    } catch {
        $e = $_.Exception; while ($e) { Write-Host "[FAIL] $($e.GetType().Name): $($e.Message)"; $e = $e.InnerException }; exit 2
    }
    if ($Nombre) { try { $conn.LocalConnectionName = $Nombre } catch { Write-Host "[WARN] No se pudo poner el nombre: $($_.Exception.Message)" } }
    Write-Host "[DONE] Creada: $($conn.LocalConnectionName)  tipo=$($conn.ConnectionType)  válida=$($conn.IsValid)  socio=$($conn.PartnerTarget.Name)  subred=$($conn.LocalSubnetName)"
} finally { $portal.Dispose() }
