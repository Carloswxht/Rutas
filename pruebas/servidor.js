// Servidor de prueba: sirve la web y hace de Supabase (cuentas, funciones y almacén) sobre un Postgres local. Nunca en producción.
const http = require('http'), fs = require('fs'), path = require('path'), { execFile } = require('child_process'), mod = require('module');
const RAIZ = path.join(__dirname, '..'), B64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
exports.arrancar = async function (bd) {
  const claves = {}, enlaces = {}, correos = [], archivos = {}, lento = { ms: 0 };
  const lit = (v) => v == null ? 'null' : `'${String(typeof v === 'object' ? JSON.stringify(v) : v).replace(/'/g, "''")}'`;
  const sql = (q) => new Promise((ok, mal) => {
    const p = execFile('psql', ['-qXtA', '-v', 'ON_ERROR_STOP=1', '-v', 'VERBOSITY=verbose', '-d', bd], { maxBuffer: 1e8 }, (e, out, err) => {
      if (!e) return ok(out.trim());
      const m = err.match(/ERROR:\s+(\w+): (.*)/) || []; mal(Object.assign(new Error(m[2] || err), { code: m[1] }));
    });
    p.stdin.end(q);
  });
  const rpc = async (f, args, rol, uid) => {
    if (!/^\w+$/.test(f)) throw new Error('función');
    const a = Object.entries(args).map(([k, v]) => `${k.replace(/\W/g, '')} => ${lit(v)}`).join(', ');
    const r = await sql(`set role ${rol}; set prueba.uid = ${lit(uid || '')}; select to_jsonb(public.${f}(${a}));`);
    return r === '' ? null : JSON.parse(r);
  };
  const sesion = (id, email) => {
    const exp = Math.floor(Date.now() / 1000) + 3600, user = { id, email, aud: 'authenticated', role: 'authenticated', app_metadata: {}, user_metadata: {}, created_at: '2026-01-01T00:00:00Z' };
    return { access_token: `${B64({ alg: 'HS256', typ: 'JWT' })}.${B64({ sub: id, exp, role: 'authenticated' })}.Zmlybm8`, token_type: 'bearer', expires_in: 3600, expires_at: exp, refresh_token: id, user };
  };
  const quien = (req) => { try { return JSON.parse(Buffer.from((req.headers.authorization || '').split('.')[1], 'base64url')).sub || ''; } catch { return ''; } };

  // La Edge Function de verdad, tal cual está en el repositorio.
  let atender;
  const env = { SUPABASE_URL: '', SUPABASE_SERVICE_ROLE_KEY: 'maestra' };
  globalThis.Deno = { env: { get: (k) => env[k] }, serve: () => {} };
  const ts = mod.stripTypeScriptTypes(fs.readFileSync(path.join(RAIZ, 'supabase/functions/subir-logo-rutas/index.ts'), 'utf8'));
  atender = (await import('data:text/javascript,' + encodeURIComponent(ts))).atender;

  const srv = http.createServer(async (req, res) => {
    const u = new URL(req.url, 'http://x'), partes = []; for await (const c of req) partes.push(c);
    const cuerpo = Buffer.concat(partes), cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': '*, authorization, apikey, content-type, x-negocio, x-client-info, x-supabase-api-version, accept-profile, content-profile', 'Access-Control-Allow-Methods': '*' };
    const da = (s, o) => { res.writeHead(s, { 'Content-Type': 'application/json', ...cors }); res.end(o === undefined ? '' : JSON.stringify(o)); };
    if (req.method === 'OPTIONS') return da(204);
    const j = () => { try { return JSON.parse(cuerpo.toString() || '{}'); } catch { return {}; } };
    try {
      if (/^\/(rest|auth|functions|storage)\//.test(u.pathname) && lento.ms) await new Promise((r) => setTimeout(r, lento.ms));
      if (u.pathname.startsWith('/rest/v1/rpc/')) {
        const maestra = req.headers.authorization === 'Bearer maestra', id = maestra ? '' : quien(req);
        const args = req.method === 'GET' ? Object.fromEntries([...u.searchParams].filter(([k]) => k !== 'apikey')) : j();
        try { return da(200, await rpc(u.pathname.split('/').pop(), args, maestra ? 'service_role' : id ? 'authenticated' : 'anon', id)); }
        catch (e) { return da(400, { message: e.message, code: e.code }); }
      }
      if (u.pathname === '/auth/v1/token') {
        const b = j(), ref = u.searchParams.get('grant_type') === 'refresh_token', email = ref ? await sql(`select email from auth.users where id=${lit(b.refresh_token)}`) : b.email;
        const id = email && await sql(`select id from auth.users where email=${lit(email)}`);
        return id && (ref || (claves[email] && claves[email] === b.password)) ? da(200, sesion(id, email)) : da(400, { code: 'invalid_credentials', error_code: 'invalid_credentials', msg: 'Invalid login credentials' });
      }
      if (u.pathname === '/auth/v1/recover') { const t = 't' + Math.random().toString(36).slice(2); enlaces[t] = j().email; correos.push({ para: j().email, a: u.searchParams.get('redirect_to'), t }); return da(200, {}); }
      if (u.pathname === '/auth/v1/verify') { const t = j().token_hash, email = enlaces[t]; delete enlaces[t]; const id = email && await sql(`select id from auth.users where email=${lit(email)}`); return id ? da(200, sesion(id, email)) : da(403, { code: 'otp_expired', msg: 'Email link is invalid or has expired' }); }
      if (u.pathname === '/auth/v1/user') { const id = quien(req), email = id && await sql(`select email from auth.users where id=${lit(id)}`); if (!email) return da(401, { msg: 'no' }); if (req.method === 'PUT') claves[email] = j().password; return da(200, sesion(id, email).user); }
      if (u.pathname === '/auth/v1/logout') return da(204);
      if (u.pathname.startsWith('/functions/v1/')) {
        const r = await atender(new Request('http://x/', { method: 'POST', headers: { authorization: req.headers.authorization || '', 'content-type': req.headers['content-type'] || '', ...(req.headers['x-negocio'] ? { 'x-negocio': req.headers['x-negocio'] } : {}) }, body: cuerpo }));
        return da(r.status, await r.json());
      }
      if (u.pathname.startsWith('/storage/v1/object/public/')) { const f = archivos[u.pathname.replace('/public', '')]; if (!f) return da(404, {}); res.writeHead(200, { 'Content-Type': 'image/png', ...cors }); return res.end(f); }
      if (u.pathname.startsWith('/storage/')) { archivos[u.pathname] = cuerpo; return da(200, {}); }
      let f = path.join(RAIZ, decodeURIComponent(u.pathname)); if (!f.startsWith(RAIZ)) return da(403, {});
      if (fs.existsSync(f) && fs.statSync(f).isDirectory()) f = path.join(f, 'index.html');
      if (!fs.existsSync(f)) return da(404, {});
      let c = fs.readFileSync(f); if (srv.version && f.endsWith('index.html') && u.searchParams.has('nv')) c = Buffer.from(c.toString().replace(/data-version="[^"]+"/, `data-version="${srv.version}"`));
      res.writeHead(200, { 'Content-Type': { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.woff2': 'font/woff2', '.png': 'image/png' }[path.extname(f)] || 'text/plain' }); res.end(c);
    } catch (e) { console.error(e); da(500, { message: String(e) }); }
  });
  await new Promise((r) => srv.listen(0, '127.0.0.1', r));
  const url = 'http://127.0.0.1:' + srv.address().port; 
  // La función usa la dirección real (la base solo admite logos de ahí); lo que pida se desvía a este servidor.
  const REAL = 'https://dorunbacwnkwdatfscri.supabase.co', pedir = globalThis.fetch; env.SUPABASE_URL = REAL;
  globalThis.fetch = (a, b) => { if (!String(a).startsWith(REAL)) throw new Error('fuera: ' + a); return pedir(String(a).replace(REAL, url), b); };
  return { url, sql, claves, correos, lento, atender, sesion, srv, cerrar: () => { srv.closeAllConnections(); srv.close(); } };
};
