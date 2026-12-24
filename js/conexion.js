/* Rutas · conexión con la base. Solo la clave publicable, que es pública por diseño: la seguridad está en las
   funciones *_rutas de la base, que comprueban la cuenta, su empresa y su permiso. */
(function (raiz) {
  'use strict';
  var URL_BASE = 'https://dorunbacwnkwdatfscri.supabase.co';
  var CLAVE = 'sb_publishable_PK12CcvGBEZsFT9lsLpSIA_IsP-v8iS';
  var SESION = raiz.RUTAS_SESION || 'rutas-sesion';
  var cliente = raiz.supabase.createClient(URL_BASE, CLAVE, {
    auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: false, storageKey: SESION }
  });
  var MENSAJES = {
    SESION_CADUCADA: 'Su sesión ha caducado. Vuelva a entrar.',
    CUENTA_DESACTIVADA: 'Esta cuenta está desactivada. Hable con su empresa.',
    SIN_ROL: 'Esta cuenta aún no tiene un papel asignado. Hable con su empresa.',
    SIN_PERMISO: 'Esta cuenta no puede hacer esto.',
    FALTAN_DATOS: 'Falta algún dato. Revise lo que ha escrito.',
    TELEFONO_NO_VALIDO: 'El teléfono no está bien. Escriba solo números, por ejemplo 600 000 000.',
    NUMERO_EN_USO: 'Ya hay otra furgoneta con ese número.',
    CONDUCTOR_CON_FURGONETA: 'Ese conductor ya lleva otra furgoneta.',
    CONDUCTOR_CON_CUENTA: 'Ese conductor ya tiene una cuenta. Elija otro.',
    FALTA_CONDUCTOR: 'Elija qué conductor es.',
    TIENE_VIAJES: 'Tiene viajes pendientes. Cámbielos antes de darlo de baja.',
    EMAIL_NO_VALIDO: 'El correo no está bien escrito.',
    EMAIL_EN_USO: 'Ese correo ya tiene una cuenta en autonomIA Lab. Use otro.',
    SLUG_NO_VALIDO: 'La dirección corta solo admite minúsculas, números y guiones.',
    SLUG_EN_USO: 'Esa dirección corta ya la usa otra empresa.',
    LOGO_NO_VALIDO: 'Ese logo no vale. Suba la imagen otra vez.',
    ARCHIVO_NO_VALIDO: 'Esa imagen no vale. Elija una foto o un PNG.',
    ARCHIVO_GRANDE: 'La imagen es demasiado grande. Elija otra.',
    DEMASIADOS_INTENTOS: 'Demasiados cambios seguidos. Espere un rato.',
    DEMASIADOS: 'Se ha llegado al máximo permitido.',
    CAMBIADO_POR_OTRO: 'Otra persona lo acaba de cambiar. Mire cómo ha quedado.',
    NO_EXISTE: 'Eso ya no existe.',
    DATOS_NO_VALIDOS: 'Algún dato no está bien. Revise lo que ha escrito.'
  };
  function sinRed(e) {
    return !!e && (e.name === 'AuthRetryableFetchError' || e.name === 'AbortError' || /failed to fetch|networkerror|load failed|fetch failed|network request|timeout/i.test(String(e.message || e)));
  }
  function mensaje(e) {
    var m = String((e && (e.message || e.error_description)) || e || '');
    for (var k in MENSAJES) if (m.indexOf(k) >= 0) return MENSAJES[k];
    if (sinRed(e)) return 'No hay conexión. Compruebe internet y vuelva a intentarlo.';
    if (/invalid login credentials/i.test(m)) return 'El correo o la contraseña no son correctos.';
    if (/different from the old/i.test(m)) return 'Esa es la contraseña que ya tenía. Escriba otra.';
    if (/password/i.test(m)) return 'Esa contraseña no vale. Ponga otra más larga.';
    if (/security purposes|rate limit|after \d+ seconds/i.test(m)) return 'Espere un minuto antes de pedir otro correo.';
    return 'Algo ha fallado. Vuelva a intentarlo.';
  }
  async function llamar(funcion, args) {
    var corte = new AbortController(), t = setTimeout(function () { corte.abort(); }, 20000), r;
    try { r = await cliente.rpc(funcion, args || {}).abortSignal(corte.signal); } finally { clearTimeout(t); }
    if (r.error) {
      var e = new Error(corte.signal.aborted ? 'timeout' : r.error.message);
      throw e;
    }
    return r.data;
  }
  // El dictado añade a veces espacios o un punto al final del correo (fallo F2).
  function limpiarCorreo(c) { return String(c || '').trim().replace(/[\s.]+$/, '').toLowerCase(); }

  async function correoClave(correo, volver) {
    var r = await cliente.auth.resetPasswordForEmail(limpiarCorreo(correo), { redirectTo: volver });
    if (r.error) throw r.error;
  }
  // Sube el logo ya recortado. Devuelve su dirección. negocio: solo desde la plataforma.
  async function subirLogo(archivo, negocio) {
    var s = (await cliente.auth.getSession()).data.session;
    if (!s) throw new Error('SESION_CADUCADA');
    var cab = { apikey: CLAVE, Authorization: 'Bearer ' + s.access_token, 'Content-Type': archivo.type };
    if (negocio) cab['x-negocio'] = String(negocio);
    var r = await fetch(URL_BASE + '/functions/v1/subir-logo-rutas', { method: 'POST', headers: cab, body: archivo });
    var j = await r.json().catch(function () { return {}; });
    if (!r.ok || !j.url) throw new Error(j.codigo || 'ERROR_SERVIDOR');
    return j.url;
  }
  function haySesionGuardada() { try { return !!localStorage.getItem(SESION); } catch (e) { return false; } }

  raiz.RutasBase = { url: URL_BASE, clave: CLAVE, cliente: cliente, llamar: llamar, mensaje: mensaje, sinRed: sinRed, limpiarCorreo: limpiarCorreo,
    correoClave: correoClave, subirLogo: subirLogo, haySesionGuardada: haySesionGuardada };
})(this);
