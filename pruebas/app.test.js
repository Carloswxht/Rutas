// La app en un móvil (Chromium, 390 px) contra una base de prueba completa. Uso: bash pruebas/app.sh   (CAPTURAS=carpeta para guardar imágenes)
const { chromium } = require('playwright'), assert = require('assert'), { arrancar } = require('./servidor.js');
const REAL = 'https://dorunbacwnkwdatfscri.supabase.co';
(async () => {
  const s = await arrancar(process.env.BD), nav = await chromium.launch(); let n = 0, cap = 0;
  const bien = (t) => { n++; console.log('bien: ' + t); };
  const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==', 'base64');
  async function movil() {
    const c = await nav.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: process.env.CAPTURAS ? 2 : 1, isMobile: true, hasTouch: true, locale: 'es-ES', permissions: ['clipboard-read', 'clipboard-write'] });
    await c.route(REAL + '/**', async (r) => { if (c.cortado) return r.abort('internetdisconnected'); try { const x = await r.fetch({ url: r.request().url().replace(REAL, s.url) }); await r.fulfill({ response: x }); } catch { await r.abort().catch(() => {}); } });
    const p = await c.newPage(); p.fallos = []; p.setDefaultTimeout(8000);
    p.on('pageerror', (e) => p.fallos.push(e.message)); p.cortar = (v) => { c.cortado = v; };
    p.titulo = (t) => p.locator('h1', { hasText: t }).waitFor(); p.boton = (t) => p.getByRole('button', { name: t, exact: true }).click();
    p.toca = (t) => p.locator('.fila', { hasText: t }).first().click();
    p.foto = async (nombre) => {
      const ancho = await p.evaluate(() => document.documentElement.scrollWidth); assert(ancho <= 390, `${nombre}: se sale por el lado (${ancho})`);
      const chicos = await p.evaluate(() => [...document.querySelectorAll('button,select,input:not([type=radio]):not([type=file])')].filter((e) => e.offsetParent && e.getBoundingClientRect().height < 44).map((e) => e.textContent || e.name));
      assert.deepEqual(chicos, [], nombre + ': botones pequeños');
      if (process.env.CAPTURAS) { await p.waitForTimeout(250); await p.screenshot({ path: `${process.env.CAPTURAS}/${String(++cap).padStart(2, '0')}-${nombre}.png` }); }
    };
    return p;
  }
  const abrirCorreo = (c) => { const u = new URL(c.a); u.searchParams.set('token_hash', c.t); u.searchParams.set('type', 'recovery'); return u.href; };
  const cuenta = (t) => s.sql(`select count(*) from rutas.${t}`);

  // Un solo número de versión en todas partes: si no, el móvil mezclaría archivos viejos y nuevos.
  const lee = (f) => require('fs').readFileSync(require('path').join(__dirname, '..', f), 'utf8'), ver = lee('index.html').match(/data-version="([\d.]+)"/)[1];
  for (const f of ['index.html', 'sw.js', 'plataforma/index.html']) for (const m of lee(f).matchAll(/(?:\?v=|rutas-v|>v)(\d[\d.]*)/g)) assert.equal(m[1], ver, f + ': versión ' + m[1]);
  // ---------------------------------------------------------------- plataforma: alta
  await s.sql(`insert into comun.negocios (slug,nombre,tipo) values ('autonomialab','autonomIA Lab','plataforma'); insert into comun.usuarios (negocio_id,email,name,password_hash) select id,'plataforma@prueba.test','Plataforma','x' from comun.negocios`);
  s.claves['plataforma@prueba.test'] = 'clave-larga';
  const pl = await movil(); await pl.goto(s.url + '/plataforma/');
  await pl.fill('[name=email]', 'plataforma@prueba.test'); await pl.fill('[name=clave]', 'clave-larga'); await pl.boton('Entrar'); await pl.titulo('Empresas');
  await pl.boton('Dar de alta una empresa'); await pl.fill('[name=nombre]', 'Tarimas Ejemplo'); assert.equal(await pl.inputValue('[name=slug]'), 'tarimas-ejemplo');
  await pl.fill('[name=dueno]', 'Ana Prueba'); await pl.fill('[name=email]', ' Ana@prueba.test. '); await pl.foto('plataforma-alta'); await pl.boton('Dar de alta'); await pl.titulo('Empresas');
  await pl.locator('.empresa', { hasText: 'Tarimas Ejemplo' }).waitFor(); await pl.foto('plataforma'); assert.equal(s.correos[0].para, 'ana@prueba.test'); bien('alta de empresa y correo al dueño, sin el punto del dictado');
  await pl.locator('.empresa').click(); await pl.boton('Copiar enlace'); assert.equal(await pl.evaluate(() => navigator.clipboard.readText()), s.url + '/?e=tarimas-ejemplo'); await pl.foto('plataforma-ficha'); bien('copiar el enlace de la empresa');
  await pl.goBack(); await pl.titulo('Empresas'); bien('plataforma: atrás vuelve a la lista');

  // ---------------------------------------------------------------- el dueño abre su enlace, pone su contraseña y entra
  const p = await movil(); await p.goto(s.url + '/?e=tarimas-ejemplo'); await p.titulo('Tarimas Ejemplo'); await p.foto('entrar'); bien('el enlace abre con el nombre de la empresa');
  await p.fill('[name=email]', 'ana@prueba.test'); await p.fill('[name=clave]', 'mala'); await p.boton('Entrar'); await p.getByText('no son correctos').waitFor(); bien('contraseña mala: aviso claro');
  await p.goto(abrirCorreo(s.correos[0])); await p.titulo('Su contraseña'); assert(!/token_hash/.test(p.url())); await p.fill('[name=clave]', 'corta'); await p.boton('Guardar y entrar'); await p.getByText('al menos 8').last().waitFor();
  await p.foto('contrasena'); await p.fill('[name=clave]', 'contraseña-de-ana'); await p.boton('Guardar y entrar'); await p.titulo('Tarimas Ejemplo'); await p.getByText('Hola, Ana').waitFor(); await p.foto('inicio-vacio'); bien('contraseña nueva y dentro');
  const otro = await movil(); await otro.goto(abrirCorreo(s.correos[0])); await otro.getByText('ha caducado').waitFor(); bien('el enlace del correo solo vale una vez');

  // ---------------------------------------------------------------- fichas
  await p.toca('Sitios'); await p.boton('Añadir sitio'); assert(await p.locator('[value=almacen]').isChecked()); await p.fill('[name=nombre]', 'Almacén'); await p.fill('[name=direccion]', 'Calle Inventada, 1, Sevilla'); await p.foto('sitio'); await p.boton('Guardar'); await p.titulo('Sitios'); await p.locator('.fila', { hasText: 'Almacén' }).waitFor(); bien('sitio guardado y de vuelta en la lista');
  await p.goBack(); await p.titulo('Tarimas Ejemplo'); bien('atrás va al inicio, sin pasar otra vez por el formulario');
  await p.toca('Conductores'); for (const c of ['Carla Ejemplo', 'Diego Ejemplo']) { await p.boton('Añadir conductor'); await p.fill('[name=nombre]', c); await p.fill('[name=telefono]', '600 000 001'); await p.boton('Guardar'); await p.locator('.fila', { hasText: c }).waitFor(); } await p.goBack();
  await p.toca('Furgonetas'); await p.boton('Añadir furgoneta'); assert.equal(await p.inputValue('[name=numero]'), '1'); await p.selectOption('[name=conductor_id]', { label: 'Carla Ejemplo' }); await p.foto('furgoneta'); await p.boton('Guardar'); await p.locator('.fila', { hasText: 'Carla' }).waitFor();
  await p.boton('Añadir furgoneta'); assert.equal(await p.inputValue('[name=numero]'), '2'); assert(!(await p.locator('[name=conductor_id]').textContent()).includes('Carla')); await p.fill('[name=numero]', '1'); await p.boton('Guardar'); await p.getByText('Ya hay otra furgoneta con ese número').waitFor(); bien('número repetido: lo dice y no pierde nada');
  await p.fill('[name=numero]', '2'); await p.selectOption('[name=conductor_id]', { label: 'Diego Ejemplo' }); await p.boton('Guardar'); await p.locator('.fila', { hasText: 'Diego' }).waitFor(); await p.foto('furgonetas'); assert.equal(await cuenta('vehiculos_rutas'), '2'); bien('dos furgonetas con número y color distintos');

  // ---------------------------------------------------------------- botón de atrás (bases v27)
  await p.toca('Diego'); await p.fill('[name=grupo]', 'Norte'); await p.goBack(); await p.getByText('¿Salir sin guardar?').waitFor(); assert(await p.locator('#aviso').isHidden()); await p.foto('salir-sin-guardar'); await p.goBack(); await p.locator('#velo').waitFor({ state: 'hidden' }); assert.equal(await p.inputValue('[name=grupo]'), 'Norte'); bien('atrás con algo a medias pregunta; otra vez atrás cierra la pregunta');
  await p.goBack(); await p.locator('#velo').getByRole('button', { name: 'Salir sin guardar' }).click(); await p.titulo('Furgonetas'); await p.goBack(); await p.titulo('Tarimas Ejemplo'); bien('salir sin guardar vuelve en orden');
  await p.toca('Furgonetas'); await p.toca('Diego'); assert.equal(await p.inputValue('[name=grupo]'), ''); await p.boton('Dar de baja'); await p.goBack(); await p.titulo('Furgoneta 2'); await p.locator('#velo').waitFor({ state: 'hidden' }); assert.equal(await s.sql('select count(*) from rutas.vehiculos_rutas where activo'), '2'); bien('atrás cierra la ventana sin dar de baja');
  // Recargar con la pantalla abierta: sigue donde estaba, y lo escrito también (F1).
  await p.fill('[name=grupo]', 'Sur'); await p.reload(); await p.titulo('Furgoneta 2'); assert.equal(await p.inputValue('[name=grupo]'), 'Sur'); await p.getByText('Hemos recuperado').waitFor(); bien('recargar a medias no pierde lo escrito');

  // ---------------------------------------------------------------- sin señal, lenta
  p.cortar(true); await p.reload(); await p.titulo('Furgoneta 2'); assert.equal(await p.inputValue('[name=grupo]'), 'Sur'); await p.boton('Guardar'); await p.getByText('No hay conexión').waitFor({ timeout: 25000 }); assert.equal(await p.inputValue('[name=grupo]'), 'Sur'); await p.foto('sin-conexion'); bien('sin señal: no guarda, lo dice y no pierde nada');
  p.cortar(false); await p.boton('Guardar'); await p.titulo('Furgonetas'); await p.locator('.fila', { hasText: 'Sur' }).waitFor(); bien('al volver la señal, se guarda');
  p.cortar(true); await p.reload(); await p.getByText('Esto es lo último guardado').waitFor({ timeout: 25000 }); await p.locator('.fila', { hasText: 'Diego' }).waitFor(); p.cortar(false); bien('sin señal se ve lo último guardado');
  s.lento.ms = 1500; await p.reload(); await p.locator('.fila', { hasText: 'Diego' }).waitFor({ timeout: 1200 }); await p.toca('Diego'); await p.fill('[name=grupo]', 'Este'); await p.waitForTimeout(5000); assert.equal(await p.inputValue('[name=grupo]'), 'Este'); s.lento.ms = 0; bien('señal lenta: enseña lo guardado y lo que llega tarde no borra lo escrito');

  // ---------------------------------------------------------------- versión nueva (F4)
  s.srv.version = '9.9'; const mira = () => p.evaluate(() => { const r = Date.now; Date.now = () => r() + 120000 * (window.k = (window.k || 0) + 1); document.dispatchEvent(new Event('visibilitychange')); Date.now = r; });
  await p.evaluate(() => { window.marca = 1; }); await mira(); await p.waitForTimeout(600); assert.equal(await p.evaluate(() => window.marca), 1); bien('versión nueva: no recarga con un formulario a medias');
  await p.boton('Guardar'); await p.titulo('Furgonetas'); await mira(); await p.waitForFunction(() => !window.marca); s.srv.version = ''; await p.titulo('Furgonetas'); bien('versión nueva: se pone sola cuando no hay nada a medias');
  await p.goBack(); await p.titulo('Tarimas Ejemplo');

  // ---------------------------------------------------------------- accesos
  await p.toca('Quién puede entrar'); await p.boton('Dar acceso a alguien'); await p.fill('[name=nombre]', 'Eva Prueba'); await p.fill('[name=email]', 'eva@prueba.test'); await p.foto('dar-acceso'); await p.boton('Dar acceso'); await p.titulo('Quién puede entrar'); await p.locator('.fila', { hasText: 'Eva' }).waitFor();
  await p.boton('Dar acceso a alguien'); await p.locator('.opciones label', { hasText: 'Conductor' }).click(); assert(await p.locator('[name=nombre]').isHidden()); await p.fill('[name=email]', 'carla@prueba.test'); await p.boton('Dar acceso'); await p.locator('.error', { hasText: 'Elija qué conductor es' }).waitFor(); await p.selectOption('[name=conductor_id]', { label: 'Carla Ejemplo' }); await p.boton('Dar acceso'); await p.locator('.fila', { hasText: 'carla@prueba.test' }).waitFor(); await p.foto('accesos');
  assert.deepEqual(s.correos.slice(1).map((c) => c.para), ['eva@prueba.test', 'carla@prueba.test']); assert(s.correos[2].a.endsWith('/?e=tarimas-ejemplo')); bien('accesos dados y correos mandados al enlace de la empresa');
  assert(await p.locator('.fila', { hasText: 'ana@prueba.test' }).isDisabled()); bien('la dueña no se quita el acceso a sí misma'); await p.goBack();

  // ---------------------------------------------------------------- logo (bases v24)
  await p.toca('Nombre, color y logo'); await p.setInputFiles('#logo-archivo', { name: 'x.txt', mimeType: 'text/plain', buffer: Buffer.from('hola') }); await p.getByText('Esa imagen no vale').waitFor(); bien('un archivo que no es imagen no vale');
  await p.setInputFiles('#logo-archivo', { name: 'logo.png', mimeType: 'image/png', buffer: PNG }); await p.locator('.logo-caja img').waitFor(); await p.fill('[name=nombre]', 'Tarimas Sur'); await p.locator('.colores label').nth(3).click(); await p.foto('aspecto'); await p.boton('Guardar'); await p.titulo('Tarimas Sur');
  const logo = await s.sql(`select marca->>'logo' from rutas.ajustes_rutas`); assert(/logos-rutas\/\d+\/[0-9a-f]{24}\.png$/.test(logo)); bien('nombre, color y logo guardados'); 
  const pub = await s.sql(`set role anon; select public.marca_publica_rutas('tarimas-ejemplo')`); assert(/logos-rutas/.test(pub)); await p.foto('inicio'); bien('el logo sale en la entrada pública');
  await otro.goto(s.url + '/?e=tarimas-ejemplo'); await otro.titulo('Tarimas Sur'); await otro.locator('.avatar img').waitFor(); await otro.foto('entrar-con-logo'); bien('la entrada enseña el logo antes de entrar');
  await p.toca('Nombre, color y logo'); await p.boton('Quitar el logo'); await p.boton('Guardar'); await p.titulo('Tarimas Sur'); assert.equal(await s.sql(`select marca ? 'logo' from rutas.ajustes_rutas`), 'f'); bien('quitar el logo');

  // La función que sube logos, por dentro.
  await s.sql(`select privado.alta_empresa_rutas('Otra','otra','berta@prueba.test','Berta')`);
  const id = (e) => s.sql(`select auth_id from comun.usuarios where email='${e}'`), neg = (x) => s.sql(`select id from comun.negocios where slug='${x}'`);
  const sube = async (e, cuerpo, cab) => { const r = await s.atender(new Request('http://x/', { method: 'POST', headers: { ...(e ? { authorization: 'Bearer ' + s.sesion(await id(e), e).access_token } : {}), ...cab }, body: cuerpo })); return (await r.json()).codigo || 'subido'; };
  const grande = Buffer.concat([PNG, Buffer.alloc(2 * 1024 * 1024)]);
  assert.equal(await sube(null, PNG), 'SESION_CADUCADA'); assert.equal(await sube('eva@prueba.test', PNG), 'SIN_PERMISO'); assert.equal(await sube('ana@prueba.test', PNG, { 'x-negocio': await neg('otra') }), 'SIN_PERMISO'); assert.equal(await sube('plataforma@prueba.test', PNG), 'SIN_PERMISO'); assert.equal(await sube('plataforma@prueba.test', PNG, { 'x-negocio': await neg('otra') }), 'subido'); assert.equal(await sube('ana@prueba.test', grande), 'ARCHIVO_GRANDE'); assert.equal(await sube('ana@prueba.test', '<svg xmlns="http://www.w3.org/2000/svg"></svg>'), 'ARCHIVO_NO_VALIDO'); bien('subir logos: solo el dueño en lo suyo o la plataforma; ni grande ni falso');

  // ---------------------------------------------------------------- encargada, conductora y salir
  const e = await movil(); await e.goto(abrirCorreo(s.correos[1])); await e.fill('[name=clave]', 'contraseña-eva'); await e.boton('Guardar y entrar'); await e.getByText('Hola, Eva').waitFor(); assert.equal(await e.locator('.fila').count(), 1); await e.foto('encargada'); bien('la encargada solo ve los sitios');
  const c = await movil(); await c.goto(abrirCorreo(s.correos[2])); await c.fill('[name=clave]', 'contraseña-carla'); await c.boton('Guardar y entrar'); await c.getByText('Hola, Carla').waitFor(); assert.equal(await c.locator('.fila').count(), 0); await c.foto('conductora'); bien('la conductora no ve ajustes');
  await p.toca('Quién puede entrar'); await p.toca('Eva'); await p.boton('Quitar el acceso'); await p.locator('#velo').getByRole('button', { name: 'Quitar el acceso' }).click(); await p.locator('h2', { hasText: 'De baja' }).waitFor(); await e.reload(); await e.getByText('Esta cuenta está desactivada').waitFor(); assert.equal(await e.evaluate(() => Object.keys(localStorage).filter((k) => /yo|datos/.test(k)).length), 0); bien('sin acceso: fuera en cuanto abre, y sin datos en su móvil'); await p.goBack();
  await p.boton('Salir de mi cuenta'); await p.boton('Salir'); await p.getByText('Entre con su correo').waitFor(); assert.equal(await p.evaluate(() => Object.keys(localStorage).filter((k) => /yo|datos|equipo|sesion/.test(k)).length), 0); await p.reload(); await p.getByText('Entre con su correo').waitFor(); bien('salir borra lo guardado en el móvil');
  await p.fill('[name=email]', 'plataforma@prueba.test'); await p.fill('[name=clave]', 'clave-larga'); await p.boton('Entrar'); await p.getByText('Esa cuenta es de otra aplicación').waitFor(); bien('la cuenta de otro producto no entra');
  // Sesión caducada
  await p.fill('[name=email]', 'ana@prueba.test'); await p.fill('[name=clave]', 'contraseña-de-ana'); await p.boton('Entrar'); await p.getByText('Hola, Ana').waitFor();
  await p.evaluate(() => { const x = JSON.parse(localStorage['rutas-sesion']); x.expires_at = 1; x.refresh_token = '00000000-0000-0000-0000-000000000000'; localStorage['rutas-sesion'] = JSON.stringify(x); }); await p.reload(); await p.getByText('ha caducado').waitFor(); bien('sesión caducada: lo dice y pide entrar');
  for (const x of [pl, p, otro, e, c]) assert.deepEqual(x.fallos, []); assert.equal(await cuenta('errores_rutas'), '0'); bien('ningún error por dentro');
  console.log(`TODO BIEN: ${n} comprobaciones de la app`); await nav.close(); s.cerrar();
})().catch((e) => { console.error('FALLA:', e); process.exit(1); });
