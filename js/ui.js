/* Rutas · piezas comunes de la app y de la plataforma: crear elementos, avisos, ventanas, formularios y el botón de atrás.
   Atrás (bases v27): cada pantalla y cada ventana es un paso del historial. Atrás cierra primero la ventana, luego vuelve
   a la pantalla anterior, y con algo a medio escribir pregunta antes de salir. */
(function (raiz) {
  'use strict';
  function $(id) { return document.getElementById(id); }
  function h(etiqueta, attrs) {
    var e = document.createElement(etiqueta);
    attrs = attrs || {};
    Object.keys(attrs).forEach(function (k) {
      var v = attrs[k];
      if (v == null || v === false) return;
      if (k === 'texto') e.textContent = v;
      else if (k === 'clase') e.className = v;
      else if (k.slice(0, 2) === 'on') e.addEventListener(k.slice(2), v);
      else e.setAttribute(k, v === true ? '' : v);
    });
    function poner(x) { if (Array.isArray(x)) x.forEach(poner); else if (x != null && x !== false) e.appendChild(x instanceof Node ? x : document.createTextNode(String(x))); }
    for (var i = 2; i < arguments.length; i++) poner(arguments[i]);
    return e;
  }
  var DIBUJOS = {
    atras: 'M15 5l-7 7 7 7', ir: 'M9 5l7 7-7 7', mas: 'M12 5v14M5 12h14',
    furgoneta: 'M2 6h12v10H2zM14 9h4l4 4v3h-8M6 19a2 2 0 100-4 2 2 0 000 4M18 19a2 2 0 100-4 2 2 0 000 4',
    persona: 'M12 12a4 4 0 100-8 4 4 0 000 8M4 21c0-4.5 3.500-7 8-7s8 2.500 8 7',
    sitio: 'M12 21s7-6.500 7-12a7 7 0 10-14 0c0 5.500 7 12 7 12M12 11.500a2.500 2.500 0 100-5 2.500 2.500 0 000 5',
    llave: 'M8 19a5 5 0 100-10 5 5 0 000 10M11.500 10.500L20 2M16 6l3 3', imagen: 'M4 4h16v16H4zM4 16l5-5 4 4 3-3 4 4M15.500 9.500a1 1 0 100-2 1 1 0 000 2', hecho: 'M5 13l4 4L19 7'
  };
  function icono(nombre, tam) {
    var NS = 'http://www.w3.org/2000/svg', s = document.createElementNS(NS, 'svg'), p = document.createElementNS(NS, 'path');
    s.setAttribute('viewBox', '0 0 24 24'); s.setAttribute('width', tam || 24); s.setAttribute('height', tam || 24); s.setAttribute('aria-hidden', 'true'); s.setAttribute('class', 'ico');
    p.setAttribute('d', DIBUJOS[nombre]); s.appendChild(p); return s;
  }
  function avisar(txt) {
    var a = $('aviso'); a.textContent = txt; a.hidden = false;
    clearTimeout(avisar.t); avisar.t = setTimeout(function () { a.hidden = true; }, 5000);
  }

  // ---------- aspecto ----------
  var COLOR = '#163a40';
  function valido(c) { return /^#[0-9a-f]{6}$/i.test(c || ''); }
  function luz(c) {
    return [1, 3, 5].map(function (i) { var x = parseInt(c.substr(i, 2), 16) / 255; return x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4); })
      .reduce(function (s, x, i) { return s + x * [0.2126, 0.7152, 0.0722][i]; }, 0);
  }
  function legible(c) { return valido(c) && 1.05 / (luz(c) + 0.05) >= 4.5; }
  function avatar(marca, clase) {
    marca = marca || {};
    var letra = (String(marca.nombre || 'Rutas').trim().charAt(0) || 'R').toUpperCase(), color = valido(marca.color) ? marca.color : COLOR;
    var a = h('span', { clase: 'avatar ' + (clase || ''), 'aria-hidden': 'true', style: 'background:' + color + ';color:' + (legible(color) ? '#fff' : '#17201f') });
    if (/^(https:|blob:)/.test(marca.logo || '')) {
      var img = h('img', { alt: '', src: marca.logo });
      img.onerror = function () { a.textContent = letra; a.classList.remove('con-logo'); };
      a.classList.add('con-logo'); a.appendChild(img);
    } else a.textContent = letra;
    return a;
  }

  // ---------- pantallas, ventanas y botón de atrás ----------
  var pintar = null, actual = { r: 'inicio' }, ventana = null, tarea = null, trasCerrar = null;
  function empezar(fn) {
    pintar = fn;
    if (history.state && history.state.r && !history.state.ventana) actual = history.state;
    else if (history.state && history.state.ventana) actual = history.state.de || { r: 'inicio' };   // se recargó con una ventana abierta
    history.replaceState(actual, '');
  }
  function mostrar() { tarea = null; window.scrollTo(0, 0); pintar(actual); }
  function callar() { $('aviso').hidden = true; }      // un aviso viejo no tapa los botones de lo que se abre
  function ir(r, datos) { callar(); actual = Object.assign({ r: r }, datos || {}); history.pushState(actual, ''); mostrar(); }
  function raizA(r) { actual = { r: r }; history.replaceState(actual, ''); mostrar(); }
  function volver() { tarea = null; history.back(); }
  function cerrarVisual() { $('velo').hidden = true; $('hoja').textContent = ''; ventana = null; }
  // Ventana de abajo. Al cerrarla (botón, fuera o atrás) se quita su paso del historial; «luego» se hace después.
  function abrir(titulo, contenido) {
    callar(); var hoja = $('hoja'); hoja.textContent = '';
    hoja.appendChild(h('h2', { id: 'hoja-titulo', texto: titulo })); hoja.appendChild(contenido);
    $('velo').hidden = false; ventana = document.activeElement || true;
    history.pushState({ ventana: true, de: actual }, '');
    var b = hoja.querySelector('button,input,select'); if (b) b.focus();
  }
  function cerrar(luego) { if (!ventana) { if (luego) luego(); return; } trasCerrar = luego || null; history.back(); }
  function preguntar(titulo, texto, si, no, alSi, peligro) {
    abrir(titulo, h('div', null, texto ? h('p', { texto: texto }) : null,
      h('button', { type: 'button', clase: 'boton' + (peligro ? ' peligro' : ''), texto: si, onclick: function () { cerrar(alSi); } }),
      h('button', { type: 'button', clase: 'boton sec', texto: no, onclick: function () { cerrar(); } })));
  }
  function preguntarSalir() {
    preguntar('¿Salir sin guardar?', 'Lo que ha escrito se perderá.', 'Salir sin guardar', 'Seguir escribiendo', function () {
      var t = tarea; if (t) t.descartar(); volver();
    }, true);
  }
  window.addEventListener('popstate', function (e) {
    if (ventana) {
      var foco = ventana; cerrarVisual(); if (foco.focus) foco.focus();
      var f = trasCerrar; trasCerrar = null; if (f) f(); return;
    }
    if (e.state && e.state.ventana) { history.back(); return; }      // «adelante» hacia una ventana ya cerrada
    if (tarea && tarea.sucia()) { history.pushState(actual, ''); preguntarSalir(); return; }
    actual = e.state && e.state.r ? e.state : { r: 'inicio' }; mostrar();
  });
  document.addEventListener('keydown', function (e) { if (e.key === 'Escape' && ventana) cerrar(); });
  document.addEventListener('DOMContentLoaded', function () { $('velo').addEventListener('click', function (e) { if (e.target === $('velo')) cerrar(); }); });
  function ocupado() { return !!ventana || !!(tarea && tarea.sucia()); }

  // ---------- formularios (lo escrito se guarda en el móvil hasta que se guarda o se descarta) ----------
  function campo(etiqueta, control, ayuda) { return h('label', { clase: 'campo' }, h('span', { texto: etiqueta }), control, ayuda ? h('small', { texto: ayuda }) : null); }
  function entrada(nombre, valor, extra) {
    var e = h('input', Object.assign({ name: nombre, type: 'text', autocomplete: 'off' }, extra || {}));
    if (valor != null) e.value = valor; return e;
  }
  function correo(valor) { return entrada('email', valor, { inputmode: 'email', autocapitalize: 'none', spellcheck: 'false', autocomplete: 'username' }); }
  function clave(nueva) {
    var i = entrada('clave', '', { type: 'password', autocomplete: nueva ? 'new-password' : 'current-password' });
    var b = h('button', { type: 'button', clase: 'ver', texto: 'Ver', onclick: function () { var v = i.type === 'password'; i.type = v ? 'text' : 'password'; b.textContent = v ? 'Ocultar' : 'Ver'; } });
    return { input: i, nodo: h('div', { clase: 'con-ver' }, i, b) };
  }
  function lista(nombre, opciones, valor) {
    var s = h('select', { name: nombre }, opciones.map(function (o) { return h('option', { value: o[0], texto: o[1] }); }));
    s.value = valor == null ? '' : String(valor); return s;
  }
  // Un grupo de opciones grandes (radio). cada: [valor, texto, ayuda]
  function opciones(nombre, etiqueta, cada, valor) {
    return h('fieldset', { clase: 'campo opciones' }, h('legend', { texto: etiqueta }), cada.map(function (o) {
      var i = h('input', { type: 'radio', name: nombre, value: o[0] }); i.checked = String(o[0]) === String(valor);
      return h('label', null, i, h('span', null, h('b', { texto: o[1] }), o[2] ? h('small', { texto: o[2] }) : null));
    }));
  }
  function colores(etiqueta, cada, valor) {
    valor = (valido(valor) ? valor : cada[0][0]).toLowerCase();
    var esta = cada.some(function (c) { return c[0] === valor; });
    var todos = esta ? cada : cada.concat([[valor, 'El de ahora']]);
    return h('fieldset', { clase: 'campo colores' }, h('legend', { texto: etiqueta }), h('div', null, todos.map(function (c) {
      var i = h('input', { type: 'radio', name: 'color', value: c[0], 'aria-label': c[1] }); i.checked = c[0] === valor;
      return h('label', { title: c[1], style: 'background:' + c[0] }, i, icono('hecho', 26));
    })));
  }
  function leer(f) {
    var o = {};
    Array.prototype.forEach.call(f.elements, function (e) {
      if (!e.name || e.type === 'password' || e.type === 'file') return;
      if (e.type === 'radio') { if (e.checked) o[e.name] = e.value; } else o[e.name] = e.value.trim();
    });
    return o;
  }
  // op: {campos, boton, guardar(valores, formulario), borrador (nombre), extra (nodo debajo)}
  function formulario(op) {
    var error = h('p', { clase: 'error', role: 'alert', hidden: true }), nota = h('p', { clase: 'nota', hidden: true, texto: 'Hemos recuperado lo que estaba escribiendo.' });
    var boton = h('button', { type: 'submit', clase: 'boton', texto: op.boton }), llave = op.borrador && 'rutas-borrador:' + op.borrador, inicial, forzada = false;
    var f = h('form', { novalidate: true }, nota, op.campos, error, boton);
    inicial = JSON.stringify(leer(f));
    function borrar() { try { if (llave) localStorage.removeItem(llave); } catch (e) { /* nada */ } }
    function sucia() { return f.isConnected && (forzada || JSON.stringify(leer(f)) !== inicial); }
    function apuntar() { try { if (llave) { if (sucia()) localStorage.setItem(llave, JSON.stringify(leer(f))); else borrar(); } } catch (e) { /* sin sitio */ } }
    try {
      var b = llave && JSON.parse(localStorage.getItem(llave) || 'null');
      if (b) {
        Array.prototype.forEach.call(f.elements, function (e) {
          if (!e.name || !(e.name in b)) return;
          if (e.type === 'radio') e.checked = e.value === b[e.name]; else if (e.type !== 'password' && e.type !== 'file') e.value = b[e.name];
        });
        nota.hidden = JSON.stringify(leer(f)) === inicial;
      }
    } catch (e) { borrar(); }
    f.addEventListener('input', apuntar); f.addEventListener('change', apuntar);
    f.addEventListener('submit', async function (ev) {
      ev.preventDefault(); if (boton.disabled) return;
      error.hidden = true; boton.disabled = true; boton.textContent = 'Guardando…';
      try { await op.guardar(leer(f), f); }
      catch (e) { error.textContent = op.mensaje ? op.mensaje(e) : raiz.RutasBase.mensaje(e); error.hidden = false; error.scrollIntoView({ block: 'center' }); }
      boton.disabled = false; boton.textContent = op.boton;
    });
    var esta = { sucia: sucia, descartar: function () { borrar(); forzada = false; inicial = JSON.stringify(leer(f)); } };
    tarea = op.suelto ? null : esta;      // suelto: atrás no pregunta (entrar)
    f.hecho = esta.descartar; f.tocado = function () { forzada = true; };
    f.fallo = function (t) { error.textContent = t; error.hidden = !t; };
    return f;
  }

  // ---------- logo: se elige, se ve, se recorta cuadrado a 512 px y se sube ----------
  function reducir(archivo) {
    return new Promise(function (ok, mal) {
      if (!/^image\//.test(archivo.type || 'image/')) return mal(new Error('ARCHIVO_NO_VALIDO'));
      var u = URL.createObjectURL(archivo), img = new Image();
      img.onerror = function () { URL.revokeObjectURL(u); mal(new Error('ARCHIVO_NO_VALIDO')); };
      img.onload = function () {
        var c = document.createElement('canvas'), L = 512, e = Math.min(L / img.width, L / img.height), w = img.width * e, a = img.height * e, x = c.getContext('2d');
        c.width = c.height = L; x.fillStyle = '#fff'; x.fillRect(0, 0, L, L); x.imageSmoothingQuality = 'high';   // entero, sin cortar nada, sobre blanco
        x.drawImage(img, (L - w) / 2, (L - a) / 2, w, a); URL.revokeObjectURL(u);
        c.toBlob(function (b) { if (b) ok(b); else mal(new Error('ARCHIVO_NO_VALIDO')); }, 'image/png');
      };
      img.src = u;
    });
  }
  // Devuelve {nodo, listo(negocio) → dirección o null}. marca(): nombre y color que se están eligiendo.
  function elegirLogo(marca, alCambiar) {
    var m = marca(), url = m.logo || null, nuevo = null, vista = null, caja = h('div', { clase: 'logo-caja' }), fallo = h('p', { clase: 'error', hidden: true });
    var archivo = h('input', { type: 'file', accept: 'image/*', id: 'logo-archivo', clase: 'oculto', tabindex: '-1' });
    var quitar = h('button', { type: 'button', clase: 'boton sec', texto: 'Quitar el logo', onclick: function () { url = nuevo = vista = null; pinta(); alCambiar(); } });
    function pinta() {
      var a = marca(); caja.textContent = '';
      caja.appendChild(avatar({ nombre: a.nombre, color: a.color, logo: vista || url }, 'grande'));
      caja.appendChild(h('span', null, h('b', { texto: a.nombre }), h('small', { texto: 'Rutas, de autonomIA Lab' })));
      quitar.hidden = !(vista || url);
    }
    archivo.addEventListener('change', async function () {
      if (!archivo.files[0]) return; fallo.hidden = true;
      try { nuevo = await reducir(archivo.files[0]); if (vista) URL.revokeObjectURL(vista); vista = URL.createObjectURL(nuevo); pinta(); alCambiar(); }
      catch (e) { fallo.textContent = raiz.RutasBase.mensaje(e); fallo.hidden = false; }
      archivo.value = '';
    });
    pinta();
    return { pinta: pinta, nodo: h('div', { clase: 'campo' }, h('span', { clase: 'rotulo', texto: 'Así se ve' }), caja, fallo, archivo,
        h('button', { type: 'button', clase: 'boton sec', texto: 'Elegir el logo', onclick: function () { archivo.click(); } }), quitar),
      listo: async function (negocio) { if (nuevo) { url = await raiz.RutasBase.subirLogo(nuevo, negocio); nuevo = null; } return url; } };
  }

  raiz.RutasUI = { $: $, h: h, icono: icono, avisar: avisar, COLOR: COLOR, valido: valido, legible: legible, avatar: avatar, empezar: empezar, mostrar: mostrar, ir: ir, raiz: raizA,
    volver: volver, abrir: abrir, cerrar: cerrar, preguntar: preguntar, ocupado: ocupado, campo: campo, entrada: entrada, correo: correo, clave: clave, lista: lista,
    opciones: opciones, colores: colores, leer: leer, formulario: formulario, elegirLogo: elegirLogo, donde: function () { return actual; } };
})(this);
