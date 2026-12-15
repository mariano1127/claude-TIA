---
name: importar-io
description: Convierte el listado de señales IO del proyecto (Excel de la IB, por ejemplo "10 Listado señales IO.xlsx") en tags PLC de TIA Portal con nombre, tipo, dirección y comentario según la nomenclatura del proyecto, y los crea con el MCP tia-portal previa vista previa. Usar cuando piden cargar, importar o crear tags desde un listado de IO.
---

# Importar tags desde el listado de señales IO

## Pasos
1. Leer `PROYECTO.md` para saber la nomenclatura de este proyecto. Si no está definida, preguntarla antes de seguir: no suponer la de otro proyecto.
2. Leer el Excel completo (todas las hojas). Identificar las columnas: dirección / canal, nombre o tag, descripción, tipo de señal, referencia eléctrica (`=+SECTOR.A1-…`), lógica (NA/NC, 1=…).
3. Armar la tabla propuesta y mostrarla antes de escribir:
   | Tabla | Nombre | Tipo | Dirección | Comentario |
   - Tablas: `entradas` y `salidas` (analógicas en crudo, tipo Word/Int, en entradas o salidas según corresponda).
   - Comentario = descripción + lógica de la señal + referencia eléctrica. Ejemplo: `BOMBA 1 GUARDAMOTOR 1=OK =+INT.A1-11Q1:14`.
   - Reservas cableadas: incluirlas con la bornera en el comentario.
   - Marcar aparte: filas incompletas, direcciones duplicadas, nombres repetidos y direcciones que no existen en el hardware configurado (verificar con `network_read` → `read_hardware_config` con `includeIoDetails`).
4. Con el OK: `plc_write` con `dryRun:true` (`create_tag_table` si faltan, `create_tag`), mostrar el preview, y aplicar solo después del OK. Lotes de hasta 50 operaciones.
5. Compilar (`compile_check`), informar errores y advertencias, y guardar el proyecto.
