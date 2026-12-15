---
name: revisar-zap
description: Revisa un proyecto TIA Portal archivado (.zap15 a .zap21) en solo lectura, sin tocar el original. Lo abre en una copia, exporta los bloques y resume hardware, estructura y la lógica real KOP/SCL. Usar cuando piden revisar, analizar, auditar o aprender de un proyecto existente o de una versión anterior.
---

# Revisar un .zap (solo lectura)

Regla: el archivo original (Drive, servidor, otro proyecto) **no se modifica nunca**. Se trabaja sobre una copia.

## Pasos
1. Copiar el `.zapXX` a una carpeta de trabajo nueva y vacía, por ejemplo `%TEMP%\revision_<nombre>\archive\`. Si está en Google Drive y no hay acceso de archivos, pedir al usuario que lo descargue.
2. Ejecutar el script (abre una instancia de TIA **sin interfaz**, aparte de la del usuario):
   ```
   powershell -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/tia-review-archive.ps1" -Archive "<copia.zapXX>" -ProjDir "<carpeta vacía>\proj" -OutDir "<carpeta>\export"
   ```
   - Desarchiva con upgrade a V21, compila **la copia** (los bloques quedan inconsistentes tras el upgrade y sin compilar no se exportan) y exporta bloques, UDT, tags y hardware. Cierra sin guardar.
   - Si falla por un GSD faltante (por ejemplo, periferia de terceros): el GSD suele venir dentro de la copia en `AdditionalFiles\GSD`. Pedir al usuario que lo instale en TIA (*Opciones → Administrar archivos GSD*) y repetir.
3. Convertir la lógica a texto legible:
   ```
   powershell -ExecutionPolicy Bypass -Command "Get-ChildItem '<export>\blocks' -Filter 'BLK_*.xml' | ForEach-Object { & '${CLAUDE_PLUGIN_ROOT}/scripts/tia-lad2txt.ps1' -Path $_.FullName -Out ('<export>\txt\' + $_.BaseName + '.txt') }"
   ```
4. Leer la lógica real (no solo los nombres): OB1 y OB100, FB tipo, FC principal de cada sector, avisos, analógicas y al menos una secuencia completa.
5. Informar de forma breve:
   - Datos del proyecto, hardware y red.
   - Estructura: carpetas, numeración, bloques por tipo y lenguaje.
   - Cómo está resuelta la lógica (modos, comandos, alarmas, secuencias, recursos).
   - Diferencias con el estándar 3Bases y defectos encontrados (por ejemplo, títulos que no coinciden con la lógica, typos, estilos mezclados), con bloque y segmento.
6. Al terminar, verificar que la instancia sin interfaz se haya cerrado (el log dice "Instancia TIA cerrada"). No borrar las copias sin que el usuario lo pida.
