<#
  Rediseño profesional de la pantalla "Cinta" (WinCC Unified, 800x480) según CLAUDE.md §6.
  -DryRun : solo lee y muestra el plan. Sin -DryRun: borra los objetos actuales de "Cinta" y crea el nuevo diseño,
            todo en una transacción (si algo falla, se deshace completo). No guarda ni compila.
#>
param([switch]$DryRun, [string]$ProjectPath = 'C:\Users\usuario\Documents\Automation\Project1\Project1.ap21')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$apiDir = 'C:\Program Files\Siemens\Automation\Portal V21\PublicAPI\V21\net48'
foreach ($dll in 'Siemens.Engineering.Base.dll','Siemens.Engineering.Step7.dll','Siemens.Engineering.WinCCUnified.dll') { [void][Reflection.Assembly]::LoadFrom((Join-Path $apiDir $dll)) }

# ---------- Paleta (CLAUDE.md §6) ----------
$C = @{
  Fondo='#E4E6E9'; Panel='#F3F4F6'; Barra='#D3D8DF'; Borde='#A7AFBA'; Texto='#1F2933'; Texto2='#5B6573'
  Valor='#0B3D91'; Boton='#D9DDE3'; Marcha='#2E7D32'; Parado='#7A828C'; Falla='#D32F2F'; Info='#0288D1'
}
$ScreenName = 'Cinta'

# ---------- Diseño ----------
# Kind: Rect | Text | Button | Circle.  Vis = script JS que devuelve bool para 'Visible'.  TextJs = script para 'Text'.
$Items = @(
  # Cabecera
  @{K='Rect';  N='Hdr_Fondo';     L=0;   T=0;   W=800; H=48;  Back=$C.Barra; Border=$C.Borde; BW=0}
  @{K='Text';  N='Hdr_Titulo';    L=16;  T=8;   W=420; H=32;  Text='CINTA TRANSPORTADORA'; Fore=$C.Texto; Size=20; Bold=$true}
  @{K='Text';  N='Hdr_Sistema';   L=500; T=8;   W=284; H=32;  Text='Sistema'; Fore=$C.Texto2; Size=14; Align='Right'
     TextJs='return Tags("Sistema_Habilitado").Read() ? "Sistema: HABILITADO" : "Sistema: DESHABILITADO";'; Trig='Sistema_Habilitado'}
  # Tarjeta Estado
  @{K='Rect';  N='Est_Panel';     L=16;  T=64;  W=440; H=352; Back=$C.Panel; Border=$C.Borde; BW=1}
  @{K='Text';  N='Est_Titulo';    L=32;  T=72;  W=400; H=28;  Text='ESTADO DEL PROCESO'; Fore=$C.Texto2; Size=13; Bold=$true}
  @{K='Text';  N='Est_LblNivel';  L=32;  T=120; W=180; H=28;  Text='Nivel tolva'; Fore=$C.Texto2; Size=14}
  @{K='Circle';N='Est_NivelOn';   L=228; T=122; W=24;  H=24;  Back=$C.Marcha; Border=$C.Borde; Vis='return Tags("Sensor_Nivel").Read();'; Trig='Sensor_Nivel'}
  @{K='Circle';N='Est_NivelOff';  L=228; T=122; W=24;  H=24;  Back=$C.Panel;  Border=$C.Parado; Vis='return !Tags("Sensor_Nivel").Read();'; Trig='Sensor_Nivel'}
  @{K='Text';  N='Est_Nivel';     L=264; T=120; W=180; H=28;  Text='Nivel'; Fore=$C.Valor; Size=16; Bold=$true
     TextJs='return Tags("Sensor_Nivel").Read() ? "Nivel OK" : "Nivel Bajo";'; Trig='Sensor_Nivel'}
  @{K='Text';  N='Est_LblMotor';  L=32;  T=180; W=180; H=28;  Text='Motor cinta'; Fore=$C.Texto2; Size=14}
  @{K='Circle';N='Est_MotorOn';   L=228; T=182; W=24;  H=24;  Back=$C.Marcha; Border=$C.Borde; Vis='return Tags("Motor_Marcha").Read();'; Trig='Motor_Marcha'}
  @{K='Circle';N='Est_MotorOff';  L=228; T=182; W=24;  H=24;  Back=$C.Panel;  Border=$C.Parado; Vis='return !Tags("Motor_Marcha").Read();'; Trig='Motor_Marcha'}
  @{K='Text';  N='Est_Motor';     L=264; T=180; W=180; H=28;  Text='Motor'; Fore=$C.Valor; Size=16; Bold=$true
     TextJs='return Tags("Motor_Marcha").Read() ? "Marcha" : "Parado";'; Trig='Motor_Marcha'}
  @{K='Text';  N='Est_LblVel';    L=32;  T=240; W=180; H=28;  Text='Consigna variador'; Fore=$C.Texto2; Size=14}
  @{K='Text';  N='Est_Vel';       L=264; T=240; W=180; H=28;  Text='0 %'; Fore=$C.Valor; Size=16; Bold=$true
     TextJs='return Tags("Motor_Marcha").Read() ? "50 %  (5 V)" : "0 %  (0 V)";'; Trig='Motor_Marcha'}
  @{K='Text';  N='Est_Aviso';     L=32;  T=360; W=410; H=40;  Text='Aviso'; Fore=$C.Info; Size=13
     TextJs='return (Tags("Sistema_Habilitado").Read() && !Tags("Sensor_Nivel").Read()) ? "Esperando material en tolva" : "";'; Trig='Sistema_Habilitado'}
  # Tarjeta Comandos
  @{K='Rect';  N='Cmd_Panel';     L=472; T=64;  W=312; H=352; Back=$C.Panel; Border=$C.Borde; BW=1}
  @{K='Text';  N='Cmd_Titulo';    L=488; T=72;  W=280; H=28;  Text='COMANDOS'; Fore=$C.Texto2; Size=13; Bold=$true}
  @{K='Button';N='Cmd_Marcha';    L=504; T=120; W=248; H=100; Text='MARCHA'; Back=$C.Boton; Border=$C.Marcha; BW=3; Fore=$C.Marcha; Size=20; Bold=$true; Tag='HMI_Marcha'}
  @{K='Button';N='Cmd_Parada';    L=504; T=248; W=248; H=100; Text='PARADA'; Back=$C.Boton; Border=$C.Falla;  BW=3; Fore=$C.Falla;  Size=20; Bold=$true; Tag='HMI_Parada'}
  # Pie
  @{K='Rect';  N='Pie_Fondo';     L=0;   T=432; W=800; H=48;  Back=$C.Barra; Border=$C.Borde; BW=0}
  @{K='Text';  N='Pie_Pantalla';  L=16;  T=440; W=500; H=32;  Text='N2 · Cinta de alimentación desde tolva'; Fore=$C.Texto2; Size=12}
)

function Get-Service2($obj, [type]$t) { $m=[Siemens.Engineering.IEngineeringServiceProvider].GetMethod('GetService'); $m.MakeGenericMethod($t).Invoke($obj,$null) }
function New-Generic($comp, [type]$t, [string]$name) {
  $m = $comp.GetType().GetMethods() | ? { $_.Name -eq 'Create' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 } | select -First 1
  $m.MakeGenericMethod($t).Invoke($comp, @($name)) }
function Col([string]$hex) { [System.Drawing.ColorTranslator]::FromHtml($hex) }
function Set-Ml($ml, [string]$text) {
  $item = $ml.Items | select -First 1
  $item.Text = "<body><p>$([System.Security.SecurityElement]::Escape($text))</p></body>" }
$warn = New-Object System.Collections.Generic.List[string]
function Try-Set($o, [string]$prop, $val) {
  try { if ($o.GetType().GetProperty($prop)) { $o.$prop = $val } else { $warn.Add("$($o.Name): sin propiedad $prop") } }
  catch { $warn.Add("$($o.Name).$prop -> $($_.Exception.InnerException.Message)") } }

$proc = [Siemens.Engineering.TiaPortal]::GetProcesses() | ? { $_.ProjectPath -and $_.ProjectPath.FullName -ieq $ProjectPath } | select -First 1
if (-not $proc) { throw "No hay TIA abierto con $ProjectPath" }
$portal = $proc.Attach(); $access = $null; $tx = $null
try {
  $project = $portal.Projects | ? { $_.Path.FullName -ieq $ProjectPath } | select -First 1
  $rt = ($project.Devices | ? Name -eq 'HMI_1').DeviceItems | ? Name -eq 'HMI_RT_1'
  $sw = (Get-Service2 $rt ([Siemens.Engineering.HW.Features.SoftwareContainer])).Software
  $screen = $sw.Screens | ? Name -eq $ScreenName | select -First 1
  if (-not $screen) { throw "No existe la pantalla $ScreenName" }
  $old = @($screen.ScreenItems)
  "[INFO] Proyecto modificado sin guardar: $($project.IsModified)"
  "[INFO] Pantalla '$ScreenName' ($($screen.Width)x$($screen.Height)) tiene $($old.Count) objetos: " + (($old | % Name) -join ', ')

  if ($DryRun) {
    "[PLAN] Borrar esos $($old.Count) objetos y poner fondo $($C.Fondo)."
    "[PLAN] Crear $($Items.Count) objetos:"
    foreach ($i in $Items) {
      $x = @(); if ($i.Text) { $x += "'$($i.Text)'" }; if ($i.Back) { $x += "fondo $($i.Back)" }
      if ($i.Tag) { $x += "apretar/soltar -> $($i.Tag)=1/0" }; if ($i.TextJs) { $x += 'texto dinámico' }; if ($i.Vis) { $x += 'visible según tag' }
      "[PLAN]   {0,-6} {1,-13} ({2},{3}) {4}x{5}  {6}" -f $i.K, $i.N, $i.L, $i.T, $i.W, $i.H, ($x -join ' · ')
    }
    "[INFO] Fin DRYRUN. No se cambió nada."; return
  }

  $access = $portal.ExclusiveAccess('TP cinta: pantalla profesional')
  $tx = $access.Transaction($project, 'Pantalla Cinta profesional')
  foreach ($o in $old) { $o.Delete() }
  Try-Set $screen 'BackColor' (Col $C.Fondo)
  $types = @{
    Rect=[Siemens.Engineering.HmiUnified.UI.Shapes.HmiRectangle]; Text=[Siemens.Engineering.HmiUnified.UI.Shapes.HmiText]
    Circle=[Siemens.Engineering.HmiUnified.UI.Shapes.HmiCircle]; Button=[Siemens.Engineering.HmiUnified.UI.Widgets.HmiButton] }
  $tScript = [Siemens.Engineering.HmiUnified.UI.Dynamization.Script.ScriptDynamization]
  $asm = [AppDomain]::CurrentDomain.GetAssemblies() | ? { $_.GetName().Name -eq 'Siemens.Engineering.WinCCUnified' }
  $trigType = $asm.GetExportedTypes() | ? Name -eq 'TriggerType' | select -First 1
  function Add-Script($o, [string]$prop, [string]$code, [string]$tag) {
    $d = New-Generic $o.Dynamizations $tScript $prop
    $d.ScriptCode = $code
    $d.Trigger.Type = [Enum]::Parse($trigType, 'Tags'); $d.Trigger.Tags = [string[]]@($tag)
    $r = $d.SyntaxCheck(); if ($r.Errors -and @($r.Errors).Count) { throw "Sintaxis $($o.Name).$prop : $($r.Errors | Out-String)" } }

  foreach ($i in $Items) {
    $o = New-Generic $screen.ScreenItems $types[$i.K] $i.N
    if ($i.K -eq 'Circle') { Try-Set $o 'Left' $i.L; Try-Set $o 'Top' $i.T; Try-Set $o 'Radius' ([uint32]($i.W/2)); Try-Set $o 'CenterX' ($i.L + $i.W/2); Try-Set $o 'CenterY' ($i.T + $i.H/2) }
    else { $o.Left = $i.L; $o.Top = $i.T; $o.Width = $i.W; $o.Height = $i.H }
    if ($i.Back)   { Try-Set $o 'BackColor' (Col $i.Back) }
    if ($i.Border) { Try-Set $o 'BorderColor' (Col $i.Border) }
    if ($null -ne $i.BW) { Try-Set $o 'BorderWidth' ([uint32]$i.BW) }
    if ($i.Fore)   { Try-Set $o 'ForeColor' (Col $i.Fore) }
    if ($i.Text)   { if ($o.Text -is [string]) { $o.Text = $i.Text } else { Set-Ml $o.Text $i.Text } }
    if ($i.Size -and $o.GetType().GetProperty('Font')) {
      try { $f = $o.Font; $f.Size = [single]$i.Size; if ($i.Bold) { try { $f.Weight = [Enum]::Parse($f.Weight.GetType(), 'Bold') } catch {} } }
      catch { $warn.Add("$($i.N): fuente -> $($_.Exception.Message)") } }
    if ($i.Align) { try { $o.HorizontalTextAlignment = [Enum]::Parse($o.HorizontalTextAlignment.GetType(), $i.Align) } catch { $warn.Add("$($i.N): alineación") } }
    if ($i.Tag) {
      $h = $o.EventHandlers.Create([Siemens.Engineering.HmiUnified.UI.Enum.HmiButtonEventType]::Down); $h.Script.ScriptCode = "Tags(`"$($i.Tag)`").Write(true);"
      $h = $o.EventHandlers.Create([Siemens.Engineering.HmiUnified.UI.Enum.HmiButtonEventType]::Up);   $h.Script.ScriptCode = "Tags(`"$($i.Tag)`").Write(false);" }
    if ($i.TextJs) { Add-Script $o 'Text' $i.TextJs $i.Trig }
    if ($i.Vis)    { Add-Script $o 'Visible' $i.Vis $i.Trig }
    "[DONE]   $($i.K) $($i.N)"
  }
  $tx.CommitOnDispose()
  "[INFO] Fin APPLY. $($Items.Count) objetos creados. No se guardó el proyecto."
  if ($warn.Count) { "[WARN] Propiedades no aplicadas:"; $warn | % { "[WARN]   $_" } }
}
finally { if ($tx) { $tx.Dispose() }; if ($access) { $access.Dispose() }; $portal.Dispose() }
