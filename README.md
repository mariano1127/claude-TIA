# Plugins de Claude de 3Bases

Este es el marketplace interno de 3Bases. Contiene un solo plugin, `3bases-tia`, para programar en TIA Portal V21 con Claude Desktop (pestaña Code) siguiendo el estándar de la empresa.

## Qué trae `3bases-tia`

| Parte | Qué hace |
|---|---|
| Skill `estandar-tia` | Estándar de la empresa: reglas de trabajo con IA, proceso, nombres, patrones de lógica PLC, HMI, herramientas y pruebas. Claude lo carga cuando se trabaja en TIA. |
| Skill `nuevo-proyecto` | Arma `PROYECTO.md` y `CLAUDE.md` en la carpeta del proyecto. |
| Skill `revisar-zap` | Revisa un `.zapXX` en solo lectura sobre una copia y resume la lógica real. |
| Skill `importar-io` | Pasa el listado de señales IO a tags del PLC, con vista previa antes de crearlos. |
| `.mcp.json` | Conecta el MCP `tia-portal` (TiaMcpServer, modo lectura y escritura). |
| `scripts/` | Scripts Openness: importar bloques, revisar archivos y convertir KOP a texto. |
| `ejemplos/` | Pantalla Unified con la paleta de la empresa y un FC KOP en SimaticML. |

## Instalación

Seguir el instructivo "Claude + MCP TIA Portal V21 (3Bases)".

## Mantenimiento (solo el responsable)

- El estándar se edita en `plugins/3bases-tia/skills/estandar-tia/SKILL.md`. Se puede pedir a Claude, por ejemplo: "agregá esta regla al estándar del plugin".
- Este marketplace es una carpeta local, así que Claude lee los cambios en el momento.
  - Cada usuario los recibe al abrir una sesión nueva o al ejecutar `/reload-plugins`.
  - Un error en un archivo llega a todos, así que hay que revisar antes de guardar.
- Después de editar, validar:

  ```
  claude plugin validate <carpeta>
  claude plugin validate <carpeta>/plugins/3bases-tia
  ```

- Al cambiar algo, subir `version` en `plugins/3bases-tia/.claude-plugin/plugin.json` y anotar el cambio abajo.

## Cambios

| Versión | Fecha | Autor | Cambio |
|---|---|---|---|
| 0.1.3 | 2026-12-14 | Claude / responsable IA | Scripts HMI Classic: `tia-hmi-conexion.ps1` (conexión panel–PLC) y `tia-hmi-classic-tags.ps1` (tags por XML, dirección absoluta), y `tia-hw-atributos.ps1`. |
| 0.1.2 | 2026-12-14 | Claude / responsable IA | Regla 2.8: verificar todo antes de afirmarlo; lo no verificado se dice. |
| 0.1.1 | 2026-12-14 | Claude / responsable IA | El estándar agrega la verificación al iniciar sesión: vincular el proyecto y comprobar las herramientas. |
| 0.1.0 | 2026-12-11 | Claude / responsable IA | Primera versión: estándar, 3 skills, MCP y scripts. |
