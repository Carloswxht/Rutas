// Genera los iconos (una «R» blanca de Rutas sobre su color). Uso: node herramientas/iconos.js
const { chromium } = require('playwright'), path = require('path');
const svg = (e) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" style="display:block;width:100vw;height:100vw"><rect width="512" height="512" fill="#163a40"/>
<g transform="translate(256 256) scale(${e})" fill="none" stroke="#fff" stroke-width="60" stroke-linecap="round" stroke-linejoin="round"><path d="M-78 128V-122H14a76 76 0 010 152H-78M8 30L84 128"/></g></svg>`;
(async () => {
  const b = await chromium.launch(), p = await b.newPage();
  for (const [n, t, e] of [['icono-512', 512, 1.05], ['icono-192', 192, 1.05], ['icono-180', 180, 1.05], ['icono-maskable-512', 512, 0.8]]) {
    await p.setViewportSize({ width: t, height: t }); await p.setContent(`<style>body{margin:0}</style>${svg(e)}`);
    await p.screenshot({ path: path.join(__dirname, '..', 'icons', n + '.png') });
  }
  await b.close();
})();
