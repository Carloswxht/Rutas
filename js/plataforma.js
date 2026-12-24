/* Rutas · panel de plataforma de autonomIA Lab: empresas clientes (alta, aspecto, enlace, baja).
   Solo entra la cuenta de plataforma: la base lo comprueba en cada función plataforma_*_rutas. */
(function () {
  'use strict';
  var B = window.RutasBase, U = window.RutasUI, h = U.h, vista = U.$('vista'), empresas = null, dentro = false;
  var COLORES = [['#163a40', 'Verde azulado'], ['#1f4e99', 'Azul'], ['#0e3a5f', 'Azul marino'], ['#1e7b4f', 'Verde'], ['#8a1c2b', 'Granate'], ['#7a4a1e', 'Marrón'], ['#4b3b8f', 'Morado'], ['#3d4a5c', 'Pizarra'], ['#15171a', 'Negro']];
  function app(slug) { return location.origin + location.pathname.replace(/plataforma\/(index\.html)?$/, '') + '?e=' + slug; }
  function aqui() { return location.origin + location.pathname; }
  function poner() { vista.textContent = ''; for (var i = 0; i < arguments.length; i++) if (arguments[i]) vista.appendChild(arguments[i]); }
  function volver() { return h('button', { type: 'button', clase: 'enlace', texto: '← Volver', onclick: function () { history.back(); } }); }
  function slugDe(n) { return String(n || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/\./g, '').replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 40).replace(/-+$/, ''); }
  async function copiar(t) { try { await navigator.clipboard.writeText(t); U.avisar('Enlace copiado.'); } catch (e) { window.prompt('Copie el enlace:', t); } }

  function entrar(nota) {
    dentro = false; empresas = null;
    var correo = U.correo(''), clave = U.clave();
    var f = U.formulario({ suelto: true, boton: 'Entrar', campos: [U.campo('Correo de la cuenta de plataforma', correo), U.campo('Contraseña', clave.nodo)], guardar: async function (v) {
      var r = await B.cliente.auth.signInWithPassword({ email: B.limpiarCorreo(v.email), password: clave.input.value }); if (r.error) throw r.error; await arrancar();
    } });
    poner(h('h1', { texto: 'Rutas' }), h('p', { clase: 'suave', texto: 'Alta y gestión de las empresas clientes. Solo con la cuenta de plataforma de autonomIA Lab.' }), nota ? h('p', { clase: 'nota', texto: nota }) : null, f,
      h('button', { type: 'button', clase: 'enlace', texto: 'He olvidado mi contraseña', onclick: async function () {
        if (!correo.value.trim()) return f.fallo('Escriba primero el correo arriba.');
        try { await B.correoClave(correo.value, aqui()); f.fallo(''); U.avisar('Si ese correo tiene cuenta, le llegará un mensaje.'); } catch (e) { f.fallo(B.mensaje(e)); }
      } }));
  }
  async function enlaceDeCorreo() {
    var q = new URLSearchParams(location.search); if (!q.get('token_hash')) return false;
    var r = await B.cliente.auth.verifyOtp({ token_hash: q.get('token_hash'), type: q.get('type') || 'recovery' });
    history.replaceState(U.donde(), '', aqui());
    if (r.error) { entrar('El enlace ha caducado o ya se usó. Pida otro.'); return true; }
    var clave = U.clave(true);
    poner(h('h1', { texto: 'Contraseña nueva' }), U.formulario({ suelto: true, boton: 'Guardar y entrar', campos: [U.campo('Contraseña nueva', clave.nodo, 'Al menos 8 caracteres. Es la misma cuenta en las plataformas de todos los productos.')],
      guardar: async function () { if (clave.input.value.length < 8) throw new Error('password'); var u = await B.cliente.auth.updateUser({ password: clave.input.value }); if (u.error) throw u.error; await arrancar(); } }));
    return true;
  }
  async function salir(nota) { try { await B.cliente.auth.signOut({ scope: 'local' }); } catch (e) { /* nada */ } U.raiz('inicio'); entrar(nota); }
  async function traer() { empresas = await B.llamar('plataforma_empresas_rutas'); }
  async function arrancar() {
    if (!B.haySesionGuardada()) return entrar();
    try {
      var s = await B.cliente.auth.getSession(); if (s.error) throw s.error; if (!s.data.session) return entrar();
      await B.llamar('plataforma_yo_rutas'); await traer(); dentro = true; U.mostrar();
    } catch (e) {
      if (/SIN_PERMISO/.test(e.message)) return salir('Esta cuenta no es la de plataforma de autonomIA Lab.');
      poner(h('p', { clase: 'error', texto: B.mensaje(e) }), h('button', { type: 'button', clase: 'boton sec', texto: 'Reintentar', onclick: arrancar }));
    }
  }

  function inicio() {
    var act = empresas.filter(function (e) { return e.activo; });
    function dato(n, t) { return h('div', { clase: 'dato' }, h('b', { texto: n }), h('span', { texto: t })); }
    poner(h('h1', { texto: 'Empresas' }), h('div', { clase: 'datos' }, dato(act.length, act.length === 1 ? 'activa' : 'activas'), dato(act.reduce(function (s, e) { return s + e.furgonetas; }, 0), 'furgonetas'), dato(act.reduce(function (s, e) { return s + e.cuentas; }, 0), 'cuentas')),
      h('button', { type: 'button', clase: 'boton', texto: 'Dar de alta una empresa', onclick: function () { U.ir('alta'); } }),
      empresas.length ? h('div', null, empresas.map(function (e) {
        return h('button', { type: 'button', clase: 'empresa' + (e.activo ? '' : ' baja'), onclick: function () { U.ir('ficha', { id: e.id }); } }, U.avatar(e.marca),
          h('span', null, h('b', { texto: e.marca.nombre }), h('small', { texto: e.dueno ? e.dueno.nombre + ' · ' + e.dueno.email : 'Sin dueño' }),
            h('small', { texto: e.furgonetas + (e.furgonetas === 1 ? ' furgoneta · ' : ' furgonetas · ') + e.cuentas + (e.cuentas === 1 ? ' cuenta' : ' cuentas') + (e.errores_semana ? ' · ' + e.errores_semana + ' fallos esta semana' : '') })), h('i', { texto: e.activo ? 'Activa' : 'De baja' }));
      })) : h('p', { clase: 'suave', texto: 'Aún no hay empresas. Dé de alta la primera.' }),
      h('button', { type: 'button', clase: 'enlace', texto: 'Salir', onclick: function () { salir(); } }));
  }
  function alta() {
    var nombre = U.entrada('nombre', '', { maxlength: 60 }), slug = U.entrada('slug', '', { maxlength: 40, autocapitalize: 'none', spellcheck: 'false' }), tocado = false;
    nombre.addEventListener('input', function () { if (!tocado) slug.value = slugDe(nombre.value); }); slug.addEventListener('input', function () { tocado = true; });
    var f = U.formulario({ borrador: 'plataforma-alta', boton: 'Dar de alta', campos: [U.campo('Nombre de la empresa', nombre), U.campo('Dirección corta', slug, 'Minúsculas, números y guiones. Va en el enlace de su app y no se puede cambiar después.'),
      U.campo('Nombre del dueño', U.entrada('dueno', '', { maxlength: 60 })), U.campo('Correo del dueño', U.correo(''), 'Le llegará un mensaje para poner su contraseña.'), U.colores('Color', COLORES)],
      guardar: async function (v) {
        var e = await B.llamar('plataforma_alta_empresa_rutas', { p_datos: { nombre: v.nombre, slug: v.slug, email: B.limpiarCorreo(v.email), dueno: v.dueno, marca: { color: v.color } } }), t = 'Empresa dada de alta. Correo mandado a ' + e.dueno.email + '.';
        try { await B.correoClave(e.dueno.email, app(e.slug)); } catch (x) { t = 'Empresa dada de alta, pero el correo no salió. Mándelo desde su ficha.'; }
        f.hecho(); U.avisar(t); await traer(); U.volver();
      } });
    poner(volver(), h('h1', { texto: 'Empresa nueva' }), f);
  }
  function ficha(id) {
    var e = empresas.filter(function (x) { return x.id === id; })[0]; if (!e) return inicio();
    var f = null, logo, caja = h('div'), m = e.marca;
    function ahora() { var v = f ? U.leer(f) : {}; return { nombre: v.app || v.nombre || m.nombre, color: v.color || m.color, logo: m.logo }; }
    f = U.formulario({ borrador: 'plataforma-' + id, boton: 'Guardar', campos: [caja, U.campo('Nombre de la empresa', U.entrada('nombre', e.nombre, { maxlength: 60 })), U.campo('Nombre en la app (opcional)', U.entrada('app', m.nombre === e.nombre ? '' : m.nombre, { maxlength: 40 })),
      U.colores('Color', COLORES, m.color), U.campo('Correo para las respuestas', U.entrada('correo', e.correo, { inputmode: 'email', autocapitalize: 'none' }), 'Si alguien responde a un correo de la app, le llega aquí.')],
      guardar: async function (v) {
        var url = await logo.listo(id);
        await B.llamar('plataforma_guardar_empresa_rutas', { p_id: id, p: { nombre: v.nombre, correo: B.limpiarCorreo(v.correo), marca: { nombre: v.app || null, color: v.color, logo: url } } });
        f.hecho(); U.avisar('Guardado.'); await traer(); U.volver();
      } });
    logo = U.elegirLogo(ahora, function () { f.tocado(); }); caja.appendChild(logo.nodo); f.addEventListener('input', logo.pinta);
    poner(volver(), h('h1', { texto: e.nombre }),
      h('section', null, h('h2', { texto: 'Enlace de la empresa' }), h('p', { clase: 'suave', texto: 'Es el mismo para el dueño, los encargados y los conductores: cada uno ve lo que le toca.' }), h('code', { texto: app(e.slug) }),
        h('button', { type: 'button', clase: 'boton sec', texto: 'Copiar enlace', onclick: function () { copiar(app(e.slug)); } })), f,
      h('section', null, h('h2', { texto: 'Dueño' }), h('p', { clase: 'suave', texto: e.dueno ? e.dueno.nombre + ' · ' + e.dueno.email : 'Sin dueño' }),
        e.dueno ? h('button', { type: 'button', clase: 'boton sec', texto: 'Mandarle el correo de la contraseña', onclick: async function (ev) { var b = ev.currentTarget; b.disabled = true; try { await B.correoClave(e.dueno.email, app(e.slug)); U.avisar('Correo mandado a ' + e.dueno.email + '.'); } catch (x) { U.avisar(B.mensaje(x)); } b.disabled = false; } }) : null,
        h('button', { type: 'button', clase: 'boton ' + (e.activo ? 'peligro' : 'sec'), texto: e.activo ? 'Dar de baja la empresa' : 'Volver a dar de alta', onclick: function () {
          U.preguntar(e.activo ? '¿Dar de baja ' + e.nombre + '?' : '¿Volver a dar de alta ' + e.nombre + '?', e.activo ? 'Nadie de la empresa podrá entrar. No se borra nada y se puede deshacer.' : 'Sus cuentas podrán entrar otra vez.', e.activo ? 'Dar de baja' : 'Dar de alta', 'No, dejarlo', async function () {
            try { await B.llamar('plataforma_estado_empresa_rutas', { p_id: id, p_activo: !e.activo }); await traer(); U.avisar('Hecho.'); U.volver(); } catch (x) { U.avisar(B.mensaje(x)); }
          }, e.activo); } })));
  }
  U.empezar(function (x) { if (!dentro) return; if (x.r === 'alta') alta(); else if (x.r === 'ficha') ficha(x.id); else inicio(); });
  (async function () { if (!(await enlaceDeCorreo())) arrancar(); })();
})();
