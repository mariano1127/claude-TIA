---
name: nuevo-proyecto
description: Prepara la carpeta de un proyecto TIA Portal para trabajar con Claude según el estándar 3Bases. Crea PROYECTO.md (datos de la obra) y un CLAUDE.md corto que lo importa. Usar al empezar un proyecto nuevo o cuando una carpeta de proyecto TIA no tiene PROYECTO.md.
---

# Nuevo proyecto 3Bases

Objetivo: dejar en la carpeta del proyecto (la que contiene el `.ap21`) dos archivos:
- `PROYECTO.md`: datos propios de esta obra.
- `CLAUDE.md`: tres líneas que importan `PROYECTO.md` y recuerdan aplicar el estándar.

## Pasos
1. Si ya existe `PROYECTO.md` o `CLAUDE.md`, leerlos y proponer solo lo que falta. No pisar nada sin OK.
2. Juntar los datos. Primero leer lo que haya en la carpeta (documentos de la IB: descripción funcional, listado de equipos, listado de señales IO, planos). Si el MCP tia-portal está disponible, usar `get_project_status` y `network_read` (`read_hardware_config`) para tomar el hardware real. Preguntar en un solo mensaje lo que falte:
   - Cliente, línea / planta, número de OT si existe.
   - Nombre del archivo según la convención `<linea>_<ver3>_<iniciales>_<AAMMDD>`.
   - Hardware: CPU, periferia, HMI (modelo y resolución), variadores, red e IP.
   - Sectores o áreas, con su prefijo de 3 letras.
   - Nomenclatura de señales que fija el proyecto (cliente, IB o planos). Si no hay, proponer una y pedir confirmación.
   - Modo de arranque del PLC (automático o manual), según el proceso.
   - Documentos de entrada disponibles y su ubicación.
3. Mostrar el borrador de ambos archivos y esperar el OK antes de escribir.

## Plantilla PROYECTO.md
```markdown
# Datos del proyecto
- Cliente / planta / OT:
- Archivo: `<linea>_<ver>_<autor>_<AAMMDD>.ap21`, TIA Portal V21.
- Documentos de entrada (IB): <rutas>
- Hardware:
  | Equipo | Modelo | IP |
  |---|---|---|
- HMI: <Siemens modelo + resolución | otra marca si el cliente la pidió>. Pantalla de inicio: <nombre>.
- Sectores: <PREFIJO = descripción, rango de numeración>
- Nomenclatura de señales: <definida por cliente/IB/planos, con ejemplos>
- Modo de arranque del PLC: <automático | manual>
- Pendientes / decisiones del proyecto:
```

## Plantilla CLAUDE.md
```markdown
Proyecto TIA Portal de 3Bases. Aplicar siempre el estándar de la empresa (skill `3bases-tia:estandar-tia`) antes de leer o modificar el proyecto.

@PROYECTO.md
```
