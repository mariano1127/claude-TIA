---
name: estandar-tia
description: Estándar de trabajo de 3Bases para TIA Portal V21. Usar SIEMPRE antes de leer, revisar, programar o modificar cualquier proyecto TIA Portal (PLC S7, KOP/SCL, tags, bloques, HMI WinCC Unified/Comfort, red PROFINET, Openness o el MCP tia-portal), y al crear o nombrar bloques, secuencias, alarmas o pantallas.
---

# Estándar 3Bases – Programación asistida por IA en TIA Portal

> Reglas generales de la empresa, válidas para todo proyecto. Los datos de cada proyecto están en el `PROYECTO.md` de la carpeta del proyecto: leerlo al empezar. Si no existe, ofrecer `/3bases-tia:nuevo-proyecto`.

## 0. Herramientas del plugin
- Al empezar cada sesión:
  1. `bind_project` sin ruta: adopta el único proyecto abierto en TIA. Si hay varios abiertos, pedir al usuario que deje uno solo.
  2. `get_project_status`.
  3. Confirmar que `plc_write`, `hmi_write`, `network_write` y `compile_check` están disponibles. Si no están, avisar y no seguir.
  4. Si la conexión queda esperando, pedir al usuario que acepte en TIA el aviso de acceso de Openness: Claude no puede aceptarlo.
- Scripts (PowerShell 5.1, ejecutar con `powershell -ExecutionPolicy Bypass -File "<ruta>"`), en `${CLAUDE_PLUGIN_ROOT}/scripts/`:
  - `tia-import-block.ps1 -ProjectPath <.ap21> -XmlPath <xml> [-PlcName PLC_1] [-GroupPath Carpeta/Sub]`: importa un bloque SimaticML en el proyecto abierto.
  - `tia-review-archive.ps1 -Archive <copia .zapXX> -ProjDir <carpeta vacía> -OutDir <carpeta>`: abre una copia sin interfaz, compila la copia y exporta bloques, tags y hardware. Nunca sobre el original.
  - `tia-lad2txt.ps1 -Path <bloque.xml> [-Out <txt>]`: convierte KOP/SCL exportado en texto legible, para revisar la lógica real.
- Ejemplos en `${CLAUDE_PLUGIN_ROOT}/ejemplos/`: pantalla Unified con la paleta de la empresa y un FC KOP en SimaticML.

## 1. Principios
- Trabajamos para el cliente: su tiempo, su inversión, su producción y la calidad del entregable. Hacerlo bien la primera vez; nada de soluciones que después haya que rehacer.
- Prolijidad: todo nombrado, comentado y ordenado según este estándar, para que cualquier compañero o el mantenimiento del cliente lo entienda.
- Lo que no está en la documentación aprobada no se programa. Si falta información, preguntar; no suponer.

## 2. Reglas de trabajo con IA (obligatorias)
1. Antes de cada escritura en TIA: mostrar dryRun / preview y esperar el OK.
2. Orden: hardware y red → tags → lógica PLC → HMI. Compilar después de cada etapa y reportar errores y advertencias.
3. Guardar el proyecto después de cada paso aplicado.
4. Prohibido para la IA: descargar a equipos, pasar a online, parar la CPU, tocar lógica de seguridad (F), ingresar contraseñas.
5. Si una escritura falla: no reintentar a ciegas; releer el estado y explicar.
6. Nunca modificar archivos de otros proyectos ni del Drive: solo lectura; si hace falta, trabajar sobre una copia.
7. Respuestas cortas: qué se hizo (pocas líneas) + en párrafo aparte qué tiene que hacer o aceptar el usuario.
8. **Verificar todo antes de afirmarlo**: con el proyecto, un comando, el repo o la documentación oficial. Lo que no se pudo verificar se dice explícitamente ("no verificado"), nunca se supone ni se rellena.

## 3. Proceso de la empresa (SGC – Proyectos)
IC (Ingeniería Conceptual) → IB (Ingeniería Básica) → ID (Ingeniería de Detalle: planos, PLC, HMI) → IM (Implementación: SAT, RPO, RDO, conforme a obra).
La IA trabaja en la **ID**, partiendo de los entregables aprobados de la IB:
- Descripción funcional.
- `09 Listado equipos a comandar.xlsx`.
- `10 Listado señales IO.xlsx`.
- Planos eléctricos (referencias `=+SECTOR.A1-…`).

## 4. Archivos y versiones
- Nombre de proyecto / archivo: `<linea>_<versión 3 dígitos>_<iniciales autor>_<AAMMDD>`. Ejemplo: `branagro_031_JMP_261125.zap20`.
- Cada entrega o hito se archiva (`.zapXX`) con versión nueva; nunca se pisa una versión anterior.
- Pantallas de otras marcas (p. ej. Weintek) se versionan igual: `<linea>_HMI_<ver>_<autor>_<fecha>`.
- Por ahora no se usa VCI ni Git: el versionado se hace con los `.zap` de cada hito.

## 5. Nomenclatura de señales
> **La nomenclatura se define en cada proyecto** (la fija el cliente, la IB o los planos) y se anota en `PROYECTO.md`. Lo que sigue es **un ejemplo de referencia** (proyecto Branagro), no una regla fija: usarlo solo si el proyecto no define otra y el usuario lo confirma.
> Lo general es: nombres consistentes en todo el proyecto, y comentario de cada tag con descripción + lógica de la señal + referencia eléctrica.

Ejemplo Branagro: `SECTOR-ELEMENTO-SEÑAL`, por ejemplo `INT-BC1-K`, `TQS-EV3-Y`.
- SECTOR: 3 letras (ej. INT, CLT, SMT, PWR, TQS).
- ELEMENTO: tipo + número.
  | Código | Elemento |
  |---|---|
  | BC | Bomba centrífuga |
  | BE | Bomba de engranajes |
  | AG | Agitador |
  | EV | Electroválvula |
  | LS / LSH | Nivel / sobrenivel |
  | P | Presión |
  | C / QP | Caudal |
  | F | Flujo |
  | CC | Celda de carga |
- SEÑAL:
  | Código | Señal |
  |---|---|
  | K | Contactor |
  | Y | Electroválvula |
  | C | Confirmación |
  | F | Guardamotor |
  | AB / CE | Sensor abierta / cerrada |
  | M / P | Pulsador marcha / parada |
  | PE | Emergencia |
  | S | Selectora |
  | H / HG / HR | Pilotos |
  | OK | Variador OK |
- Elementos de tablero/campo sin equipo asociado: `SECTOR-<hoja plano><dispositivo>`. Ejemplos: `CLT-28S2` (selectora), `SMT-40H3` (semáforo verde), `TQS-24LSH1`, `TQS-16P2`.
- Reservas cableadas: `SECTOR-RESERVA-<n>`, con la bornera en el comentario (`=+SMT.A1-X8:5A`).
- Comentario del tag = descripción + lógica de la señal + referencia eléctrica.
  - Ejemplo: `BOMBA 1 GUARDAMOTOR 1=OK =+INT.A1-11Q1:14`.
  - Ejemplo: `V4 1=ABRE 0=CIERRA =+TQS.A1-21K1:A1`.
- Tablas de tags: `entradas` y `salidas`. Analógicas en crudo (Word) en la tabla de entradas.
- En TIA se usa el guion tal cual (`TQS-EV4-Y`). Los DB de instancia llevan el nombre del equipo (`TQS-EV4`, `CLT-BC1`).
- **Nombres de bloques (regla general):** `<SECTOR>_<Función>`, en español, sin espacios ni tildes. Ejemplos: `CLT_Avisos`, `CLT_Motores_Valvulas`, `PWR_carga_tecnico`. Si el proyecto no tiene sectores, se usa el área o la máquina como prefijo.

## 6. Estructura y lógica del programa PLC (aprendido de branagro_031_JMP)
> La organización (carpetas, numeración) es una referencia adaptable al tamaño del proyecto. Lo que se mantiene en todos los proyectos es **la forma de resolver la lógica** (6.1).

### 6.1 Patrones de lógica (lo que se repite siempre)
- **Capas separadas:** E/S de campo → FB de equipo (Motor/Válvula) → secuencias → HMI. Las secuencias **nunca escriben salidas físicas**: solo dan comandos al DB del equipo (`"EQUIPO".Cmd_Auto_On/Off`) y leen sus estados (`.Marcha`, `.Detenido`, `.Abierta`, `.Cerrada`, `.Status`, `.Aux_Contactor`).
- **Comandos por pulso:** las secuencias y el HMI hacen *Set* de `Cmd_*_On/Off`; la FB del equipo los ejecuta y los resetea en el mismo ciclo. En Válvula, On y Off se excluyen entre sí: uno setea y el otro resetea.
- **Modo:** un bit `Automatico` por sector (en `HMI_Variables_<S>`) va a `Manual_Auto` de cada FB. En auto, la FB toma `Cmd_Auto_*`; en manual, toma `Cmd_Manual_*` (lo escribe el faceplate HMI). La FC de secuencias del sector se llama con EN = `Automatico`. Al pasar a manual se apagan los pilotos de pulsadores de auto.
- **Motor (FB):**
  - Contactor = autorretención (marcha por comando auto o manual; parada por Off).
  - El contactor se corta con cualquier alarma: discrepancia, guardamotor o mantenimiento.
  - Discrepancia = TON(`Contactor` XOR `Aux_Contactor`, `T_Discrepancia`); el tiempo se elige por equipo, por ejemplo 1 s una bomba y 6 s con variador o agitador.
  - Las alarmas se *setean* y quedan memorizadas hasta `Reset_Alarmas`.
  - Lleva cuenta de horas de marcha (pulso de 1 s → segundos → horas) con reset.
- **Válvula (FB):**
  - Mono o biestable.
  - Con o sin finales de carrera (`Sensores`). Sin sensores, simula el retorno con un TON.
  - Falla de apertura, falla de cierre (TON contra los finales) y falla de posición (los dos finales activos o ninguno).
  - Alarmas memorizadas hasta el reset.
- **Status entero por equipo**, el mismo código en todos lados:
  - Motor: 0 = parado, 1 = marcha, 2 = falla, 3 = mantenimiento.
  - Válvula: 0 = cerrada, 1 = abierta, 2 = falla, 4 = en tránsito.
  - El HMI, los semáforos y los enclavamientos comparan contra `Status` (por ejemplo `== 2` es falla).
- **Secuencias = máquina de pasos con un entero.** El estándar es el **estilo A**. El estilo B existe en proyectos viejos; no se usa en proyectos nuevos.
  - **Estilo A (pasos 00/10/20…, estándar):**
    - Variables: `etapa` (Int), `bit_paso`, `condicion_arranque`.
    - Por cada paso: un segmento titulado `CICLO - 10 = ACTIVO VALVULAS` con la transición (`etapa==10` AND `bit_paso` AND condición) → `MOVE` del paso siguiente y reset de `bit_paso`.
    - Un bit por paso `c_<paso> := etapa==N` para que las acciones vayan en segmentos aparte.
    - `bit_paso` se vuelve a setear al principio del ciclo siguiente, así se avanza un solo paso por scan.
  - **Estilo B (`Proceso` 0..9, no usar en nuevos):** segmentos titulados `Paso N = acción`; la transición y las acciones van en el mismo segmento.
  - En ambos: las transiciones esperan la **confirmación real** (final de carrera, `Marcha`/`Detenido`, PV == SP); se agregan **TON de espera** (por ejemplo 4 s antes de cerrar válvulas, contra el golpe de ariete); el pulsador de parada lleva a la etapa de apagado ordenado (bombas → válvulas → 0); el fin por proceso se toma de una condición filtrada con TON (por ejemplo nivel < 5 % durante 30 s, o caudal bajo durante 5 s).
  - Estado de cada secuencia en `<S>_procesos` (`c_espero` = libre). Lo que ve el operador va en `HMI_Variables_<S>.Procesos.<secuencia>`: `En proceso`, faltantes, registro.
- **Gestión de recursos compartidos** (bombas, tanques, manifolds):
  - Cada recurso tiene `Disponible` y `Proceso` (quién lo usa).
  - Al arrancar, la secuencia lo toma (`Proceso := n`, R `Disponible`); al terminar o cancelar, lo libera.
  - Una FC de "inconsistencias" vuelve a poner `Disponible` si `Proceso == 0`.
  - Antes de habilitar el inicio se calculan los bits de faltantes (`Falta BC`, `Falta TK`, `Falta manifold`, `Falta remito`) y se muestran en el HMI.
- **Alternancia de bombas:**
  - `ultima BC usada` decide `usar BC1` / `usar BC2`.
  - Se propone la otra bomba si está disponible y con `Status == 0`; si no, se repite la misma.
- **Manifolds por consigna:** el proceso escribe `Manifold_SP` (0 = cerrado, n = destino). Un bloque cierra las otras válvulas, abre la del destino recién cuando todas confirman cerrado, y calcula `Manifold_PV`. El proceso espera `PV == SP`.
- **Reset de fallas:**
  - `Reset_falla` por sector, que puede venir del HMI o de un pulsador físico.
  - Va a todas las FB del sector.
  - Se autorresetea con un TON de 1 s ("reset del reset").
- **Avisos:** una FC por sector. Cada segmento hace `HMI_Avisos_<S>.n := condición`, por ejemplo NOT de emergencia, NOT de guardamotor 24 V, sobrenivel o nivel ≥ 100 %. Las emergencias y los sobreniveles son NC: la falla es `NOT señal`.
- **Analógicas:** FC de escalado (`esc_I_R` / `esc_R_I`) con min/max de entrada y salida, y luego se recortan los negativos a 0 (`MOVE 0.0` si ≤ 0). Las consignas del HMI (velocidad 0..100 %) se limitan antes de escalarlas a la salida.
- **Pilotos y semáforo del tablero:**
  - Piloto de pulsador: titila con `Clock_1Hz` cuando la marcha está habilitada pero no arrancó; fijo cuando está en marcha.
  - Semáforo: verde = emergencias OK; rojo = alguna emergencia; amarillo titilante = algún aviso o `Status == 2`.
- **Datos del operador:** antes de habilitar el inicio, se valida que el operador haya cargado los datos obligatorios (lote, remito). Con Weintek, un string vacío llega como `$00`, así que se detecta con `LEFT`/`LEN`/`S_COMP`. Se registran fecha y hora con `RD_LOC_T` y se arma un registro (lote, remito, litros) que se limpia al cerrar el lote.
- **Simulación:** una FC que copia K → C (confirmación) y pone guardamotor OK. Se llama desde OB1 con EN = false; se habilita solo para probar sin planta.

### 6.2 Organización de referencia
- CPU S7-1500 con periferia remota PROFINET, una estación por sector. El nombre del IO-Device es el del sector.
- **OB1 (Main):** un segmento por sector (`GESTION PROGRAMA SECTOR <X>`) que llama a la FC principal del sector. Además: caudalímetros, diagnóstico PROFINET, simulación (deshabilitada) y reset por pulsador físico.
- **OB100 (Startup):** setea `Reset_falla` y `Automatico` = 1 en todos los sectores (en branagro, el PLC arranca en automático). El modo de arranque (auto o manual) **se define según el proceso**: preguntarlo y anotarlo en `PROYECTO.md`. No suponerlo.
- Una carpeta por sector, con un rango de numeración por sector (TQS 1xx, INT 2xx, CLT 3xx, SMT 4xx, PWR 5xx).
  | N.º | Contenido |
  |---|---|
  | FC x00 | Principal del sector: interfaz HMI de válvulas y motores, instancias, avisos, analógicas, secuencias, reset |
  | FC x01 | `Motores y Valvulas`: un segmento por equipo, titulado `TAG Descripción` |
  | FC x02 | `Avisos`: un segmento por aviso, titulado `TAG DESCRIPCIÓN dirección` |
  | FC x03 | `analogicas`: un segmento por señal, titulado con su descripción y referencia eléctrica |
  | FC x04..x19 | Subcarpeta `Automatico`: una FC por proceso o secuencia |
  | DB x00 / x50 | Instancia de `HMI_Valvulas` / `HMI_Motores` del sector |
  | DB x01..x49 | Instancias de válvulas (`SECTOR-EVn`) |
  | DB x51..x89 | Instancias de motores (`SECTOR-BCn`, `-BEn`, `-AGn`) |
  | DB x90 / x91 / x92 | `HMI_Avisos_<S>` (bits de alarma) / `HMI_Variables_<S>` (modo, reset, SP/PV) / `<S>_procesos` (estado de secuencias) |
- **Bloques tipo:** cada proyecto define los suyos según los equipos de la planta. Los proyectos son variados, así que no hay una librería fija. Lo que se mantiene es el criterio: una FB por tipo de equipo, con modo, comandos, alarmas memorizadas y `Status`. Los de branagro (fuera de las carpetas de sector) son:
  | Bloque | Lenguaje | Función |
  |---|---|---|
  | `Motor` (FB) | KOP | Manual/Auto, mantenimiento, guardamotor, discrepancia de contactor, horas de marcha, Status |
  | `Válvula Mono/Biestable` (FB) | KOP | Con o sin finales de carrera, fallas de posición, simulación |
  | `HMI_Motores` / `HMI_Valvulas` (FB) | SCL | Faceplate único: el HMI escribe `Nro_DB` y el FB lee y escribe esa instancia con PEEK/POKE. El nombre del equipo sale de un `CASE` |
  | `Caudalimetros` (FB) | — | — |
  | `DIAG PROFINET` (FB) | — | — |
  | `esc_I_R` / `esc_R_I` (FC 600/601) | — | Escalado, con la UDT `struct_analog` (max/min in/out) |
  | `Simulacion` (FC) | — | Simula retornos para probar sin planta |
- Interfaz de las FB tipo: entradas de campo y modo; salidas de mando, alarmas y Status; comandos `Cmd_Auto_On/Off` y `Cmd_Manual_On/Off` como InOut.
- **Lenguaje:** KOP en casi todo. SCL solo para el manejo de datos del HMI.
- **Acceso a bloques:** con HMI Siemens, acceso optimizado en todo. Solo con HMI de otra marca (por ejemplo Weintek, o PEEK/POKE como en branagro) se usa acceso estándar en las FB tipo y los DB de HMI.
- **Comentarios:** cada segmento lleva título (equipo, aviso o paso de secuencia). Los equipos alternativos se documentan en el comentario del segmento (ej. "próxima bomba a usar").
- Escalado analógico S7-1500: 0..27648 = 0..10 V / 4..20 mA = 0..100 %.
- **Cabecera y comentarios (obligatorio):** cada bloque lleva en sus propiedades el autor (iniciales) y la versión, y en el comentario del bloque, su función y un historial de cambios (fecha, autor, cambio). Cada variable de interfaz lleva su comentario.

## 7. Estándar HMI
- **Por defecto, HMI Siemens** (WinCC Unified / Comfort, dentro de TIA). Solo si el cliente lo pide (por ejemplo para bajar costos) se usa otra marca, como Weintek, en un proyecto aparte `<linea>_HMI_<ver>_<autor>_<fecha>`.
- Del lado PLC se prepara:
  - Un DB de avisos por sector.
  - Un DB de variables por sector (modo, reset, SP/PV, procesos).
  - En Siemens: un faceplate por tipo de equipo, conectado a la instancia del equipo.
- Estilo adoptado (por ahora):
- Estilo "alto rendimiento" (ISA-101): fondo gris pálido, equipos en grises, color saturado solo para estados anormales y alarmas. Sin degradados ni 3D.
- Layout:
  - Cabecera (~10 % del alto): logo, título de pantalla, alarmas, usuario y fecha/hora.
  - Contenido.
  - Barra de navegación abajo, con botones de 40 px de alto como mínimo.
- Paleta:
  | Uso | Color |
  |---|---|
  | Fondo pantalla | `#E4E6E9` |
  | Paneles/tarjetas | `#F3F4F6` |
  | Cabecera / navegación | `#D3D8DF` |
  | Bordes | `#A7AFBA` |
  | Texto principal / secundario | `#1F2933` / `#5B6573` |
  | Valores de proceso | `#0B3D91` |
  | Botón normal / presionado | `#D9DDE3` / `#B5BDC8` |
  | Selección activa | `#2F5D8A` (texto blanco) |
  | En marcha | `#2E7D32` (verde apagado) |
  | Parado | `#F3F4F6` con borde `#7A828C` |
  | Alarma crítica / falla | `#D32F2F` |
  | Advertencia | `#F57C00` |
  | Info | `#0288D1` |
- Jerarquía de pantallas:
  - N1: vista general.
  - N2: pantalla de sector.
  - N3: faceplate de equipo.
  - N4: diagnóstico.
- **Logo:** va en la cabecera, con un tamaño proporcionado a la pantalla y sin invadir (más o menos la altura de la cabecera menos el margen, y no más del 15 % del ancho).
- Tipografía: Arial.

## 8. Herramientas (TIA V21: MCP tia-portal + Openness)
- El MCP cubre:
  - Tags, bloques y compilación del PLC.
  - Tags y alarmas de HMI Unified.
  - Red básica.
- El MCP no crea pantallas ni conexiones HMI.
- Conexión HMI panel–PLC: se crea por Openness con `${CLAUDE_PLUGIN_ROOT}/scripts/tia-hmi-conexion.ps1` (verificado el 2026-12-14 con un TP700 Comfort). Va en el módulo de runtime del panel (`HMI_RT_n`); desde la raíz del equipo, TIA la rechaza.
- Tags HMI Classic (verificado el 2026-12-14, TP700 Comfort + S7-1500):
  - Openness no los crea con `Create`; se importan por XML (`TagTables.Import`).
  - Los tags internos y los que solo llevan conexión se importan bien.
  - El enlace simbólico al tag del PLC no se exporta ni se importa: el link `ControllerTag` del manual da error, y un tag sin ese link queda con la Variable PLC vacía. Hasta encontrar otra vía, el enlace se hace a mano (arrastrar los tags del PLC a la tabla del HMI).
  - Alternativa: `${CLAUDE_PLUGIN_ROOT}/scripts/tia-hmi-classic-tags.ps1` crea los tags con dirección absoluta (Bool, Int, DInt y Real verificados: compilan; Real va sin `Coding`, si no TIA rechaza el import y se cierra). Sirve para I/Q/M y DB estándar; no para DB optimizados.
- `patch_block_logic` sobre OB1 colgó TIA: importar bloques por SimaticML (`${CLAUDE_PLUGIN_ROOT}/scripts/tia-import-block.ps1`).
- En KOP, las ramas OR por XML fallaron: usar S/R o segmentos separados.
- Pantallas HMI Classic (verificado el 2026-12-14, TP700 Comfort: importa y compila sin errores): `${CLAUDE_PLUGIN_ROOT}/scripts/tia-hmi-classic-pantalla.ps1` genera la pantalla desde un JSON (rectángulo, texto, campo E/S, botón con SetBit/ActivateScreen, piloto que cambia de color según un tag, texto de estado con su lista de textos de bit) con la paleta del estándar. Ejemplo en `scripts/ejemplos/`. La pantalla de inicio no se puede fijar por Openness: a mano. ResetBit al soltar: sin verificar.
- Openness Unified crea pantallas, objetos, eventos (JS) y dinamizaciones.
  - Textos con formato `<body><p>…</p></body>`.
  - Pantalla de inicio: `RuntimeSettings.SetAttribute('StartScreen','<nombre>')`.
- A mano en TIA (Openness no lo permite):
  - Módulos de potencia G120.
  - Rango de canales analógicos: verificado el 2026-12-14 que Openness expone `OperatingType` y `OperatingRange` como escribibles (script `${CLAUDE_PLUGIN_ROOT}/scripts/tia-hw-atributos.ps1`). Falta probar la escritura y la tabla de códigos; hasta entonces, a mano.
  - Contraseñas.
- Guardar requiere confirmar en el diálogo; si vence el tiempo, guardar con Ctrl+S.

## 9. Pruebas y entregables
- Probar en PLCSIM (idealmente PLCSIM Advanced) antes de la FAT: E/S, enclavamientos, cada alarma, modos y falla de comunicación.
- Entregables de la ID:
  - Programa PLC/HMI.
  - Lista de alarmas.
  - Listado IO actualizado.
  - Protocolo FAT/SAT.
