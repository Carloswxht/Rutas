-- Rutas · el archivo de app (manifiesto) de cada empresa, servido por la base como en Turnos: al instalar la app,
-- el acceso directo lleva el nombre, el color y el logo de la empresa. Solo da lo que ya es público
-- (marca_publica_rutas). Sin empresa conocida: el de Rutas, con la misma forma.
-- Va después de 2026-12-24-rutas-base.sql. Se puede aplicar varias veces.
create or replace function public.manifiesto_rutas(p_slug text) returns jsonb
language sql stable security definer set search_path = '' as $$
  with d as (
    select 'https://rutas.autonomialab.es/'::text as b, m, lower(btrim(p_slug)) as slug, coalesce(m->>'nombre', 'Rutas') as nombre
      from (select public.marca_publica_rutas(p_slug) as m) x)
  select jsonb_build_object(
    'id', b || case when m is null then '' else '?e=' || slug end, 'start_url', b || case when m is null then '' else '?e=' || slug end, 'scope', b,
    'name', nombre, 'short_name', case when length(nombre) > 12 then left(split_part(nombre, ' ', 1), 12) else nombre end,
    'description', 'Vea dónde va cada furgoneta y ahórrese viajes.', 'lang', 'es', 'display', 'standalone',
    'background_color', '#f4f6f6', 'theme_color', privado.color_legible_rutas(m->>'color'),
    -- El logo de «logos-rutas» siempre es un cuadrado de 512 px: así lo prepara la app.
    'icons', case when m->>'logo' is not null then jsonb_build_array(jsonb_build_object('src', m->>'logo', 'sizes', '512x512', 'purpose', 'any'))
      else jsonb_build_array(
        jsonb_build_object('src', b || 'icons/icono-192.png', 'sizes', '192x192', 'type', 'image/png', 'purpose', 'any'),
        jsonb_build_object('src', b || 'icons/icono-512.png', 'sizes', '512x512', 'type', 'image/png', 'purpose', 'any'),
        jsonb_build_object('src', b || 'icons/icono-maskable-512.png', 'sizes', '512x512', 'type', 'image/png', 'purpose', 'maskable')) end)
  from d
$$;
revoke all on function public.manifiesto_rutas(text) from public, anon, authenticated;
grant execute on function public.manifiesto_rutas(text) to anon, authenticated;
