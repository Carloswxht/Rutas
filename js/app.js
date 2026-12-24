/* Rutas · la app: entrar, contraseña y ajustes de la empresa (fase 1, paso 2). */
(function () {
  'use strict';
  var VERSION = document.documentElement.dataset.version;
  var B = window.RutasBase, U = window.RutasUI, h = U.h, $ = U.$;
  var vista = $('vista'), yo = null, datos = null, equipo = null, sinConexion = false;
  var COLORES = [['#1d5fbf', 'Azul'], ['#b8500b', 'Naranja'], ['#7a2e8e', 'Morado'], ['#0b6e63', 'Verde azulado'], ['#a3271b', 'Rojo'], ['#1e7b4f', 'Verde'],
    ['#8a5a00', 'Mostaza'], ['#b0236b', 'Rosa'], ['#3d4a5c', 'Gris azulado'], ['#17201f', 'Negro']];
  var DE_EMPRESA = [['#163a40', 'Verde azulado'], ['#1f4e99', 'Azul'], ['#0e3a5f', 'Azul marino'], ['#1e7b4f', 'Verde'], ['#8a1c2b', 'Granate'], ['#7a4a1e', 'Marrón'], ['#4b3b8f', 'Morado'], ['#3d4a5c', 'Pizarra'], ['#15171a', 'Negro']];
  var TIPOS = { obra: 'Obra o cliente', almacen: 'Almacén', proveedor: 'Proveedor' };

  // ---------- lo guardado en el móvil ----------
  function guardar(k, v) { try { if (v == null) localStorage.removeItem(k); else localStorage.setItem(k, JSON.stringify(v)); } catch (e) { /* sin sitio */ } }
  function sacar(k) { try { return JSON.parse(localStorage.getItem(k) || 'null'); } catch (e) { return null; } }
  var q = new URLSearchParams(location.search), limpio = function (s) { s = String(s || '').trim().toLowerCase(); return /^[a-z0-9][a-z0-9-]{1,39}$/.test(s) ? s : null; };
  var SLUG = limpio(q.get('e')) || limpio(sacar('rutas-enlace'));
  if (SLUG) guardar('rutas-enlace', SLUG);
  function enlace(slug) { return location.origin + location.pathname.replace(/index\.html$/, '') + (slug ? '?e=' + slug : ''); }
  function olvidar() {
    yo = datos = equipo = null;
    try { Object.keys(localStorage).forEach(function (k) { if (/^rutas-(yo|datos|equipo|borrador)/.test(k)) localStorage.removeItem(k); }); } catch (e) { /* nada */ }
  }
  function puede(p) { return !!yo && yo.permisos.indexOf(p) >= 0; }

  // ---------- aspecto de la empresa ----------
  function vestir(marca) {
    marca = marca || {};
    var c = U.legible(marca.color) ? marca.color : U.COLOR, nombre = marca.nombre || 'Rutas';
    document.documentElement.style.setProperty('--marca', c);
    document.querySelector('meta[name="theme-color"]').content = c;
    document.title = nombre; document.querySelector('meta[name="apple-mobile-web-app-title"]').content = nombre;
    var slug = (yo && yo.empresa.slug) || SLUG;
    if (slug && marca.nombre) document.querySelector('link[rel="manifest"]').href = B.url + '/rest/v1/rpc/manifiesto_rutas?p_slug=' + encodeURIComponent(slug) + '&apikey=' + B.clave;
    if (/^https:/.test(marca.logo || '')) document.querySelector('link[rel="apple-touch-icon"]').href = marca.logo;
  }
  function marcaDe() { return (yo && yo.marca) || sacar('rutas-marca') || {}; }

  // ---------- estructura de una pantalla ----------
  function pantalla(titulo, sub, cuerpo, atras) {
    vista.textContent = '';
    vista.appendChild(h('header', { clase: 'cab' },
      atras ? h('button', { type: 'button', clase: 'atras', 'aria-label': 'Volver', onclick: function () { history.back(); } }, U.icono('atras')) : U.avatar(marcaDe()),
      h('div', null, h('h1', { texto: titulo }), sub ? h('p', { texto: sub }) : null)));
    vista.appendChild(h('main', null, sinConexion && yo ? h('p', { clase: 'sinred', role: 'status', texto: 'Sin conexión. Esto es lo último guardado en este móvil.' }) : null, cuerpo));
  }
  function cargando() { pantalla(marcaDe().nombre || 'Rutas', '', h('p', { clase: 'cargando', texto: 'Cargando…' })); }
  function fila(ico, titulo, sub, alTocar, clase) {
    return h('button', { type: 'button', clase: 'fila ' + (clase || ''), onclick: alTocar }, ico, h('span', null, h('b', { texto: titulo }), sub ? h('small', { texto: sub }) : null), U.icono('ir', 22));
  }
  function numero(v) { return h('span', { clase: 'num', style: 'background:' + v.color, texto: v.numero }); }
  function redondo(i) { return h('span', { clase: 'redondo' }, U.icono(i)); }

  // ---------- entrar ----------
  function entrar(nota) {
    var clave = U.clave(), correo = U.correo(sacar('rutas-correo') || '');
    var f = U.formulario({ suelto: true, boton: 'Entrar', campos: [U.campo('Correo', correo), U.campo('Contraseña', clave.nodo)], guardar: async function (v) {
      var c = B.limpiarCorreo(v.email);
      if (!c || !clave.input.value) throw new Error('FALTAN_DATOS');
      var r = await B.cliente.auth.signInWithPassword({ email: c, password: clave.input.value });
      if (r.error) throw r.error;
      guardar('rutas-correo', c); f.hecho(); await arrancar(true);
    } });
    var olvido = h('button', { type: 'button', clase: 'enlace', texto: 'He olvidado mi contraseña', onclick: async function () {
      var c = B.limpiarCorreo(correo.value);
      if (!c) { f.fallo('Escriba primero su correo arriba.'); correo.focus(); return; }
      olvido.disabled = true; f.fallo('');
      try { await B.correoClave(c, enlace(SLUG)); U.avisar('Si ese correo tiene cuenta, le llegará un mensaje para poner una contraseña nueva.'); } catch (e) { f.fallo(B.mensaje(e)); }
      olvido.disabled = false;
    } });
    vista.textContent = '';
    var m = marcaDe();
    vista.appendChild(h('main', { clase: 'entrar' }, U.avatar(m, 'grande'), h('h1', { texto: m.nombre || 'Rutas' }), h('p', { clase: 'sub', texto: 'Entre con su correo y su contraseña.' }),
      nota ? h('p', { clase: 'nota', role: 'status', texto: nota }) : null, f, olvido, pie()));
  }
  function pie() { return h('p', { clase: 'pie' }, 'Rutas, de ', h('span', { clase: 'mono', 'aria-label': 'autonomIA Lab', texto: '[autonomIA Lab]' }), ' · v' + VERSION); }

  // El correo de «contraseña nueva» vuelve aquí con ?token_hash=…&type=recovery
  async function enlaceDeCorreo() {
    if (!q.get('token_hash')) return false;
    cargando();
    var r;
    try { r = await B.cliente.auth.verifyOtp({ token_hash: q.get('token_hash'), type: q.get('type') || 'recovery' }); } catch (e) { r = { error: e }; }
    if (r.error && B.sinRed(r.error)) { pantalla('Sin conexión', '', h('div', null, h('p', { texto: B.mensaje(r.error) }), h('button', { type: 'button', clase: 'boton', texto: 'Probar otra vez', onclick: function () { location.reload(); } }))); return true; }
    history.replaceState(U.donde(), '', enlace(SLUG));
    if (r.error) { entrar('Ese enlace ha caducado o ya se usó. Pida otro con «He olvidado mi contraseña».'); return true; }
    olvidar();
    var clave = U.clave(true);
    var f = U.formulario({ suelto: true, boton: 'Guardar y entrar', campos: [U.campo('Contraseña nueva', clave.nodo, 'Al menos 8 letras o números.')], guardar: async function () {
      if (clave.input.value.length < 8) throw new Error('corta');
      var u = await B.cliente.auth.updateUser({ password: clave.input.value }); if (u.error) throw u.error;
      U.avisar('Contraseña guardada.'); await arrancar(true);
    }, mensaje: function (e) { return e.message === 'corta' ? 'La contraseña debe tener al menos 8 letras o números.' : B.mensaje(e); } });
    pantalla('Su contraseña', 'Póngala una vez y ya podrá entrar.', f);
    return true;
  }

  // ---------- datos ----------
  // Se enseña enseguida lo último guardado y se pone al día por detrás. Nunca se inventa nada mientras llega (fallo F1).
  async function traer() {
    if (puede('ver_viajes') || puede('programar')) { datos = await B.llamar('datos_rutas', { p_fecha: null }); guardar('rutas-datos', datos); }
    if (puede('gestionar')) { equipo = await B.llamar('equipo_rutas'); guardar('rutas-equipo', equipo); }
    sinConexion = false;
  }
  async function salir(nota) { try { await B.cliente.auth.signOut({ scope: 'local' }); } catch (e) { /* sin red también se sale */ } olvidar(); U.raiz('inicio'); entrar(nota); }

  async function arrancar(nuevo) {
    var guardado = sacar('rutas-yo'), foto = function () { return JSON.stringify([yo, datos && Object.assign({}, datos, { ahora: 0 }), equipo, sinConexion]); }, antes;
    if (!B.haySesionGuardada()) { olvidar(); return entrar(); }
    if (guardado && !nuevo) { yo = guardado; datos = sacar('rutas-datos'); equipo = sacar('rutas-equipo'); vestir(yo.marca); antes = foto(); U.mostrar(); } else cargando();
    try {
      var s = await B.cliente.auth.getSession();
      if (s.error) throw s.error;
      if (!s.data.session) { olvidar(); return entrar('Su sesión ha caducado. Vuelva a entrar.'); }
      var y = await B.llamar('yo_rutas');
      if (!y) return salir('Esta cuenta no puede entrar ahora. Hable con su empresa.');
      if (y.otra_cuenta) return salir('Esa cuenta es de otra aplicación. Use la de Rutas.');
      if (!y.activo) return salir(B.mensaje('CUENTA_DESACTIVADA'));
      if (guardado && guardado.email !== y.email) { olvidar(); }
      yo = y; guardar('rutas-yo', y); guardar('rutas-marca', y.marca); SLUG = y.empresa.slug; guardar('rutas-enlace', SLUG); vestir(y.marca);
      await traer();
    } catch (e) {
      if (/SESION_CADUCADA|CUENTA_DESACTIVADA|SIN_ROL/.test(e.message) || (e.status && e.status < 500 && /AuthApiError/.test(e.name || ''))) return salir(B.mensaje(/refresh/i.test(e.message) ? 'SESION_CADUCADA' : e));
      sinConexion = true;
      if (!yo) { pantalla('Sin conexión', '', h('div', null, h('p', { texto: B.mensaje(e) }), h('button', { type: 'button', clase: 'boton', texto: 'Probar otra vez', onclick: function () { arrancar(true); } }))); return; }
    }
    if (!U.ocupado() && foto() !== antes) U.mostrar();   // si no ha cambiado nada, la pantalla no se mueve
  }
  // Tras guardar: datos nuevos y a la pantalla anterior.
  async function guardado(f, texto) { f.hecho(); U.avisar(texto); try { await traer(); } catch (e) { sinConexion = B.sinRed(e); } U.volver(); }

  // ---------- inicio ----------
  function activos(l) { return (l || []).filter(function (x) { return x.activo; }); }
  function cuantos(n, uno, varios) { return n === 0 ? 'Ninguno todavía' : n + ' ' + (n === 1 ? uno : varios); }
  function inicio() {
    var filas = [];
    if (puede('gestionar') || puede('programar')) {
      if (!datos) return cargando();
      if (puede('gestionar')) {
        filas.push(fila(redondo('furgoneta'), 'Furgonetas', activos(datos.vehiculos).length ? cuantos(activos(datos.vehiculos).length, 'furgoneta', 'furgonetas') : 'Ninguna todavía', function () { U.ir('furgonetas'); }));
        filas.push(fila(redondo('persona'), 'Conductores', cuantos(activos(datos.conductores).length, 'conductor', 'conductores'), function () { U.ir('conductores'); }));
      }
      filas.push(fila(redondo('sitio'), 'Sitios', activos(datos.sitios).length ? cuantos(activos(datos.sitios).length, 'sitio', 'sitios') : 'Almacén, obras y proveedores', function () { U.ir('sitios'); }));
      if (puede('gestionar')) filas.push(fila(redondo('llave'), 'Quién puede entrar', equipo ? cuantos(equipo.miembros.filter(function (m) { return m.activo; }).length, 'persona', 'personas') : '', function () { U.ir('accesos'); }));
      if (yo.es_dueno) filas.push(fila(redondo('imagen'), 'Nombre, color y logo', 'Cómo se ve su app', function () { U.ir('aspecto'); }));
    }
    pantalla(yo.marca.nombre, 'Hola, ' + yo.nombre.split(' ')[0], h('div', null,
      filas.length ? h('div', { clase: 'filas' }, filas) : null,
      h('p', { clase: 'nota', texto: filas.length ? 'Deje esto preparado. Programar los viajes y verlos en el mapa llega en las próximas versiones.' : 'Su cuenta ya funciona. Aquí verá sus paradas en la próxima versión.' }),
      h('button', { type: 'button', clase: 'enlace', texto: 'Salir de mi cuenta', onclick: function () { U.preguntar('¿Salir de su cuenta?', 'Para volver necesitará su correo y su contraseña.', 'Salir', 'Quedarme', function () { salir(); }); } }), pie()));
  }

  // ---------- listas ----------
  function sinTildes(t) { return String(t || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase(); }
  function listado(op) {
    var caja = h('div', { clase: 'filas' }), bajas = h('div', { clase: 'filas' }), rotulo = h('h2', { texto: 'De baja' }), nada = h('p', { clase: 'vacio' });
    var buscar = U.entrada('buscar', '', { type: 'search', placeholder: 'Buscar', 'aria-label': 'Buscar' });
    function pinta() {
      var t = sinTildes(buscar.value.trim()), l = op.lista.filter(function (x) { return !t || sinTildes(op.texto(x)).indexOf(t) >= 0; });
      caja.textContent = bajas.textContent = '';
      l.forEach(function (x) { (x.activo ? caja : bajas).appendChild(op.fila(x)); });
      rotulo.hidden = !bajas.firstChild; nada.hidden = !!l.length; nada.textContent = op.lista.length ? 'No hay nada con ese nombre.' : op.vacio;
    }
    buscar.addEventListener('input', pinta); pinta();
    pantalla(op.titulo, op.sub, h('div', null, h('button', { type: 'button', clase: 'boton', onclick: op.nuevo }, U.icono('mas'), op.boton),
      op.lista.length > 8 ? h('div', { clase: 'campo' }, buscar) : null, caja, nada, rotulo, bajas), true);
  }
  function buscar(l, id) { return (l || []).filter(function (x) { return String(x.id) === String(id); })[0]; }
  function conductor(id) { return buscar(datos.conductores, id); }
  function furgonetas() {
    listado({ titulo: 'Furgonetas', lista: datos.vehiculos, boton: 'Añadir furgoneta', vacio: 'Añada la primera furgoneta.', nuevo: function () { U.ir('furgoneta'); },
      texto: function (v) { return v.numero + ' ' + (v.grupo || '') + ' ' + (v.matricula || '') + ' ' + ((conductor(v.conductor_id) || {}).nombre || ''); },
      fila: function (v) { return fila(numero(v), (conductor(v.conductor_id) || {}).nombre || 'Sin conductor', [v.grupo, v.matricula].filter(Boolean).join(' · '), function () { U.ir('furgoneta', { id: v.id }); }); } });
  }
  function conductores() {
    listado({ titulo: 'Conductores', lista: datos.conductores, boton: 'Añadir conductor', vacio: 'Añada el primer conductor.', nuevo: function () { U.ir('conductor'); }, texto: function (c) { return c.nombre; },
      fila: function (c) { var v = datos.vehiculos.filter(function (x) { return x.conductor_id === c.id; })[0];
        return fila(v ? numero(v) : redondo('persona'), c.nombre, v ? 'Lleva la ' + v.numero : 'Sin furgoneta', function () { U.ir('conductor', { id: c.id }); }); } });
  }
  function sitios() {
    listado({ titulo: 'Sitios', lista: datos.sitios, boton: 'Añadir sitio', vacio: 'Empiece por su almacén y añada después sus obras.', nuevo: function () { U.ir('sitio'); }, texto: function (s) { return s.nombre + ' ' + (s.direccion || ''); },
      fila: function (s) { return fila(redondo('sitio'), s.nombre, TIPOS[s.tipo] + (s.direccion ? ' · ' + s.direccion : ''), function () { U.ir('sitio', { id: s.id }); }); } });
  }
  function accesos() {
    if (!equipo) return cargando();
    listado({ titulo: 'Quién puede entrar', lista: equipo.miembros, boton: 'Dar acceso a alguien', vacio: '', nuevo: function () { U.ir('acceso'); }, texto: function (m) { return m.nombre + ' ' + m.email; },
      fila: function (m) { var r = buscar(equipo.roles, m.rol_id), fijo = m.es_dueno || m.yo;
        var x = fila(redondo('persona'), m.nombre, (m.es_dueno ? 'Dueño' : r ? r.nombre : 'Sin papel') + ' · ' + m.email, function () { U.ir('acceso', { id: m.id }); });
        if (fijo) { x.disabled = true; x.lastChild.remove(); } return x; } });
  }

  // ---------- fichas ----------
  // Baja y vuelta: usa la misma función de guardar, con lo que ya estaba guardado.
  function botonBaja(x, que, funcion, base) {
    if (!x) return null;
    return h('button', { type: 'button', clase: 'boton ' + (x.activo ? 'peligro' : 'sec'), texto: x.activo ? 'Dar de baja' : 'Volver a dar de alta', onclick: function () {
      U.preguntar(x.activo ? '¿Dar de baja ' + que + '?' : '¿Volver a dar de alta ' + que + '?', x.activo ? 'Deja de salir para elegir. No se borra nada y puede volver a darlo de alta.' : '', x.activo ? 'Dar de baja' : 'Dar de alta', 'No, dejarlo', async function () {
        try { await B.llamar(funcion, { p: Object.assign({}, base, { activo: !x.activo }) }); await guardado(document.querySelector('form'), x.activo ? 'Dado de baja.' : 'Dado de alta otra vez.'); }
        catch (e) { document.querySelector('form').fallo(B.mensaje(e)); }
      }, x.activo);
    } });
  }
  function ficha(titulo, f, extra) { pantalla(titulo, '', h('div', null, f, extra), true); }

  function furgoneta(id) {
    var v = id && buscar(datos.vehiculos, id), act = activos(datos.vehiculos);
    if (id && !v) return U.volver();
    var n = act.reduce(function (m, x) { return Math.max(m, x.numero); }, 0) + 1;
    var libre = COLORES.filter(function (c) { return !act.some(function (x) { return x.color === c[0]; }); })[0] || COLORES[(n - 1) % COLORES.length];
    var cond = activos(datos.conductores).filter(function (c) { return !act.some(function (x) { return x.conductor_id === c.id && (!v || x.id !== v.id); }); });
    var f = U.formulario({ borrador: 'furgoneta-' + (id || 'nueva'), boton: 'Guardar', campos: [
      U.campo('Número', U.entrada('numero', v ? v.numero : n, { inputmode: 'numeric', maxlength: 4 }), 'El que verán todos en el mapa.'),
      U.colores('Color', COLORES, v ? v.color : libre[0]),
      U.campo('Quién la lleva', U.lista('conductor_id', [['', 'Nadie por ahora']].concat(cond.map(function (c) { return [c.id, c.nombre]; })), v && v.conductor_id)),
      U.campo('Grupo (opcional)', U.entrada('grupo', v && v.grupo, { maxlength: 40 }), 'Por ejemplo, la zona: Norte, Sur…'),
      U.campo('Matrícula (opcional)', U.entrada('matricula', v && v.matricula, { maxlength: 15, autocapitalize: 'characters' }))],
      guardar: async function (x) { if (!/^\d{1,4}$/.test(x.numero)) throw new Error('num'); await B.llamar('guardar_vehiculo_rutas', { p: Object.assign(x, { id: id || null, activo: v ? v.activo : true }) }); await guardado(f, 'Furgoneta guardada.'); },
      mensaje: function (e) { return e.message === 'num' ? 'Escriba el número de la furgoneta, del 1 al 9999.' : B.mensaje(e); } });
    ficha(v ? 'Furgoneta ' + v.numero : 'Furgoneta nueva', f, botonBaja(v, 'la furgoneta ' + (v && v.numero), 'guardar_vehiculo_rutas', v));
  }
  function fichaConductor(id) {
    var c = id && conductor(id); if (id && !c) return U.volver();
    var f = U.formulario({ borrador: 'conductor-' + (id || 'nuevo'), boton: 'Guardar', campos: [
      U.campo('Nombre', U.entrada('nombre', c && c.nombre, { maxlength: 60, autocapitalize: 'words' })),
      U.campo('Teléfono (opcional)', U.entrada('telefono', c && c.telefono, { inputmode: 'tel', maxlength: 20 }), 'Para que el encargado pueda llamarle.')],
      guardar: async function (x) { await B.llamar('guardar_conductor_rutas', { p: Object.assign(x, { id: id || null, activo: c ? c.activo : true }) }); await guardado(f, 'Conductor guardado.'); } });
    ficha(c ? c.nombre : 'Conductor nuevo', f, botonBaja(c, 'a ' + (c && c.nombre), 'guardar_conductor_rutas', c));
  }
  function sitio(id) {
    var s = id && buscar(datos.sitios, id); if (id && !s) return U.volver();
    var f = U.formulario({ borrador: 'sitio-' + (id || 'nuevo'), boton: 'Guardar', campos: [
      U.opciones('tipo', 'Qué es', Object.keys(TIPOS).map(function (k) { return [k, TIPOS[k]]; }), s ? s.tipo : datos.sitios.some(function (x) { return x.tipo === 'almacen'; }) ? 'obra' : 'almacen'),
      U.campo('Nombre', U.entrada('nombre', s && s.nombre, { maxlength: 80 }), 'Como lo llaman ustedes.'),
      U.campo('Dirección', U.entrada('direccion', s && s.direccion, { maxlength: 200, autocapitalize: 'words' }), 'Calle, número y pueblo o ciudad.')],
      guardar: async function (x) {
        // Si cambia la dirección, el punto del mapa ya no vale.
        var igual = s && (s.direccion || '') === x.direccion;
        await B.llamar('guardar_sitio_rutas', { p: Object.assign(x, { id: id || null, activo: s ? s.activo : true, lat: igual ? s.lat : null, lng: igual ? s.lng : null }) }); await guardado(f, 'Sitio guardado.'); } });
    ficha(s ? s.nombre : 'Sitio nuevo', f, botonBaja(s, '«' + (s && s.nombre) + '»', 'guardar_sitio_rutas', s));
  }
  function acceso(id) {
    if (!equipo) return cargando();
    var m = id && buscar(equipo.miembros, id); if (id && (!m || m.es_dueno || m.yo)) return U.volver();
    var con = activos(datos.conductores).filter(function (c) { return !equipo.miembros.some(function (x) { return x.activo && x.conductor_id === c.id && (!m || x.id !== m.id); }); });
    var AYUDA = { Encargado: 'Programa los viajes y ve todas las furgonetas.', Conductor: 'Solo ve sus paradas.' };
    var cual = U.campo('Qué conductor es', U.lista('conductor_id', [['', con.length ? 'Elija uno' : 'Añada antes al conductor']].concat(con.map(function (c) { return [c.id, c.nombre]; })), m && m.conductor_id));
    var nombre = m ? null : U.campo('Nombre', U.entrada('nombre', '', { maxlength: 60, autocapitalize: 'words' }));
    function esConductor(x) { var r = buscar(equipo.roles, x.rol_id); return !!r && r.permisos.indexOf('mis_paradas') >= 0; }
    var f = U.formulario({ borrador: 'acceso-' + (id || 'nuevo'), boton: m ? 'Guardar' : 'Dar acceso', campos: [
      U.opciones('rol_id', 'Qué hace', equipo.roles.map(function (r) { return [r.id, r.nombre, AYUDA[r.nombre]]; }), m ? m.rol_id : (equipo.roles[0] || {}).id), cual, nombre,
      m ? null : U.campo('Correo', U.correo(''), 'Le llegará un mensaje para poner su contraseña. Un correo que no use en otra app de autonomIA Lab.')],
      guardar: async function (x) {
        if (!esConductor(x)) x.conductor_id = null;
        if (m) { await B.llamar('guardar_miembro_rutas', { p: { id: m.id, rol_id: x.rol_id, conductor_id: x.conductor_id } }); return guardado(f, 'Guardado.'); }
        if (esConductor(x)) delete x.nombre;
        var r = await B.llamar('dar_acceso_rutas', { p: x }), t = 'Acceso dado. Le hemos mandado un correo a ' + r.email + '.';
        try { await B.correoClave(r.email, enlace(yo.empresa.slug)); } catch (e) { t = 'Acceso dado, pero el correo no salió. Mándelo otra vez desde su ficha.'; }
        await guardado(f, t);
      } });
    function ajusta() { var c = esConductor(U.leer(f)); cual.hidden = !c; if (nombre) nombre.hidden = c; }
    f.addEventListener('change', ajusta); ajusta();
    ficha(m ? m.nombre : 'Dar acceso', f, m ? h('div', null,
      m.activo ? h('button', { type: 'button', clase: 'boton sec', texto: 'Mandar el correo de la contraseña', onclick: async function (ev) {
        var b = ev.currentTarget; b.disabled = true; try { await B.correoClave(m.email, enlace(yo.empresa.slug)); U.avisar('Correo mandado a ' + m.email + '.'); } catch (e) { f.fallo(B.mensaje(e)); } b.disabled = false; } }) : null,
      h('button', { type: 'button', clase: 'boton ' + (m.activo ? 'peligro' : 'sec'), texto: m.activo ? 'Quitar el acceso' : 'Volver a dar acceso', onclick: function () {
        U.preguntar(m.activo ? '¿Quitar el acceso a ' + m.nombre + '?' : '¿Volver a dar acceso a ' + m.nombre + '?', m.activo ? 'No podrá entrar. No se borra nada.' : '', m.activo ? 'Quitar el acceso' : 'Dar acceso', 'No, dejarlo', async function () {
          try { await B.llamar('guardar_miembro_rutas', { p: { id: m.id, activo: !m.activo } }); await guardado(f, m.activo ? 'Ya no puede entrar.' : 'Ya puede entrar.'); } catch (e) { f.fallo(B.mensaje(e)); }
        }, m.activo); } })) : null);
  }
  function aspecto() {
    var m = yo.marca, logo;
    function ahora() { var x = f ? U.leer(f) : {}; return { nombre: x.nombre || yo.empresa.nombre, color: x.color || m.color, logo: m.logo }; }
    var f = null, cajaLogo = h('div');
    f = U.formulario({ borrador: 'aspecto', boton: 'Guardar', campos: [cajaLogo,
      U.campo('Nombre en la app', U.entrada('nombre', m.nombre, { maxlength: 40 })), U.colores('Color', DE_EMPRESA, m.color)],
      guardar: async function (x) {
        var url = await logo.listo();
        yo.marca = await B.llamar('guardar_marca_rutas', { p: { nombre: x.nombre, color: x.color, logo: url } });
        guardar('rutas-yo', yo); guardar('rutas-marca', yo.marca); vestir(yo.marca); await guardado(f, 'Guardado. Así lo verán todos.');
      } });
    logo = U.elegirLogo(ahora, function () { f.tocado(); }); cajaLogo.appendChild(logo.nodo);
    f.addEventListener('input', logo.pinta);
    ficha('Nombre, color y logo', f);
  }

  // ---------- qué pantalla toca ----------
  var PANTALLAS = { furgonetas: [furgonetas, 'gestionar'], furgoneta: [furgoneta, 'gestionar'], conductores: [conductores, 'gestionar'], conductor: [fichaConductor, 'gestionar'],
    sitios: [sitios, 'programar'], sitio: [sitio, 'programar'], accesos: [accesos, 'gestionar'], acceso: [acceso, 'gestionar'], aspecto: [aspecto, 'gestionar'] };
  U.empezar(function (e) {
    if (!yo) return entrar();
    var p = PANTALLAS[e.r];
    if (!p || !puede(p[1])) return inicio();
    if (!datos) return cargando();
    p[0](e.id);
  });

  // ---------- fallos, versión nueva y sin conexión ----------
  var apuntados = 0;
  function apuntar(m) { if (!yo || apuntados++ > 4) return; B.llamar('apuntar_error_rutas', { p_version: VERSION, p_pantalla: U.donde().r, p_mensaje: String(m).slice(0, 300) }).catch(function () { /* nada */ }); }
  window.addEventListener('error', function (e) { apuntar(e.message); });
  window.addEventListener('unhandledrejection', function (e) { if (!B.sinRed(e.reason)) apuntar(e.reason && e.reason.message || e.reason); });
  // Si hay una versión nueva se pone sola, nunca con algo a medias (fallo F4).
  var mirado = 0;
  async function mirarVersion() {
    if (document.hidden || Date.now() - mirado < 60000) return; mirado = Date.now();
    try {
      var t = await (await fetch('index.html?nv=' + Date.now(), { cache: 'no-store' })).text(), n = (t.match(/data-version="([\d.]+)"/) || [])[1];
      if (n && n !== VERSION && !U.ocupado() && !vista.contains(document.activeElement && document.activeElement.closest('form')) && sessionStorage.getItem('rutas-recargada') !== n) { sessionStorage.setItem('rutas-recargada', n); location.reload(); }
    } catch (e) { /* sin red */ }
  }
  document.addEventListener('visibilitychange', mirarVersion); setInterval(mirarVersion, 300000);
  window.addEventListener('online', function () { if (yo) arrancar(); });
  if ('serviceWorker' in navigator && location.protocol === 'https:') navigator.serviceWorker.register('sw.js').catch(function () { /* nada */ });

  (async function () {
    vestir(marcaDe());
    if (q.get('e') && !B.haySesionGuardada()) {
      cargando();
      try { var m = await B.llamar('marca_publica_rutas', { p_slug: SLUG }); guardar('rutas-marca', m); vestir(m); } catch (e) { /* sin red: la última o la de Rutas */ }
    }
    if (!(await enlaceDeCorreo())) await arrancar();
  })();
})();
