# Ficha · Rutas, de autonomIA Lab

Ficha aprobada por Carlos el 24 dic 2026, con el nombre «Rutas». Creado solo el repositorio; falta todo lo demás.

## Nombres
| | Propuesta | Comprobación |
|---|---|---|
| Nombre | **Rutas**, de autonomIA Lab | No está en el registro (bases v26) |
| Repositorio | `Carloswxht/Rutas` | Creado por Carlos el 24 dic 2026, público |
| Carpeta en la base | `rutas` | Libre en el registro y en `autonomialab-db` |
| Sufijo | `_rutas` | Libre en el registro; ninguna función lo usa |
| Tipo y producto | `rutas` | Libre en `comun.negocios` y `comun.productos_contratados` |
| Dirección | `rutas.autonomialab.es` | Libre en el registro; falta mirarlo en DonDominio |
| Enlace de cada empresa | `?e=slug` | Como Turnos |

Ya cogidos: `comun`, `autonomialab`, `multibar`, `gymbro`, `suelos`, `turnos`, `archivo_turnos` y el sufijo antiguo `_giralda`.
Descartados: «Furgonetas» y «De Paso» («Le pilla de paso» queda como nombre de la función).
«Rutas» es una palabra común, como «Turnos»: la marca que se protege es autonomIA Lab.

## Para quién
- Empresas con furgonetas propias, **desde una y sin límite** (pensada para llegar a 100), que llevan material a sus obras o clientes: parquet, reformas, fontanería, electricidad, muebles, reparto.
- Primer cliente posible: una empresa de instalación de parquet con 4 furgonetas (sin confirmar). Su nombre no se escribe aquí: el repositorio será público.
- **Compra** el dueño. **Usan** los encargados, los conductores y la gente de obra, sin conocimientos de tecnología.

## Qué hace
Frase: **«Vea dónde va cada furgoneta y ahórrese viajes.»**
1. Programa los viajes de cada furgoneta: a dónde, qué lleva, en qué orden y a qué hora aproximada.
2. Los enseña en un mapa real, cada furgoneta con su color.
3. Avisa de **«Le pilla de paso»**: compara lo que tarda el viaje con y sin la parada nueva. Si se alarga menos del límite de la empresa (10 minutos al empezar), la propone.
4. El parquetista o el operario pide desde la obra lo que le falta.
5. Cuenta los viajes de cada obra y cuántos fueron por material que faltaba.

## Pantallas
| Pantalla | Quién | Qué tiene |
|---|---|---|
| Mapa | Encargado, dueño | Todas las furgonetas, su viaje y los siguientes; cuáles están libres. Con muchas: buscador, grupos (zona o encargado) y «solo las que tienen problema» |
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

## Qué guarda (carpeta `rutas`, todo con `negocio_id`)
| Tabla | Contenido |
|---|---|
| `ajustes_rutas` | Nombre, color, logo, límite de «de paso», opciones encendidas |
| `roles_rutas`, `miembros_rutas` | Qué puede hacer cada cuenta y qué conductor es |
| `vehiculos_rutas` | Número, color, grupo y, si quieren, matrícula |
| `conductores_rutas` | Nombre y teléfono |
| `sitios_rutas` | Almacén, obras y proveedores: dirección y punto en el mapa |
| `encargos_rutas` | Qué se pide, para dónde y cuándo, quién lo pidió y si es por material que faltaba |
| `paradas_rutas` | Encargo, furgoneta, orden, hora prevista, salida, entrega o «no he podido», foto, y si se aprovechó un viaje |
| `historial_rutas` | Quién cambió qué y cuándo |

- Nada se borra: se archiva, se anula o se da de baja (bases v26).
- No guarda la posición de la furgoneta, precios ni datos de salud.
- Los nombres y teléfonos son datos personales: contrato de encargo antes del primer cliente real, revisado con el asesor.

## Cómo funciona
- Páginas fijas en GitHub Pages, base `autonomialab-db`, entrada con Supabase, como los demás.
- El servicio de mapas (Google u otro basado en OpenStreetMap) da la ruta y los minutos. Su clave privada, solo como secreto de Supabase. Falta elegirlo, mirando precio y condiciones.
- **Sin GPS:** los sitios y el camino son reales; la furgoneta se dibuja con «Posición aproximada», según la hora de «Salgo».
- **Sin IA al empezar.** El aviso «de paso» son cuentas.

## De 1 a 100 furgonetas
- La misma app, la misma base y las mismas pantallas; no hay tope en el código.
- Con 1 a 10 se ven todas a la vez. Con muchas, no caben: se agrupan y se filtran. El número manda, porque no hay 100 colores distintos.
- «Le pilla de paso» descarta primero las que están lejos y consulta el mapa solo para las más cercanas, para que sea rápido y no se dispare el gasto.
- El gasto del servicio de mapas crece con los viajes: tenerlo en cuenta en el precio.
- Se prueba con 1, 10, 50 y 100 furgonetas antes de decir que las admite.

## Fases (cada una con el «sí» de Carlos)
1. Viajes, conductores, mapa y varios encargados a la vez.
2. «Le pilla de paso».
3. Pedidos desde la obra y viajes por obra.
4. Opciones apagadas: pedir por voz con IA, GPS, avisos al móvil.

En la fase 1 también: `marca_publica_rutas`, `marca_correo_rutas`, `es_dueno_rutas`, logo subido por el dueño, `/plataforma/` y pruebas con dos empresas.

## Por decidir
- Nombre decidido: Rutas. Falta mirar el registro de marcas.
- Precio: sin decidir, no inventarlo.
- Servicio de mapas.
- Un correo solo puede tener una cuenta en todo autonomIA Lab: quien ya use SueloPro necesitaría otro correo para entrar aquí.
- Si la empresa ve a Suelos La Giralda como competencia, ofrecerle confidencialidad.

## Material hecho
Versión de prueba (privada, de Carlos): `https://claude.ai/artifact/FLZ1UCPiyp5x9znu3TdqeP`. Las imágenes están en el chat de Turnos del 22 al 24 dic 2026.
