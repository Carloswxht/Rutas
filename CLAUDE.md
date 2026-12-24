@PLATAFORMA.md

# CLAUDE.md — Rutas (de autonomIA Lab)

Las bases comunes están en `PLATAFORMA.md` (copia tal cual de la maestra de `Carloswxht/AutonomIA-Lab`; no se cambia aquí). Si este archivo contradice a `PLATAFORMA.md`, gana `PLATAFORMA.md`. La ficha aprobada por Carlos el 24 dic 2026 está en `docs/ficha.md`: es lo que manda sobre qué es el producto.

- **Al empezar cada sesión:** comparar la versión de `PLATAFORMA.md` (hoy: **27, 24 dic 2026**) con la maestra y leer las entradas nuevas de `docs/fallos-aprendidos.md` de `AutonomIA-Lab`.
- **Al terminar cada bloque de trabajo:** actualizar este archivo («Pendiente» y «Dónde lo dejamos»).
- **Este repositorio es público:** no escribir aquí nombres de clientes posibles, personas, correos ni teléfonos reales. Los ejemplos, siempre inventados.

## Qué es
- **Rutas, de autonomIA Lab**: programa los viajes de las furgonetas de una empresa y los enseña en un mapa. Frase: **«Vea dónde va cada furgoneta y ahórrese viajes.»**
- **Para quién:** empresas con furgonetas propias, desde una y sin límite (pensada para llegar a 100), que llevan material a sus obras o clientes: parquet, reformas, fontanería, electricidad, muebles, reparto.
- **Compra** el dueño. **Usan** los encargados, los conductores y la gente de obra, sin conocimientos de tecnología: letra grande, botones grandes, frases cortas, trato de usted.

## Nombres
| | |
|---|---|
| Repositorio | `Carloswxht/Rutas` (público) |
| Carpeta en la base | `rutas` |
| Sufijo | `_rutas` |
| Tipo y producto en `comun` | `rutas` |
| Dirección | `rutas.autonomialab.es` (falta crearla en DonDominio) |
| Enlace de cada empresa | `?e=slug`, como Turnos |

Comprobado el 24 dic 2026 en `autonomialab-db`, solo leyendo: no hay carpeta `rutas`, ninguna función con `_rutas` ni ningún negocio de tipo `rutas`.

## Qué hace
1. Programa los viajes de cada furgoneta: a dónde, qué lleva, en qué orden y a qué hora aproximada.
2. Los enseña en un mapa real, cada furgoneta con su color y su número.
3. **«Le pilla de paso»:** compara lo que tarda el viaje con y sin la parada nueva; si se alarga menos del límite de la empresa (10 minutos al empezar), la propone.
4. El operario pide desde la obra lo que le falta.
5. Cuenta los viajes de cada obra y cuántos fueron por material que faltaba.

## Pantallas
| Pantalla | Quién | Qué tiene |
|---|---|---|
| Mapa | Encargado, dueño | Todas las furgonetas, su viaje y los siguientes; cuáles están libres. Con muchas: buscador, grupos y «solo las que tienen problema» |
| ¿Quién lo lleva? | Encargado | El encargo nuevo, la mejor furgoneta, las demás y «Llamar» si ya salió |
| Día por horas | Encargado | Una fila por furgoneta; arrastrar viajes (pantalla grande) |
| Una furgoneta | Encargado | Sus paradas en orden, lo que lleva y quién lo programó |
| Mis paradas | Conductor | «Salgo», «Ir» (abre Google Maps), «Entregado», «No he podido» |
| Me falta material | Obra | Qué falta, foto, para hoy o mañana |
| Viajes por obra | Dueño | Viajes del mes, los de material que faltaba y los aprovechados |
| Ajustes | Dueño | Furgonetas, sitios, personas y accesos, logo, color y límite de «de paso» |
| `/plataforma/` | Carlos | Altas de empresas, «Copiar enlaces», opciones |

## Roles
Dueño · Encargado (puede haber varios a la vez) · Conductor (solo lo suyo) · Obra (solo pide y ve sus pedidos).

## Qué guarda (carpeta `rutas`, todo con `negocio_id`; aplicada en `autonomialab-db` el 24 dic 2026, huellas iguales a la copia probada)
| Tabla | Contenido |
|---|---|
| `ajustes_rutas` | Nombre, color, logo, límite de «de paso», opciones encendidas |
| `roles_rutas`, `miembros_rutas` | Qué puede hacer cada cuenta y qué conductor es |
| `vehiculos_rutas` | Número, color, grupo y, si quieren, matrícula |
| `conductores_rutas` | Nombre y teléfono |
| `sitios_rutas` | Almacén, obras y proveedores: dirección y punto en el mapa |
| `encargos_rutas` | Qué se pide, para dónde y cuándo, quién lo pidió y si es por material que faltaba |
| `paradas_rutas` | Encargo, furgoneta, orden, hora prevista, salida, entrega o «no he podido», foto, y si se aprovechó un viaje |
| `historial_rutas` | Quién cambió qué y cuándo (lo apunta la base sola; nunca el número de teléfono) |
| `marcas_rutas` | Cada pulsación del conductor, con su clave, para no apuntarla dos veces si se reenvía |
| `errores_rutas` | Fallos de la app, sin datos personales (bases v22, punto 5) |

- Nada se borra: se archiva, se anula o se da de baja.
- No guarda la posición de la furgoneta, precios ni datos de salud.
- Nombres y teléfonos son datos personales: contrato de encargo antes del primer cliente real, revisado con el asesor.

## Cómo funciona
- Páginas fijas en GitHub Pages, base `autonomialab-db`, entrada con Supabase, como los demás.
- El servicio de mapas da la ruta y los minutos. Su clave privada, solo como secreto de Supabase. **Google Maps, con un tope de consultas para no pasar de lo gratis** (Carlos, 24 dic 2026: «la idea es hacer eso gratis»). Según su página de precios, 10.000 consultas gratis al mes de cada tipo básico, para todas las empresas juntas. Si se llega al tope: última ruta guardada y hora estimada. «Ir» solo abre un enlace de Google Maps: gratis y sin clave.
- **Sin GPS:** los sitios y el camino son reales; la furgoneta se dibuja con «Posición aproximada», según la hora de «Salgo».
- **Sin IA al empezar.** «De paso» son cuentas.
- **De 1 a 100 furgonetas:** la misma app, sin tope en el código. Con muchas se agrupan y se filtran; el número manda, porque no hay 100 colores distintos. «De paso» descarta primero las lejanas y consulta el mapa solo para las cercanas. Se prueba con 1, 10, 50 y 100 antes de decir que las admite.

## La base (paso 1): `datos/cambios/2026-12-24-rutas-base.sql`
- **Permisos:** `ver_viajes`, `programar`, `mis_paradas`, `gestionar`. Encargado = los dos primeros; Conductor = `mis_paradas`; el dueño, todos. El rol Obra llega en la fase 3.
- **Dos encargados a la vez:** cada parada lleva `version` y cada furgoneta una `huella` de lo que le queda. Si otro lo cambió antes, la base contesta `CAMBIADO_POR_OTRO` y no pisa nada: la app recarga y lo enseña.
- **Conductor sin señal:** `marcar_parada_rutas` recibe una clave por pulsación y la hora del móvil. Repetida o tarde no da error: contesta `{ok, codigo, estado}` y la app la quita de su cola. Solo con `REINTENTAR` o sin conexión se manda otra vez.
- «No he podido» deja el encargo vivo: `reprogramar_viaje_rutas` le pone otra parada. Lo empezado no se cambia (`YA_EMPEZADA`). Lo que quedó sin hacer otros días sale en `atrasadas`.
- **Logo:** solo se admite un archivo de la carpeta de esa empresa en `logos-rutas`. Lo sube la Edge Function `subir-logo-rutas` (desplegar con `verify_jwt = false`), que pregunta a `logo_permiso_rutas`.
- **Pruebas:** `bash pruebas/base.sh` (Postgres local vacío; nunca en Supabase). GitHub las pasa en cada PR con Postgres 17 (`comprobar.yml`).

## La app (paso 2, v0.1)
- `index.html` (app), `plataforma/` (panel de Carlos), `js/conexion.js` (base y mensajes), `js/ui.js` (piezas, formularios, ventanas y **botón de atrás**), `js/app.js`, `js/plataforma.js`, `sw.js`.
- **Atrás (bases v27):** cada pantalla (`U.ir`) y cada ventana (`U.abrir`) es un paso del historial. No usar `pushState` fuera de `ui.js`.
- **Formularios:** `U.formulario` con `borrador` guarda lo escrito en el móvil y lo recupera al recargar.
- **Sin señal:** se enseña lo último guardado con su aviso. Al salir se borra todo del móvil menos el correo, el enlace y la imagen de la empresa.
- **Al subir de versión**, cambiar el número en `index.html`, `plataforma/index.html` y `sw.js` (una prueba lo comprueba).
- `manifiesto_rutas` (base): la app instalada lleva el nombre, el color y el logo de la empresa.
- **Pruebas:** `bash pruebas/app.sh` (navegador de móvil contra una base local completa; con `CAPTURAS=carpeta` guarda imágenes).

## Fases (cada una con el «sí» de Carlos)
1. Viajes, conductores, mapa y varios encargados a la vez. También `marca_publica_rutas`, `marca_correo_rutas`, `es_dueno_rutas`, logo subido por el dueño, `/plataforma/` y pruebas con dos empresas.
2. «Le pilla de paso».
3. Pedidos desde la obra y viajes por obra.
4. Opciones apagadas: pedir por voz con IA, GPS, avisos al móvil.

## Lo mirado en los otros productos (24 dic 2026, solo leer)
- **Turnos** es el modelo a seguir: páginas sin compilar (`index.html`, `js/`, `css/`), `js/conexion.js` con la clave publicable y mensajes claros, una sola app que enseña lo que toca a cada rol, `privado.exigir_turnos(permisos)` en cada función, roles con permisos en una tabla, `historial_turnos` apuntado por disparadores, `sw.js`, manifiesto por empresa y pruebas en `pruebas/base.sh` (Postgres local, dos empresas).
- **Logo:** Turnos lo sube con la Edge Function `archivos-turnos` al almacén `turnos`. Las bases v24 piden `subir-logo-rutas` y `logos-rutas`: aquí se siguen las bases.
- **Comprobación automática en GitHub:** solo la tiene `AutonomIA-Lab` (`ci.yml`). Rutas nace con la suya (bases v22, punto 2).
- **Nadie tiene aún** una tabla de errores de la app ni un mapa con rutas: Rutas sería la primera.

## Fallos aprendidos revisados
F1 a F5 leídos el 24 dic 2026. Aún no hay app; se tienen en cuenta desde el primer día:
- F1: el conductor ve sus paradas guardadas en el móvil; lo que marque sin señal se guarda y se manda después, sin repetirse.
- F2: correos sin espacios ni punto final. F3: primero la base, luego la web.
- F4: la app se pone al día sola, nunca con un formulario a medias. F5: alto de las listas sobre la barra de abajo.

## Pendiente
- **Paso 2, falta de Carlos, a mano y guiado:** CNAME `rutas` → `carloswxht.github.io` en DonDominio, GitHub Pages (rama `main`, dominio propio y HTTPS) y `https://rutas.autonomialab.es/**` en las Redirect URLs de Supabase. Después: dar de alta la primera empresa en `/plataforma/` y probar correos y logo de verdad, en Android y en iPhone.
- Al buscar direcciones en el mapa (paso 4): si cambia la dirección de un sitio, su punto se borra y hay que volver a buscarlo.
- Fase 1 aprobada (Carlos, 24 dic 2026: «Sí»), por pasos, cada uno con su «sí»: 1) base, 2) entrar y ajustes, 3) viajes y conductor, 4) mapa, 5) prueba con 1, 10, 50 y 100 furgonetas.
- Antes del paso 4: confirmar precios y condiciones de Google Maps para España (sobre todo qué datos deja guardar) y poner el tope.
- Mirar el registro de marcas y `rutas` en DonDominio.
- Precio: sin decidir, no inventarlo.
- Un correo solo puede tener una cuenta en todo autonomIA Lab: quien ya use SueloPro necesitará otro correo aquí.

## Para llevar a las bases (desde `autonomialab`)
- Nada todavía. Cuando Rutas funcione: fila del registro y ficha para la web.

## Fallos para las bases
- Ninguno todavía.

## Dónde lo dejamos (24 dic 2026)
- Repositorio preparado: bases v26, estas notas, la ficha y `.gitignore`. Maqueta de la fase 1 (privada, de Carlos; datos inventados): `https://claude.ai/artifact/GjZdBXAtoa9gwJizuoXznJ`. Fase 1 aprobada. Paso 1 (la base) aplicado y fusionado. Paso 2 (entrar, ajustes, logo y plataforma) aplicado en la base, con `subir-logo-rutas` desplegada y el código en `main` (PR 4). Falta que Carlos encienda la dirección para poder abrirla.
