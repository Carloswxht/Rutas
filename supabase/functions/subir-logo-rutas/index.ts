// Rutas · Edge Function «subir-logo-rutas»: la única puerta para subir logos al almacén «logos-rutas» (bases v24).
// Como «archivos-turnos»: la web manda aquí la imagen en crudo y esta función
//   1. comprueba que es de verdad un PNG, JPG o WebP de hasta 2 MB;
//   2. comprueba de quién es la sesión y pregunta a la base si puede (public.logo_permiso_rutas: el dueño, el de su
//      empresa; la cuenta de plataforma, el de la empresa que diga la cabecera x-negocio);
//   3. la guarda en la carpeta de esa empresa con un nombre nuevo y devuelve su dirección.
// Después la web guarda esa dirección con guardar_marca_rutas. Respuesta: { url } o { codigo }.
// SUPABASE_URL y SUPABASE_SERVICE_ROLE_KEY los pone Supabase. Desplegar con verify_jwt = false: la sesión se mira aquí.

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'content-type, apikey, authorization, x-client-info, x-negocio',
  'Access-Control-Max-Age': '86400',
};
const MAX = 2 * 1024 * 1024;

function responder(status: number, cuerpo: unknown) {
  return new Response(JSON.stringify(cuerpo), { status, headers: { ...CORS, 'Content-Type': 'application/json' } });
}
const fallo = (codigo: string, status = 400) => responder(status, { codigo });

// Qué imagen es de verdad, por sus primeros bytes (no por lo que diga la web).
function clase(b: Uint8Array): { ext: string; mime: string } | null {
  const t = (i: number, n: number) => String.fromCharCode(...b.subarray(i, i + n));
  if (b.length > 24 && b[0] === 0x89 && t(1, 3) === 'PNG' && t(12, 4) === 'IHDR') return { ext: 'png', mime: 'image/png' };
  if (b.length > 24 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return { ext: 'jpg', mime: 'image/jpeg' };
  if (b.length > 24 && t(0, 4) === 'RIFF' && t(8, 4) === 'WEBP') return { ext: 'webp', mime: 'image/webp' };
  return null;
}

export async function atender(req: Request): Promise<Response> {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
  if (req.method !== 'POST') return fallo('METODO', 405);
  const url = Deno.env.get('SUPABASE_URL'), clave = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !clave) { console.error('Faltan los datos de Supabase'); return fallo('ERROR_SERVIDOR', 500); }

  const negocio = (req.headers.get('x-negocio') || '').trim();
  if (negocio && !/^[0-9]{1,9}$/.test(negocio)) return fallo('DATOS_NO_VALIDOS');
  if (Number(req.headers.get('content-length') || '0') > MAX) return fallo('ARCHIVO_GRANDE', 413);

  try {
    // Primero quién es: sin sesión no se lee ni el archivo.
    const m = (req.headers.get('authorization') || '').match(/^Bearer\s+(\S+)$/i);
    if (!m || m[1] === clave || m[1].startsWith('sb_')) return fallo('SESION_CADUCADA', 401);
    const u = await fetch(url + '/auth/v1/user', { headers: { apikey: clave, Authorization: 'Bearer ' + m[1] } });
    const id = u.ok ? (await u.json()).id : '';
    if (!/^[0-9a-f-]{36}$/.test(String(id))) return fallo('SESION_CADUCADA', 401);

    const p = await fetch(url + '/rest/v1/rpc/logo_permiso_rutas', {
      method: 'POST', headers: { 'Content-Type': 'application/json', apikey: clave, Authorization: 'Bearer ' + clave },
      body: JSON.stringify({ p_auth: id, p_negocio: negocio ? Number(negocio) : null }),
    });
    const de = await p.json();
    if (!p.ok) {
      if (de && de.message === 'SIN_PERMISO') return fallo('SIN_PERMISO', 403);
      console.error('logo_permiso_rutas', p.status, de); return fallo('ERROR_SERVIDOR', 500);
    }
    if (!Number.isInteger(de)) return fallo('SIN_PERMISO', 403);

    const bytes = new Uint8Array(await req.arrayBuffer());
    if (bytes.length > MAX) return fallo('ARCHIVO_GRANDE', 413);
    const c = clase(bytes);
    if (!c) return fallo('ARCHIVO_NO_VALIDO');

    const nombre = Array.from(crypto.getRandomValues(new Uint8Array(12)), (x) => x.toString(16).padStart(2, '0')).join('');
    const ruta = `logos-rutas/${de}/${nombre}.${c.ext}`;
    const s = await fetch(`${url}/storage/v1/object/${ruta}`, {
      method: 'POST', headers: { apikey: clave, Authorization: 'Bearer ' + clave, 'Content-Type': c.mime, 'Cache-Control': '31536000', 'x-upsert': 'false' }, body: bytes,
    });
    if (!s.ok) { console.error('almacén', s.status, await s.text()); return fallo('ERROR_SERVIDOR', 500); }
    return responder(200, { url: `${url}/storage/v1/object/public/${ruta}` });
  } catch (e) {
    console.error(e); return fallo('ERROR_SERVIDOR', 500);
  }
}

Deno.serve(atender);
