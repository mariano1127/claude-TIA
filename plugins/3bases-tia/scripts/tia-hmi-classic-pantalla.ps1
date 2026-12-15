<#
  Genera una pantalla de panel HMI Classic (Comfort/Advanced) a partir de una definición JSON y la importa por XML.
  Formato del XML tomado del export real de TIA V21 (TP700 Comfort, 2026-12-14): Screen > ScreenLayer > ScreenItems.
  Openness Classic no tiene Create para pantallas ni propiedad para la pantalla de inicio: eso queda a mano en TIA.

  Verificado (export real): Rectangle, TextField, IOField con ProcessValue enlazado a un tag HMI por nombre,
    Button con Click -> ActivateScreen (a la misma pantalla) y Press -> SetBit.
  Verificado 2026-12-14: pantalla generada importa y compila (0 errores), incluido ActivateScreen hacia otra pantalla.
  Verificado 2026-12-14: FontStyle "Regular" y borde/grosor por botón (Cinta_V2 compila).
  Verificado 2026-12-15: piloto (círculo + RangeAppearanceAnimation 0/1 sobre un tag) importa y compila (Cinta_V3).
  Verificado 2026-12-15: estado (campo simbólico + lista de textos de bit importada por TextLists.Import) importa y compila (Cinta_V4).
  NO verificado todavía: Release -> ResetBit; listas que no sean de bit (0/1).

  Por defecto es VISTA PREVIA. Con -Aplicar importa (ImportOptions.None: si la pantalla existe, TIA la rechaza).
  No guarda ni compila.
  Uso:
    powershell -ExecutionPolicy Bypass -File tia-hmi-classic-pantalla.ps1 -ProjectPath "C:\...\P.ap21" -Panel HMI_Comfort `
      -Definicion "C:\...\pantalla.json" [-XmlSalida "C:\...\pantalla.xml"] [-Aplicar]

  Definición JSON (colores "#RRGGBB"; si se omiten, se usa la paleta del estándar 3Bases, CLAUDE.md §7):
  {
    "nombre": "Cinta_General", "ancho": 800, "alto": 480, "fondo": "#E4E6E9",
    "objetos": [
      { "tipo": "rect",  "x": 0, "y": 0, "w": 800, "h": 48, "color": "#D3D8DF", "borde": "#A7AFBA" },
      { "tipo": "texto", "x": 16, "y": 10, "w": 300, "h": 28, "texto": "Cinta", "tam": 18, "color": "#1F2933" },
      { "tipo": "es",    "x": 200, "y": 100, "w": 120, "h": 32, "tag": "Prueba_Real", "modo": "Output",
                         "formato": "s999999999.999", "largo": 13 },
      { "tipo": "boton", "x": 16, "y": 428, "w": 120, "h": 44, "texto": "Marcha",
                         "presionar": { "setbit": "HMI_Marcha" }, "soltar": { "resetbit": "HMI_Marcha" },
                         "pulsar": { "pantalla": "Cinta" } },
      { "tipo": "piloto", "x": 240, "y": 122, "w": 28, "h": 28, "tag": "Motor_Marcha", "color0": "#F3F4F6", "color1": "#2E7D32" },
      { "tipo": "estado", "x": 280, "y": 120, "w": 160, "h": 32, "tag": "Motor_Marcha", "lista": "TL_Motor" }
    ],
    "listas": [
      { "nombre": "TL_Motor", "textos": { "0": "Parado", "1": "Marcha" } }
    ]
  }
  "listas": listas de textos de bit (0/1). Se importan antes de la pantalla; si ya existe una con ese nombre, se usa la existente.
  "estado": campo E/S simbólico de salida que muestra el texto de la lista según el tag (formato del export real 2026-12-15).
#>
param(
    [Parameter(Mandatory)][string]$ProjectPath,
    [Parameter(Mandatory)][string]$Panel,
    [Parameter(Mandatory)][string]$Definicion,
    [string]$XmlSalida = '',
    [switch]$Aplicar
)
$ErrorActionPreference = 'Stop'
$apiDir = 'C:\Program Files\Siemens\Automation\Portal V21\PublicAPI\V21\net48'
foreach ($dll in 'Siemens.Engineering.Base.dll','Siemens.Engineering.WinCC.dll') { [void][Reflection.Assembly]::LoadFrom((Join-Path $apiDir $dll)) }
function Get-Svc($obj, [type]$t) { $m = [Siemens.Engineering.IEngineeringServiceProvider].GetMethod('GetService'); $m.MakeGenericMethod($t).Invoke($obj, $null) }
function Get-AllItems($items) { foreach ($i in $items) { $i; Get-AllItems $i.DeviceItems } }
function Get-Screens($folder) { foreach ($s in $folder.Screens) { $s }; foreach ($f in $folder.Folders) { Get-Screens $f } }
function Esc([string]$s) { [Security.SecurityElement]::Escape($s) }

# ---------- Paleta del estándar (CLAUDE.md §7) ----------
$P = @{
    Fondo = '#E4E6E9'; Panel = '#F3F4F6'; Cabecera = '#D3D8DF'; Borde = '#A7AFBA'
    Texto = '#1F2933'; Valor = '#0B3D91'; Boton = '#D9DDE3'; Fuente = 'Arial'
    Marcha = '#2E7D32'; Parado = '#7A828C'
}
function Rgb([string]$hex) {
    if ($hex -notmatch '^#?([0-9A-Fa-f]{6})$') { throw "Color inválido '$hex' (usar #RRGGBB)." }
    $h = $Matches[1]; '{0}, {1}, {2}' -f [Convert]::ToInt32($h.Substring(0,2),16), [Convert]::ToInt32($h.Substring(2,2),16), [Convert]::ToInt32($h.Substring(4,2),16)
}
function Val($o, [string]$k, $def) { if ($null -ne $o.$k -and "$($o.$k)" -ne '') { $o.$k } else { $def } }

# ---------- IDs (hexadecimales, como en el export) ----------
$script:nid = 0
function NewId { $v = '{0:X}' -f $script:nid; $script:nid++; $v }

function Xml-Font([int]$tam, [string]$estilo) {
    $a = NewId; $b = NewId
@"
<Hmi.Globalization.MultiLingualFont ID="$a" CompositionName="Font"><ObjectList>
<Hmi.Globalization.FontItem ID="$b" CompositionName="Items"><AttributeList>
<Culture>en-US</Culture><FontFamily>$($P.Fuente)</FontFamily><FontSize>$tam</FontSize><FontStyle>$estilo</FontStyle>
</AttributeList></Hmi.Globalization.FontItem></ObjectList></Hmi.Globalization.MultiLingualFont>
"@
}
function Xml-Text([string]$comp, [string]$texto) {
    $a = NewId; $b = NewId
    $t = if ($texto) { "<Text><body><p>$(Esc $texto)</p></body></Text>" } else { '<Text />' }
@"
<MultilingualText ID="$a" CompositionName="$comp"><ObjectList>
<MultilingualTextItem ID="$b" CompositionName="Items"><AttributeList><Culture>en-US</Culture>$t</AttributeList></MultilingualTextItem>
</ObjectList></MultilingualText>
"@
}
function Xml-Funcion([string]$evento, [string]$funcion, [string]$paramXml) {
    $e = NewId; $h = NewId; $f = NewId
@"
<Hmi.Event.Event ID="$e" CompositionName="Events"><AttributeList><Name>$evento</Name></AttributeList><ObjectList>
<Hmi.Event.FunctionListEventHandler ID="$h" CompositionName="EventHandler"><ObjectList>
<Hmi.Event.FunctionListEntry ID="$f" CompositionName="FunctionListEntries"><AttributeList><Name>$funcion</Name><Type>SystemFunction</Type></AttributeList>
<ObjectList>$paramXml</ObjectList></Hmi.Event.FunctionListEntry>
</ObjectList></Hmi.Event.FunctionListEventHandler></ObjectList></Hmi.Event.Event>
"@
}
function Xml-ParamTag([string]$tag) {
    $p = NewId
    "<Hmi.Event.FunctionListEntryParameter ID=`"$p`" CompositionName=`"Parameters`"><AttributeList><Name>Tag</Name></AttributeList><LinkList><Value TargetID=`"@OpenLink`"><Name>$(Esc $tag)</Name></Value></LinkList></Hmi.Event.FunctionListEntryParameter>"
}
function Xml-ParamPantalla([string]$pantalla, [string]$propia, [string]$idPantalla) {
    $p = NewId; $q = NewId
    # Misma pantalla: TargetID="#<id>" (verificado). Otra pantalla: OpenLink por nombre (no verificado).
    $link = if ($pantalla -eq $propia) { "<Value TargetID=`"#$idPantalla`" />" } else { "<Value TargetID=`"@OpenLink`"><Name>$(Esc $pantalla)</Name></Value>" }
    "<Hmi.Event.FunctionListEntryParameter ID=`"$p`" CompositionName=`"Parameters`"><AttributeList><Name>Screen name</Name></AttributeList><LinkList>$link</LinkList></Hmi.Event.FunctionListEntryParameter>" +
    "<Hmi.Event.FunctionListEntryParameter ID=`"$q`" CompositionName=`"Parameters`"><AttributeList><Name>Object number</Name><Value Type=`"System.Int32`">0</Value></AttributeList></Hmi.Event.FunctionListEntryParameter>"
}

# ---------- Leer y validar la definición ----------
if (-not (Test-Path $Definicion)) { throw "No existe la definición '$Definicion'." }
$def = Get-Content $Definicion -Raw -Encoding UTF8 | ConvertFrom-Json
$nombre = [string]$def.nombre
if ($nombre -notmatch '^[A-Za-z0-9_]+$') { throw "Nombre de pantalla inválido '$nombre' (solo letras, números y _)." }
$ancho = [int](Val $def 'ancho' 800); $alto = [int](Val $def 'alto' 480)
$objs = @($def.objetos)

$proc = [Siemens.Engineering.TiaPortal]::GetProcesses() | Where-Object { $_.ProjectPath -and $_.ProjectPath.FullName -ieq $ProjectPath } | Select-Object -First 1
if (-not $proc) { throw "No hay un TIA Portal abierto con $ProjectPath." }
$portal = $proc.Attach()
try {
    $project = $portal.Projects | Where-Object { $_.Path.FullName -ieq $ProjectPath } | Select-Object -First 1
    $devs = @($project.Devices) + @($project.UngroupedDevicesGroup.Devices) + @($project.DeviceGroups | ForEach-Object { $_.Devices }) | Where-Object { $_ }
    $dev = $devs | Where-Object Name -eq $Panel | Select-Object -First 1
    if (-not $dev) { throw "No existe el equipo '$Panel'." }
    $hmi = $null
    foreach ($i in (Get-AllItems $dev.DeviceItems)) { $sc = Get-Svc $i ([Siemens.Engineering.HW.Features.SoftwareContainer]); if ($sc -and $sc.Software -is [Siemens.Engineering.Hmi.HmiTarget]) { $hmi = $sc.Software; break } }
    if (-not $hmi) { throw "'$Panel' no es un panel Classic (no tiene HmiTarget)." }
    $pantallas = @(Get-Screens $hmi.ScreenFolder | ForEach-Object Name)
    $tagsHmi = @(foreach ($tt in $hmi.TagFolder.TagTables) { foreach ($x in $tt.Tags) { $x.Name } })

    $listasPanel = @($hmi.TextLists | ForEach-Object Name)

    $fallas = @(); $avisos = @()
    if ($pantallas -contains $nombre) { $fallas += "Ya existe una pantalla '$nombre' en el panel." }
    $listasNuevas = @(); $listasDef = @()
    foreach ($l in @($def.listas)) {
        if (-not $l) { continue }
        $ln = [string]$l.nombre; $listasDef += $ln
        if ($ln -notmatch '^[A-Za-z0-9_]+$') { $fallas += "Lista '$ln': nombre inválido (solo letras, números y _)."; continue }
        $claves = @($l.textos.PSObject.Properties.Name)
        if (@($claves | Where-Object { $_ -notin '0','1' }).Count -or $claves.Count -eq 0) { $fallas += "Lista '$ln': solo se admiten listas de bit con claves '0' y '1'."; continue }
        if ($listasPanel -contains $ln) { $avisos += "Lista '$ln' ya existe en el panel: se usa la existente, no se reimporta." } else { $listasNuevas += $l }
    }
    $n = 0
    foreach ($o in $objs) {
        $n++; $ref = "objeto $n ($($o.tipo))"
        if ($o.tipo -notin 'rect','texto','es','boton','piloto','estado') { $fallas += "${ref}: tipo no soportado (rect, texto, es, boton, piloto, estado)."; continue }
        if ($o.tipo -eq 'estado' -and $listasPanel -notcontains $o.lista -and $listasDef -notcontains $o.lista) { $fallas += "${ref}: la lista de textos '$($o.lista)' no existe ni está definida en 'listas'." }
        foreach ($k in 'x','y','w','h') { if ($null -eq $o.$k) { $fallas += "${ref}: falta '$k'." } }
        if ([int]$o.x -lt 0 -or [int]$o.y -lt 0 -or ([int]$o.x + [int]$o.w) -gt $ancho -or ([int]$o.y + [int]$o.h) -gt $alto) { $fallas += "${ref}: se sale de la pantalla ${ancho}x${alto}." }
        if ($o.tipo -in 'es','piloto','estado') { if (-not $o.tag) { $fallas += "${ref}: falta 'tag'." } elseif ($tagsHmi -notcontains $o.tag) { $fallas += "${ref}: el tag HMI '$($o.tag)' no existe en el panel." } }
        if ($o.tipo -eq 'boton') {
            if ([int]$o.h -lt 40) { $avisos += "${ref}: alto $($o.h) px; el estándar pide 40 px como mínimo para la navegación." }
            foreach ($ev in 'presionar','soltar') { foreach ($k in 'setbit','resetbit') { $t = $o.$ev.$k; if ($t -and $tagsHmi -notcontains $t) { $fallas += "${ref}: el tag HMI '$t' no existe en el panel." } } }
            $dest = $o.pulsar.pantalla
            if ($dest -and $dest -ne $nombre) {
                if ($pantallas -notcontains $dest) { $fallas += "${ref}: la pantalla destino '$dest' no existe." }
            }
            if ($o.soltar.resetbit) { $avisos += "${ref}: Release -> ResetBit no está verificado." }
        }
    }

    Write-Host "[INFO] Panel: $Panel ($($hmi.Name))  pantallas existentes: $($pantallas -join ', ')"
    foreach ($l in $listasNuevas) { Write-Host ("[INFO] Lista de textos a crear: '{0}'  0='{1}'  1='{2}'" -f $l.nombre, $l.textos.'0', $l.textos.'1') }
    Write-Host "[INFO] Pantalla a crear: '$nombre' ${ancho}x${alto}, $($objs.Count) objetos:"
    $n = 0
    foreach ($o in $objs) {
        $n++
        $det = switch ($o.tipo) {
            'rect'  { '' }
            'texto' { "'$($o.texto)'" }
            'es'    { "tag=$($o.tag) modo=$(Val $o 'modo' 'Output')" }
            'piloto' { "tag=$($o.tag) 0=$(Val $o 'color0' $P.Panel) 1=$(Val $o 'color1' $P.Marcha)" }
            'estado' { "tag=$($o.tag) lista=$($o.lista)" }
            'boton' { "'$($o.texto)'" + $(if ($o.presionar.setbit) { " Press:SetBit($($o.presionar.setbit))" }) + $(if ($o.soltar.resetbit) { " Release:ResetBit($($o.soltar.resetbit))" }) + $(if ($o.pulsar.pantalla) { " Click:ActivateScreen($($o.pulsar.pantalla))" }) }
        }
        Write-Host ("       {0,2}. {1,-6} x={2,-4} y={3,-4} w={4,-4} h={5,-4} {6}" -f $n, $o.tipo, $o.x, $o.y, $o.w, $o.h, $det)
    }
    foreach ($a in $avisos) { Write-Host "[WARN] $a" }
    foreach ($f in $fallas) { Write-Host "[FAIL] $f" }
    if ($fallas) { exit 3 }

    # ---------- Generar XML ----------
    $idPantalla = NewId
    $helpPantalla = Xml-Text 'HelpText' ''
    $idCapa = NewId
    $items = New-Object Text.StringBuilder
    $n = 0; $tab = 1
    foreach ($o in $objs) {
        $n++; $id = NewId
        $geo = "<Height>$([int]$o.h)</Height><Left>$([int]$o.x)</Left><Top>$([int]$o.y)</Top><Width>$([int]$o.w)</Width>"
        switch ($o.tipo) {
            'estado' {
                # Campo E/S simbólico de salida con lista de textos (formato del export real 2026-12-15).
                $font = Xml-Font ([int](Val $o 'tam' 16)) 'Bold'; $help = Xml-Text 'HelpText' ''; $propId = NewId; $did = NewId
                $tOff = Xml-Text 'TextOff' '0'; $tOn = Xml-Text 'TextOn' '1'
                [void]$items.AppendLine(@"
<Hmi.Screen.SymbolicIOField ID="$id" CompositionName="ScreenItems"><AttributeList>
<AboveUpperLimitColor>211, 47, 47</AboveUpperLimitColor><BackColor>$(Rgb (Val $o 'color' $P.Panel))</BackColor><BackFillStyle>Solid</BackFillStyle><BelowLowerLimitColor>245, 124, 0</BelowLowerLimitColor><BitNumber>0</BitNumber>
<BorderBackColor>$(Rgb (Val $o 'borde' $P.Panel))</BorderBackColor><BorderColor>$(Rgb (Val $o 'borde' $P.Panel))</BorderColor><BorderWidth>$([int](Val $o 'grosor' 0))</BorderWidth><BottomMargin>2</BottomMargin><CornerRadius>0</CornerRadius><CountVisibleItems>3</CountVisibleItems>
<EdgeStyle>Solid</EdgeStyle><Enabled>true</Enabled><EvenRowBackColor>230, 230, 232</EvenRowBackColor><FitToLargest>false</FitToLargest><Flashing>None</Flashing><FlashingOnLimitViolation>false</FlashingOnLimitViolation>
<ForeColor>$(Rgb (Val $o 'colorTexto' $P.Valor))</ForeColor><Height>$([int]$o.h)</Height><HorizontalAlignment>Left</HorizontalAlignment><Left>$([int]$o.x)</Left><LeftMargin>3</LeftMargin><Mode>Output</Mode>
<ObjectName>Estado_$n</ObjectName><OnValue>1</OnValue><RightMargin>2</RightMargin><SelectBackColor>47, 93, 138</SelectBackColor><SelectForeColor>255, 255, 255</SelectForeColor>
<ShowDropDownButton>false</ShowDropDownButton><ShowDropDownList>false</ShowDropDownList><TabIndex>-1</TabIndex><TextOrientation>Horizontal</TextOrientation><Top>$([int]$o.y)</Top><TopMargin>2</TopMargin>
<UseDesignColorSchema>false</UseDesignColorSchema><VerticalAlignment>Middle</VerticalAlignment><Width>$([int]$o.w)</Width>
</AttributeList><LinkList><TextList TargetID="@OpenLink"><Name>$(Esc $o.lista)</Name></TextList></LinkList><ObjectList>
$font$help<Hmi.Screen.Property ID="$propId" CompositionName="Properties"><AttributeList><Name>ProcessValue</Name></AttributeList><ObjectList>
<Hmi.Dynamic.TagConnectionDynamic ID="$did" CompositionName="Dynamic"><AttributeList><Indirect>false</Indirect></AttributeList>
<LinkList><Tag TargetID="@OpenLink"><Name>$(Esc $o.tag)</Name></Tag></LinkList></Hmi.Dynamic.TagConnectionDynamic>
</ObjectList></Hmi.Screen.Property>
$tOff$tOn</ObjectList></Hmi.Screen.SymbolicIOField>
"@)
            }
            'piloto' {
                # Círculo con animación de apariencia por rango (formato del export real 2026-12-15): 0 = color0, 1 = color1.
                $aid = NewId; $tid = NewId; $r0 = NewId; $r1 = NewId
                $c0 = Rgb (Val $o 'color0' $P.Panel); $c1 = Rgb (Val $o 'color1' $P.Marcha); $bd = Rgb (Val $o 'borde' $P.Parado)
                [void]$items.AppendLine(@"
<Hmi.Screen.Circle ID="$id" CompositionName="ScreenItems"><AttributeList>
<BackColor>$c0</BackColor><BackFillStyle>Solid</BackFillStyle><BorderColor>$bd</BorderColor><BorderWidth>$([int](Val $o 'grosor' 2))</BorderWidth><EdgeStyle>Solid</EdgeStyle><Flashing>None</Flashing>
<Height>$([int]$o.h)</Height><Left>$([int]$o.x)</Left><ObjectName>Piloto_$n</ObjectName><Radius>$([int][Math]::Floor([int]$o.w / 2))</Radius><TabIndex>-1</TabIndex><Top>$([int]$o.y)</Top>
<UseDesignColorSchema>false</UseDesignColorSchema><Width>$([int]$o.w)</Width>
</AttributeList><ObjectList>
<Hmi.Dynamic.RangeAppearanceAnimation ID="$aid" CompositionName="Animations"><AttributeList><Name>RangeAppearanceAnimation</Name></AttributeList><ObjectList>
<Hmi.Dynamic.TagElementTrigger ID="$tid" CompositionName="RangeTag"><LinkList><Tag TargetID="@OpenLink"><Name>$(Esc $o.tag)</Name></Tag></LinkList></Hmi.Dynamic.TagElementTrigger>
<Hmi.Dynamic.Range ID="$r0" CompositionName="RangeValues"><AttributeList><BackColor>$c0</BackColor><FlashingType>No</FlashingType><ForeColor>$bd</ForeColor><LowerLimit>0</LowerLimit><UpperLimit>0</UpperLimit></AttributeList></Hmi.Dynamic.Range>
<Hmi.Dynamic.Range ID="$r1" CompositionName="RangeValues"><AttributeList><BackColor>$c1</BackColor><FlashingType>No</FlashingType><ForeColor>$bd</ForeColor><LowerLimit>1</LowerLimit><UpperLimit>1</UpperLimit></AttributeList></Hmi.Dynamic.Range>
</ObjectList></Hmi.Dynamic.RangeAppearanceAnimation>
</ObjectList></Hmi.Screen.Circle>
"@)
            }
            'rect' {
                [void]$items.AppendLine(@"
<Hmi.Screen.Rectangle ID="$id" CompositionName="ScreenItems"><AttributeList>
<BackColor>$(Rgb (Val $o 'color' $P.Panel))</BackColor><BackFillStyle>Solid</BackFillStyle><BorderColor>$(Rgb (Val $o 'borde' $P.Borde))</BorderColor>
<BorderWidth>$([int](Val $o 'grosor' 1))</BorderWidth><EdgeStyle>Solid</EdgeStyle><Flashing>None</Flashing>
<Height>$([int]$o.h)</Height><Left>$([int]$o.x)</Left><ObjectName>Rect_$n</ObjectName><RoundCornerHeight>0</RoundCornerHeight><RoundCornerWidth>0</RoundCornerWidth>
<TabIndex>-1</TabIndex><Top>$([int]$o.y)</Top><UseDesignColorSchema>false</UseDesignColorSchema><Width>$([int]$o.w)</Width>
</AttributeList></Hmi.Screen.Rectangle>
"@)
            }
            'texto' {
                $font = Xml-Font ([int](Val $o 'tam' 14)) (Val $o 'estilo' 'Bold'); $txt = Xml-Text 'Text' ([string]$o.texto)
                [void]$items.AppendLine(@"
<Hmi.Screen.TextField ID="$id" CompositionName="ScreenItems"><AttributeList>
<BackColor>255, 255, 255</BackColor><BackFillStyle>Transparent</BackFillStyle><BorderBackColor>$(Rgb $P.Borde)</BorderBackColor><BorderColor>$(Rgb $P.Borde)</BorderColor>
<BorderWidth>0</BorderWidth><BottomMargin>2</BottomMargin><CornerRadius>0</CornerRadius><EdgeStyle>Solid</EdgeStyle><FitToLargest>false</FitToLargest><Flashing>None</Flashing>
<ForeColor>$(Rgb (Val $o 'color' $P.Texto))</ForeColor><Height>$([int]$o.h)</Height><HorizontalAlignment>$(Val $o 'alineacion' 'Left')</HorizontalAlignment><Left>$([int]$o.x)</Left><LeftMargin>3</LeftMargin>
<ObjectName>Texto_$n</ObjectName><RightMargin>2</RightMargin><TabIndex>-1</TabIndex><TextOrientation>Horizontal</TextOrientation><Top>$([int]$o.y)</Top><TopMargin>2</TopMargin>
<UseDesignColorSchema>false</UseDesignColorSchema><VerticalAlignment>Middle</VerticalAlignment><Width>$([int]$o.w)</Width>
</AttributeList><ObjectList>
$font$txt</ObjectList></Hmi.Screen.TextField>
"@)
            }
            'es' {
                $font = Xml-Font ([int](Val $o 'tam' 14)) 'Bold'; $help = Xml-Text 'HelpText' ''; $propId = NewId; $did = NewId
                [void]$items.AppendLine(@"
<Hmi.Screen.IOField ID="$id" CompositionName="ScreenItems"><AttributeList>
<AboveUpperLimitColor>211, 47, 47</AboveUpperLimitColor><BackColor>$(Rgb (Val $o 'color' $P.Panel))</BackColor><BackFillStyle>Solid</BackFillStyle><BelowLowerLimitColor>245, 124, 0</BelowLowerLimitColor>
<BorderBackColor>$(Rgb $P.Borde)</BorderBackColor><BorderColor>$(Rgb $P.Borde)</BorderColor><BorderWidth>1</BorderWidth><BottomMargin>2</BottomMargin><CornerRadius>0</CornerRadius>
<DataFormat>Decimal</DataFormat><EdgeStyle>Solid</EdgeStyle><Enabled>true</Enabled><FieldLength>$([int](Val $o 'largo' 13))</FieldLength><FitToLargest>false</FitToLargest><Flashing>None</Flashing>
<ForeColor>$(Rgb $P.Valor)</ForeColor><FormatPattern>$(Esc (Val $o 'formato' 's999999999.999'))</FormatPattern><Height>$([int]$o.h)</Height><HiddenInput>false</HiddenInput>
<HorizontalAlignment>Right</HorizontalAlignment><Left>$([int]$o.x)</Left><LeftMargin>3</LeftMargin><Mode>$(Val $o 'modo' 'Output')</Mode><ObjectName>ES_$n</ObjectName><RightMargin>3</RightMargin>
<ShiftDecimalPoint>0</ShiftDecimalPoint><ShowLeadingZeros>false</ShowLeadingZeros><TabIndex>$tab</TabIndex><TextOrientation>Horizontal</TextOrientation><Top>$([int]$o.y)</Top><TopMargin>2</TopMargin>
<Unit>$(Esc ([string]$o.unidad))</Unit><UseDesignColorSchema>false</UseDesignColorSchema><UseTwoHandOperation>false</UseTwoHandOperation><VerticalAlignment>Middle</VerticalAlignment><Width>$([int]$o.w)</Width>
</AttributeList><ObjectList>
$font$help<Hmi.Screen.Property ID="$propId" CompositionName="Properties"><AttributeList><Name>ProcessValue</Name></AttributeList><ObjectList>
<Hmi.Dynamic.TagConnectionDynamic ID="$did" CompositionName="Dynamic"><AttributeList><Indirect>false</Indirect></AttributeList>
<LinkList><Tag TargetID="@OpenLink"><Name>$(Esc $o.tag)</Name></Tag></LinkList></Hmi.Dynamic.TagConnectionDynamic>
</ObjectList></Hmi.Screen.Property>
</ObjectList></Hmi.Screen.IOField>
"@)
                $tab++
            }
            'boton' {
                $ev = ''
                if ($o.pulsar.pantalla) { $ev += Xml-Funcion 'Click' 'ActivateScreen' (Xml-ParamPantalla $o.pulsar.pantalla $nombre $idPantalla) }
                if ($o.presionar.setbit) { $ev += Xml-Funcion 'Press' 'SetBit' (Xml-ParamTag $o.presionar.setbit) }
                if ($o.soltar.resetbit) { $ev += Xml-Funcion 'Release' 'ResetBit' (Xml-ParamTag $o.soltar.resetbit) }
                $font = Xml-Font ([int](Val $o 'tam' 14)) 'Bold'; $help = Xml-Text 'HelpText' ''
                $tOff = Xml-Text 'TextOff' ([string]$o.texto); $tOn = Xml-Text 'TextOn' ([string]$o.texto)
                [void]$items.AppendLine(@"
<Hmi.Screen.Button ID="$id" CompositionName="ScreenItems"><AttributeList>
<BackColor>$(Rgb (Val $o 'color' $P.Boton))</BackColor><BackFillStyle>Solid</BackFillStyle><BitNumber>0</BitNumber><BorderBackColor>$(Rgb (Val $o 'borde' $P.Borde))</BorderBackColor><BorderColor>$(Rgb (Val $o 'borde' $P.Borde))</BorderColor>
<BorderWidth>$([int](Val $o 'grosor' 1))</BorderWidth><CornerRadius>0</CornerRadius><CornerStyle>Pointed</CornerStyle><EdgeStyle>Solid</EdgeStyle><Enabled>true</Enabled><FitToLargest>false</FitToLargest><Flashing>None</Flashing>
<FocusColor>47, 93, 138</FocusColor><FocusWidth>2</FocusWidth><ForeColor>$(Rgb (Val $o 'colorTexto' $P.Texto))</ForeColor><Height>$([int]$o.h)</Height><HorizontalAlignment>Center</HorizontalAlignment>
<HorizontalPictureAlignment>Center</HorizontalPictureAlignment><HotKey>0</HotKey><Left>$([int]$o.x)</Left><Mode>Text</Mode><ObjectName>Boton_$n</ObjectName>
<PictureAreaBottomMargin>0</PictureAreaBottomMargin><PictureAreaLeftMargin>0</PictureAreaLeftMargin><PictureAreaRightMargin>0</PictureAreaRightMargin><PictureAreaTopMargin>0</PictureAreaTopMargin>
<PictureAutoSizing>StretchPicture</PictureAutoSizing><TabIndex>$tab</TabIndex><TextAreaBottomMargin>0</TextAreaBottomMargin><TextAreaLeftMargin>0</TextAreaLeftMargin><TextAreaRightMargin>0</TextAreaRightMargin>
<TextAreaTopMargin>0</TextAreaTopMargin><TextOrientation>Horizontal</TextOrientation><Top>$([int]$o.y)</Top><UseDesignColorSchema>false</UseDesignColorSchema>
<UseFirstGradient>false</UseFirstGradient><UseSecondGradient>false</UseSecondGradient><UseTwoHandOperation>false</UseTwoHandOperation><VerticalAlignment>Middle</VerticalAlignment>
<VerticalPictureAlignment>Middle</VerticalPictureAlignment><Width>$([int]$o.w)</Width>
</AttributeList><ObjectList>
$ev$font$help$tOff$tOn</ObjectList></Hmi.Screen.Button>
"@)
                $tab++
            }
        }
    }

    $xml = @"
<?xml version="1.0" encoding="utf-8"?>
<Document>
<Engineering version="V21" />
<Hmi.Screen.Screen ID="$idPantalla"><AttributeList>
<ActiveLayer>0</ActiveLayer><BackColor>$(Rgb (Val $def 'fondo' $P.Fondo))</BackColor><GridColor>0, 0, 0</GridColor><Height>$alto</Height><Name>$(Esc $nombre)</Name><Visible>true</Visible><Width>$ancho</Width>
</AttributeList><ObjectList>
$helpPantalla<Hmi.Screen.ScreenLayer ID="$idCapa" CompositionName="Layers"><AttributeList><Index>0</Index><Name /><VisibleES>true</VisibleES></AttributeList><ObjectList>
$($items.ToString())</ObjectList></Hmi.Screen.ScreenLayer>
</ObjectList></Hmi.Screen.Screen>
</Document>
"@
    $salida = if ($XmlSalida) { $XmlSalida } else { Join-Path $env:TEMP "hmi_pantalla_$nombre.xml" }
    [IO.File]::WriteAllText($salida, $xml, (New-Object Text.UTF8Encoding($false)))
    [void]([xml]$xml)   # control de XML bien formado
    Write-Host "[INFO] XML generado: $salida"

    # ---------- Listas de textos (formato del export real 2026-12-15) ----------
    $archivosListas = @()
    foreach ($l in $listasNuevas) {
        $script:nid = 0
        $idL = NewId; $com = Xml-Text 'Comment' ''
        $ent = ''
        foreach ($k in '0','1') {
            $t = $l.textos.$k; if ($null -eq $t) { continue }
            $idE = NewId; $txt = Xml-Text 'Text' ([string]$t)
            $ent += "<Hmi.TextGraphicList.TextListEntry ID=`"$idE`" CompositionName=`"Entries`"><AttributeList><DefaultEntry>false</DefaultEntry><EntryType>SingleValue</EntryType><From>$k</From><To>$k</To></AttributeList><ObjectList>$txt</ObjectList></Hmi.TextGraphicList.TextListEntry>`n"
        }
        $xl = "<?xml version=`"1.0`" encoding=`"utf-8`"?>`n<Document>`n<Engineering version=`"V21`" />`n<Hmi.TextGraphicList.TextList ID=`"$idL`"><AttributeList><ListRange>Bit</ListRange><Name>$(Esc $l.nombre)</Name></AttributeList><ObjectList>`n$com$ent</ObjectList></Hmi.TextGraphicList.TextList>`n</Document>`n"
        [void]([xml]$xl)
        $fl = Join-Path (Split-Path $salida) ("lista_" + $l.nombre + ".xml")
        [IO.File]::WriteAllText($fl, $xl, (New-Object Text.UTF8Encoding($false)))
        Write-Host "[INFO] XML de lista generado: $fl"
        $archivosListas += [pscustomobject]@{ Nombre = $l.nombre; Archivo = $fl }
    }

    if (-not $Aplicar) { Write-Host '[PREVIEW] Ejecutar con -Aplicar para importar la pantalla.'; exit 0 }
    foreach ($a in $archivosListas) {
        try { [void]$hmi.TextLists.Import([IO.FileInfo]$a.Archivo, [Siemens.Engineering.ImportOptions]::None); Write-Host "[DONE] Lista importada: $($a.Nombre)" }
        catch { Write-Host "[FAIL] Lista $($a.Nombre): $($_.Exception.GetType().Name): $($_.Exception.Message)"; exit 2 }
    }
    try {
        [void]$hmi.ScreenFolder.Screens.Import([IO.FileInfo]$salida, [Siemens.Engineering.ImportOptions]::None)
        Write-Host "[DONE] Pantalla importada: $nombre"
    } catch {
        Write-Host "[FAIL] $($_.Exception.GetType().Name): $($_.Exception.Message)"; exit 2
    }
} finally { $portal.Dispose() }
