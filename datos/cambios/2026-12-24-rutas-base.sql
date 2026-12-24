-- Rutas · carpeta `rutas` en autonomialab-db (24 dic 2026, fase 1, paso 1).
-- Furgonetas, conductores, sitios y viajes de cada empresa, con equipo, roles, historial y panel de plataforma.
-- Misma forma que Turnos: tablas cerradas; la web solo llega por las funciones public.*_rutas, que comprueban la
-- cuenta (Supabase Auth), su empresa y su permiso. Nada se borra: se da de baja (activo = false) o se anula.
-- No toca nada de otros productos. En `comun` solo añade empresas y cuentas, como los demás, y solo al dar altas.
-- Se puede pegar entero en Supabase → SQL Editor → Run. Si se pega dos veces, no rompe nada.

begin;

create schema if not exists rutas;
revoke all on schema rutas from public;
do $$ begin
  execute 'revoke all on schema rutas from anon, authenticated';
exception when undefined_object then null; end $$;

-- ================================================================ tablas
create table if not exists rutas.ajustes_rutas (
  negocio_id  integer primary key references comun.negocios(id),
  marca       jsonb not null default '{}',      -- {"nombre","color","logo"}; vacío: nombre de la ficha y color de Rutas
  de_paso_min integer not null default 10 check (de_paso_min between 1 and 120),   -- límite de «Le pilla de paso» (fase 2)
  opciones    jsonb not null default '{}',      -- opciones futuras, apagadas por defecto
  updated_at  timestamptz not null default now()
);

create table if not exists rutas.roles_rutas (
  id         bigint generated always as identity primary key,
  negocio_id integer not null references comun.negocios(id),
  nombre     text not null check (length(btrim(nombre)) between 1 and 40),
  permisos   jsonb not null default '[]',       -- ver_viajes | programar | mis_paradas | gestionar
  activo     boolean not null default true,
  created_at timestamptz not null default now(),
  unique (negocio_id, nombre), unique (negocio_id, id)
);

create table if not exists rutas.conductores_rutas (
  id         bigint generated always as identity primary key,
  negocio_id integer not null references comun.negocios(id),
  nombre     text not null check (length(btrim(nombre)) between 1 and 60),
  telefono   text check (telefono ~ '^[+]?[0-9]{9,15}$'),
  activo     boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (negocio_id, id)
);

create table if not exists rutas.miembros_rutas (
  usuario_id   integer primary key references comun.usuarios(id),
  negocio_id   integer not null references comun.negocios(id),
  rol_id       bigint,
  conductor_id bigint,                          -- qué conductor es esta cuenta
  es_dueno     boolean not null default false,  -- el dueño puede todo
  activo       boolean not null default true,
  created_at   timestamptz not null default now(),
  foreign key (negocio_id, rol_id) references rutas.roles_rutas (negocio_id, id),
  foreign key (negocio_id, conductor_id) references rutas.conductores_rutas (negocio_id, id)
);

create table if not exists rutas.vehiculos_rutas (
  id           bigint generated always as identity primary key,
  negocio_id   integer not null references comun.negocios(id),
  numero       integer not null check (numero between 1 and 9999),
  color        text not null check (color ~ '^#[0-9a-f]{6}$'),
  grupo        text check (length(grupo) <= 40),
  matricula    text check (length(matricula) <= 15),
  conductor_id bigint,                          -- quién la lleva ahora
  activo       boolean not null default true,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (negocio_id, id),
  foreign key (negocio_id, conductor_id) references rutas.conductores_rutas (negocio_id, id)
);

create table if not exists rutas.sitios_rutas (
  id         bigint generated always as identity primary key,
  negocio_id integer not null references comun.negocios(id),
  nombre     text not null check (length(btrim(nombre)) between 1 and 80),
  tipo       text not null default 'obra' check (tipo in ('almacen', 'obra', 'proveedor')),
  direccion  text check (length(direccion) <= 200),
  lat        double precision check (lat between -90 and 90),
  lng        double precision check (lng between -180 and 180),
  activo     boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (negocio_id, id), check ((lat is null) = (lng is null))
);

-- Qué hay que llevar y a dónde. Si un viaje no se puede hacer, el encargo sigue y se le pone otra parada.
create table if not exists rutas.encargos_rutas (
  id         bigint generated always as identity primary key,
  negocio_id integer not null references comun.negocios(id),
  sitio_id   bigint not null,
  que        text check (length(que) <= 200),
  falta      boolean not null default false,    -- es por material que faltaba (se usa en la fase 3)
  clave      uuid,                              -- para no crear dos veces el mismo si se pulsa o se envía dos veces
  creado_por integer references comun.usuarios(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (negocio_id, id), unique (negocio_id, clave),
  foreign key (negocio_id, sitio_id) references rutas.sitios_rutas (negocio_id, id)
);

create table if not exists rutas.paradas_rutas (
  id          bigint generated always as identity primary key,
  negocio_id  integer not null references comun.negocios(id),
  encargo_id  bigint not null,
  vehiculo_id bigint not null,
  fecha       date not null,
  orden       integer not null,
  hora        time,                             -- hora aproximada; vacía: cuanto antes
  estado      text not null default 'programada' check (estado in ('programada', 'camino', 'entregada', 'no_podido', 'anulada')),
  salida_at   timestamptz,
  cierre_at   timestamptz,
  motivo      text check (motivo in ('nadie', 'direccion', 'material', 'otro')),
  aprovechada boolean not null default false,   -- se aprovechó un viaje (fase 2)
  version     integer not null default 1,       -- sube en cada cambio: avisa si otro encargado lo cambió antes
  creado_por  integer references comun.usuarios(id),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  unique (negocio_id, id),
  foreign key (negocio_id, encargo_id) references rutas.encargos_rutas (negocio_id, id),
  foreign key (negocio_id, vehiculo_id) references rutas.vehiculos_rutas (negocio_id, id)
);

-- Lo que marca el conductor, una sola vez cada cosa aunque el móvil lo mande repetido al recuperar la señal.
create table if not exists rutas.marcas_rutas (
  negocio_id integer not null references comun.negocios(id),
  clave      uuid not null,
  parada_id  bigint not null,
  usuario_id integer not null references comun.usuarios(id),
  accion     text not null,
  cuando     timestamptz not null,              -- la hora del móvil
  resultado  text not null,                     -- OK, o por qué no se pudo apuntar
  created_at timestamptz not null default now(),
  primary key (negocio_id, clave)
);

create table if not exists rutas.historial_rutas (
  id           bigint generated always as identity primary key,
  negocio_id   integer not null references comun.negocios(id),
  cuando       timestamptz not null default now(),
  usuario_id   integer references comun.usuarios(id),
  que          text not null,
  parada_id    bigint,
  vehiculo_id  bigint,
  conductor_id bigint,
  sitio_id     bigint,
  detalle      jsonb not null default '{}'
);

-- Fallos de la app, sin datos personales (bases v22, punto 5).
create table if not exists rutas.errores_rutas (
  id         bigint generated always as identity primary key,
  negocio_id integer not null references comun.negocios(id),
  version    text not null,
  pantalla   text not null,
  mensaje    text not null,
  created_at timestamptz not null default now()
);

create unique index if not exists vehiculos_rutas_numero on rutas.vehiculos_rutas (negocio_id, numero) where activo;
create unique index if not exists vehiculos_rutas_conductor on rutas.vehiculos_rutas (conductor_id) where activo and conductor_id is not null;
create unique index if not exists miembros_rutas_conductor on rutas.miembros_rutas (conductor_id) where activo and conductor_id is not null;
create index if not exists miembros_rutas_negocio on rutas.miembros_rutas (negocio_id);
create index if not exists sitios_rutas_negocio on rutas.sitios_rutas (negocio_id);
create index if not exists encargos_rutas_sitio on rutas.encargos_rutas (negocio_id, sitio_id);
create index if not exists paradas_rutas_dia on rutas.paradas_rutas (negocio_id, fecha);
create index if not exists paradas_rutas_vehiculo on rutas.paradas_rutas (vehiculo_id, fecha);
create index if not exists paradas_rutas_abiertas on rutas.paradas_rutas (negocio_id, fecha) where estado in ('programada', 'camino');
-- Una furgoneta, un solo viaje en camino. Un encargo, una sola parada viva.
create unique index if not exists paradas_rutas_un_camino on rutas.paradas_rutas (vehiculo_id) where estado = 'camino';
create unique index if not exists paradas_rutas_encargo_vivo on rutas.paradas_rutas (encargo_id) where estado in ('programada', 'camino', 'entregada');
create index if not exists historial_rutas_negocio on rutas.historial_rutas (negocio_id, id desc);
create index if not exists errores_rutas_negocio on rutas.errores_rutas (negocio_id, created_at);

do $$ declare t text;
begin
  foreach t in array array['ajustes', 'roles', 'conductores', 'miembros', 'vehiculos', 'sitios', 'encargos', 'paradas', 'marcas', 'historial', 'errores'] loop
    execute format('alter table rutas.%I enable row level security', t || '_rutas');
  end loop;
end $$;
revoke all on all tables in schema rutas from public;
do $$ begin
  execute 'revoke all on all tables in schema rutas from anon, authenticated';
exception when undefined_object then null; end $$;

do $$ begin
  create type rutas.yo_rutas as (negocio_id integer, usuario_id integer, es_dueno boolean, permisos jsonb, conductor_id bigint);
exception when duplicate_object then null; end $$;

-- ================================================================ ayudas (privado)
create or replace function privado.permisos_rutas() returns text[]
language sql immutable set search_path = '' as $$ select array['ver_viajes', 'programar', 'mis_paradas', 'gestionar'] $$;

create or replace function privado.texto_rutas(p text, p_max integer) returns text
language sql immutable set search_path = '' as
$$ select nullif(btrim(left(btrim(regexp_replace(coalesce(p, ''), '[[:cntrl:]]+', ' ', 'g')), p_max)), '') $$;

create or replace function privado.telefono_rutas(p text) returns text
language plpgsql immutable set search_path = '' as $$
declare v text := regexp_replace(coalesce(p, ''), '[[:space:].()-]+', '', 'g');
begin
  if v = '' then return null; end if;
  if v !~ '^[+]?[0-9]{9,15}$' then raise exception 'TELEFONO_NO_VALIDO'; end if;
  return v;
end $$;

create or replace function privado.hoy_rutas(p_negocio integer) returns date
language sql stable security definer set search_path = '' as
$$ select (now() at time zone n.zona_horaria)::date from comun.negocios n where n.id = p_negocio $$;

-- Quién soy en Rutas (o error): cuenta activa, empresa activa de tipo rutas y con rol.
create or replace function privado.yo_rutas() returns rutas.yo_rutas
language plpgsql stable security definer set search_path = '' as $$
declare y rutas.yo_rutas; v_activo boolean; v_rol_ok boolean;
begin
  if auth.uid() is null then raise exception 'SESION_CADUCADA'; end if;
  select m.negocio_id, m.usuario_id, m.es_dueno,
         case when m.es_dueno then to_jsonb(privado.permisos_rutas())
              else coalesce(case when r.activo then r.permisos end, '[]'::jsonb) end,
         m.conductor_id, (m.activo and u.active), (m.es_dueno or r.id is not null)
    into y.negocio_id, y.usuario_id, y.es_dueno, y.permisos, y.conductor_id, v_activo, v_rol_ok
    from comun.usuarios u
    join rutas.miembros_rutas m on m.usuario_id = u.id
    join comun.negocios n on n.id = m.negocio_id and n.id = u.negocio_id
    left join rutas.roles_rutas r on r.id = m.rol_id and r.negocio_id = m.negocio_id
   where u.auth_id = auth.uid() and n.activo and n.tipo = 'rutas';
  if not found then raise exception 'SESION_CADUCADA'; end if;
  if not v_activo then raise exception 'CUENTA_DESACTIVADA'; end if;
  if not v_rol_ok then raise exception 'SIN_ROL'; end if;
  return y;
end $$;

create or replace function privado.exigir_rutas(p_permisos text[]) returns rutas.yo_rutas
language plpgsql stable security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.yo_rutas();
begin
  if not (y.es_dueno or y.permisos ?| p_permisos) then raise exception 'SIN_PERMISO'; end if;
  return y;
end $$;

create or replace function privado.exigir_plataforma_rutas() returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if not privado.es_plataforma() then raise exception 'SIN_PERMISO'; end if;
end $$;

create or replace function privado.usuario_actual_rutas() returns integer
language sql stable security definer set search_path = '' as
$$ select u.id from comun.usuarios u where auth.uid() is not null and u.auth_id = auth.uid() $$;

-- Aspecto de una empresa, siempre completo (nombre, color y logo o null).
create or replace function privado.marca_rutas(p_negocio integer) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('nombre', coalesce(nullif(btrim(a.marca->>'nombre'), ''), n.nombre),
                            'color', coalesce(a.marca->>'color', '#163a40'), 'logo', a.marca->>'logo')
    from comun.negocios n left join rutas.ajustes_rutas a on a.negocio_id = n.id
   where n.id = p_negocio
$$;

-- El color si se lee con texto blanco encima (contraste >= 4,5); si no, el de Rutas.
create or replace function privado.color_legible_rutas(p text) returns text
language plpgsql immutable set search_path = '' as $$
declare v double precision[] := '{}'; c double precision; i integer; l double precision;
begin
  if p is null or p !~ '^#[0-9A-Fa-f]{6}$' then return '#163a40'; end if;
  for i in 0..2 loop
    c := (('x' || substr(p, 2 + i * 2, 2))::bit(8)::integer) / 255.0;
    v := v || case when c <= 0.03928 then c / 12.92 else power((c + 0.055) / 1.055, 2.4) end;
  end loop;
  l := 0.2126 * v[1] + 0.7152 * v[2] + 0.0722 * v[3];
  return case when 1.05 / (l + 0.05) >= 4.5 then lower(p) else '#163a40' end;
end $$;

-- Pone nombre, color y logo. El logo solo puede ser un archivo de la carpeta de esa empresa en «logos-rutas» (bases v24).
create or replace function privado.poner_marca_rutas(p_negocio integer, p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_color text := lower(btrim(coalesce(p->>'color', '')));
        v_logo  text := nullif(btrim(coalesce(p->>'logo', '')), '');
begin
  if v_color !~ '^#[0-9a-f]{6}$' then raise exception 'DATOS_NO_VALIDOS'; end if;
  if v_logo is not null and v_logo !~ ('^https://dorunbacwnkwdatfscri[.]supabase[.]co/storage/v1/object/public/logos-rutas/'
                                       || p_negocio || '/[A-Za-z0-9_-]{8,80}[.](png|jpg|webp)$') then
    raise exception 'LOGO_NO_VALIDO';
  end if;
  insert into rutas.ajustes_rutas (negocio_id) values (p_negocio) on conflict (negocio_id) do nothing;
  update rutas.ajustes_rutas
     set marca = jsonb_strip_nulls(jsonb_build_object('nombre', privado.texto_rutas(p->>'nombre', 40), 'color', v_color, 'logo', v_logo)),
         updated_at = now()
   where negocio_id = p_negocio;
  return privado.marca_rutas(p_negocio);
end $$;

create or replace function privado.roles_por_defecto_rutas(p_negocio integer) returns void
language sql security definer set search_path = '' as $$
  insert into rutas.roles_rutas (negocio_id, nombre, permisos) values
    (p_negocio, 'Encargado', '["ver_viajes","programar"]'),
    (p_negocio, 'Conductor', '["mis_paradas"]')
  on conflict (negocio_id, nombre) do nothing;
$$;

-- Crea una cuenta con contraseña al azar: la persona pone la suya desde el correo.
create or replace function privado.crear_cuenta_rutas(p_negocio integer, p_email text, p_nombre text) returns integer
language plpgsql security definer set search_path = '' as $$
declare v_email text := privado.limpiar_correo(p_email); v_id integer;
begin
  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$' or length(v_email) > 254 then raise exception 'EMAIL_NO_VALIDO'; end if;
  if exists (select 1 from comun.usuarios where lower(email) = v_email) then raise exception 'EMAIL_EN_USO'; end if;
  begin
    insert into comun.usuarios (negocio_id, email, name, password_hash, must_change_password)
    values (p_negocio, v_email, coalesce(p_nombre, split_part(v_email, '@', 1)),
            privado.crypt(encode(privado.gen_random_bytes(24), 'hex'), privado.gen_salt('bf', 10)), false)
    returning id into v_id;
  exception when raise_exception then
    if sqlerrm = 'CORREO_EN_USO' then raise exception 'EMAIL_EN_USO'; end if;
    raise;
  end;
  return v_id;
end $$;

create or replace function privado.alta_empresa_rutas(p_nombre text, p_slug text, p_email text, p_dueno text) returns integer
language plpgsql security definer set search_path = '' as $$
declare v_nombre text := privado.texto_rutas(p_nombre, 60); v_slug text := lower(btrim(coalesce(p_slug, ''))); v_id integer; v_uid integer;
begin
  if v_nombre is null then raise exception 'FALTAN_DATOS'; end if;
  if v_slug !~ '^[a-z0-9][a-z0-9-]{1,39}$' or v_slug in ('autonomialab', 'plataforma', 'panel', 'admin', 'www', 'api', 'rutas') then
    raise exception 'SLUG_NO_VALIDO';
  end if;
  if exists (select 1 from comun.negocios where slug = v_slug) then raise exception 'SLUG_EN_USO'; end if;
  insert into comun.negocios (slug, nombre, tipo, correo_legal)
  values (v_slug, v_nombre, 'rutas', privado.limpiar_correo(p_email)) returning id into v_id;
  insert into comun.productos_contratados (negocio_id, producto) values (v_id, 'rutas');
  insert into rutas.ajustes_rutas (negocio_id) values (v_id);
  perform privado.roles_por_defecto_rutas(v_id);
  v_uid := privado.crear_cuenta_rutas(v_id, p_email, coalesce(privado.texto_rutas(p_dueno, 60), 'Dueño'));
  insert into rutas.miembros_rutas (usuario_id, negocio_id, es_dueno) values (v_uid, v_id, true);
  return v_id;
end $$;

-- Huella de lo que le queda a una furgoneta un día. Si cambia, es que alguien tocó algo.
create or replace function privado.huella_rutas(p_vehiculo bigint, p_fecha date) returns text
language sql stable security definer set search_path = '' as $$
  select md5(coalesce(string_agg(p.id || ':' || p.version, ',' order by p.orden, p.id), ''))
    from rutas.paradas_rutas p where p.vehiculo_id = p_vehiculo and p.fecha = p_fecha and p.estado = 'programada'
$$;

create or replace function privado.parada_json_rutas(p rutas.paradas_rutas) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', p.id, 'encargo_id', p.encargo_id, 'vehiculo_id', p.vehiculo_id, 'fecha', p.fecha, 'orden', p.orden,
           'hora', to_char(p.hora, 'HH24:MI'), 'estado', p.estado, 'salida_at', p.salida_at, 'cierre_at', p.cierre_at,
           'motivo', p.motivo, 'version', p.version, 'sitio_id', e.sitio_id, 'que', e.que,
           'por', (select u.name from comun.usuarios u where u.id = p.creado_por))
    from rutas.encargos_rutas e where e.id = p.encargo_id
$$;

-- Bloquea la furgoneta mientras se cambian sus viajes: dos encargados a la vez van uno detrás de otro.
create or replace function privado.bloquear_vehiculo_rutas(p_negocio integer, p_vehiculo bigint) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform 1 from rutas.vehiculos_rutas where id = p_vehiculo and negocio_id = p_negocio and activo for update;
  if not found then raise exception 'FURGONETA_NO_VALIDA'; end if;
end $$;

-- Dónde cae un viaje: con hora, delante del primero que vaya más tarde; sin hora, el último.
create or replace function privado.hueco_rutas(p_vehiculo bigint, p_fecha date, p_hora time) returns integer
language plpgsql security definer set search_path = '' as $$
declare v integer;
begin
  if p_hora is not null then
    select min(orden) into v from rutas.paradas_rutas
     where vehiculo_id = p_vehiculo and fecha = p_fecha and estado = 'programada' and hora > p_hora;
  end if;
  if v is null then
    return (select coalesce(max(orden), 0) + 1 from rutas.paradas_rutas where vehiculo_id = p_vehiculo and fecha = p_fecha);
  end if;
  update rutas.paradas_rutas set orden = orden + 1
   where vehiculo_id = p_vehiculo and fecha = p_fecha and estado = 'programada' and orden >= v;
  return v;
end $$;

create or replace function privado.fecha_viaje_rutas(p_negocio integer, p text) returns date
language plpgsql stable security definer set search_path = '' as $$
declare v_hoy date := privado.hoy_rutas(p_negocio); v date := coalesce(nullif(p, '')::date, v_hoy);
begin
  if v < v_hoy or v > v_hoy + 366 then raise exception 'FECHA_NO_VALIDA'; end if;
  return v;
end $$;

-- ================================================================ historial (la base apunta sola cada cambio)
create or replace function privado.version_parada_rutas() returns trigger
language plpgsql set search_path = '' as $$
begin
  -- Correrse de sitio porque entra otro viaje no cuenta como cambio: si no, saldrían avisos de conflicto falsos.
  if to_jsonb(new) - 'orden' is distinct from to_jsonb(old) - 'orden' then
    new.version := old.version + 1; new.updated_at := clock_timestamp();
  end if;
  return new;
end $$;
create or replace trigger paradas_rutas_version before update on rutas.paradas_rutas
  for each row execute function privado.version_parada_rutas();

create or replace function privado.hist_parada_rutas() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_que text; v_det jsonb := '{}';
begin
  if tg_op = 'INSERT' then
    v_que := 'viaje_nuevo'; v_det := jsonb_build_object('fecha', new.fecha, 'hora', to_char(new.hora, 'HH24:MI'));
  elsif new.estado is distinct from old.estado then
    v_que := case when old.estado in ('camino', 'entregada', 'no_podido') and new.estado in ('programada', 'camino') then 'deshecho'
                  else case new.estado when 'camino' then 'salida' when 'entregada' then 'entrega' when 'no_podido' then 'no_podido' else 'viaje_anulado' end end;
    v_det := jsonb_strip_nulls(jsonb_build_object('antes', old.estado, 'despues', new.estado, 'motivo', new.motivo));
  elsif (new.vehiculo_id, new.fecha) is distinct from (old.vehiculo_id, old.fecha) then
    v_que := 'viaje_movido';
    v_det := jsonb_build_object('de', old.vehiculo_id, 'a', new.vehiculo_id, 'fecha_antes', old.fecha, 'fecha', new.fecha);
  elsif new.hora is distinct from old.hora then
    v_que := 'viaje_hora'; v_det := jsonb_build_object('antes', to_char(old.hora, 'HH24:MI'), 'despues', to_char(new.hora, 'HH24:MI'));
  else return null; end if;
  insert into rutas.historial_rutas (negocio_id, usuario_id, que, parada_id, vehiculo_id, sitio_id, detalle)
  values (new.negocio_id, privado.usuario_actual_rutas(), v_que, new.id, new.vehiculo_id,
          (select e.sitio_id from rutas.encargos_rutas e where e.id = new.encargo_id), v_det);
  return null;
end $$;
create or replace trigger paradas_rutas_historial after insert or update on rutas.paradas_rutas
  for each row execute function privado.hist_parada_rutas();

create or replace function privado.hist_encargo_rutas() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if (new.sitio_id, new.que) is distinct from (old.sitio_id, old.que) then
    insert into rutas.historial_rutas (negocio_id, usuario_id, que, parada_id, sitio_id, detalle)
    values (new.negocio_id, privado.usuario_actual_rutas(), 'viaje_cambiado',
            (select max(p.id) from rutas.paradas_rutas p where p.encargo_id = new.id), new.sitio_id,
            jsonb_build_object('sitio_antes', old.sitio_id, 'antes', old.que, 'despues', new.que));
  end if;
  return null;
end $$;
create or replace trigger encargos_rutas_historial after update on rutas.encargos_rutas
  for each row execute function privado.hist_encargo_rutas();

-- Furgonetas, conductores y sitios. Del teléfono se apunta que cambió, nunca el número.
create or replace function privado.hist_ficha_rutas() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_tipo text := tg_argv[0]; a jsonb := '{}'; d jsonb := to_jsonb(new); v_det jsonb;
begin
  if tg_op = 'UPDATE' then a := to_jsonb(old); end if;
  select coalesce(jsonb_object_agg(k, case when k = 'telefono' then '"cambiado"'::jsonb else jsonb_build_object('antes', a->k, 'despues', d->k) end), '{}')
    into v_det from jsonb_object_keys(d) k
   where k not in ('id', 'negocio_id', 'created_at', 'updated_at') and a->k is distinct from d->k and not (tg_op = 'INSERT' and d->k = 'null');
  if v_det = '{}' then return null; end if;
  insert into rutas.historial_rutas (negocio_id, usuario_id, que, vehiculo_id, conductor_id, sitio_id, detalle)
  values (new.negocio_id, privado.usuario_actual_rutas(), v_tipo || case when tg_op = 'INSERT' then '_nuevo' else '_cambiado' end,
          case when v_tipo = 'vehiculo' then new.id end, case when v_tipo = 'conductor' then new.id end, case when v_tipo = 'sitio' then new.id end, v_det);
  return null;
end $$;
create or replace trigger vehiculos_rutas_historial after insert or update on rutas.vehiculos_rutas
  for each row execute function privado.hist_ficha_rutas('vehiculo');
create or replace trigger conductores_rutas_historial after insert or update on rutas.conductores_rutas
  for each row execute function privado.hist_ficha_rutas('conductor');
create or replace trigger sitios_rutas_historial after insert or update on rutas.sitios_rutas
  for each row execute function privado.hist_ficha_rutas('sitio');

-- ================================================================ la app: quién soy y qué hay
create or replace function public.yo_rutas() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v_res jsonb;
begin
  if auth.uid() is null then return null; end if;
  select jsonb_build_object('nombre', u.name, 'email', u.email, 'es_dueno', m.es_dueno, 'activo', (m.activo and u.active),
           'rol', case when m.es_dueno then 'Dueño' else r.nombre end,
           'permisos', case when m.es_dueno then to_jsonb(privado.permisos_rutas()) when r.activo then r.permisos else '[]'::jsonb end,
           'conductor_id', m.conductor_id, 'empresa', jsonb_build_object('nombre', n.nombre, 'slug', n.slug), 'marca', privado.marca_rutas(n.id))
    into v_res
    from comun.usuarios u
    join rutas.miembros_rutas m on m.usuario_id = u.id
    join comun.negocios n on n.id = m.negocio_id and n.id = u.negocio_id
    left join rutas.roles_rutas r on r.id = m.rol_id and r.negocio_id = m.negocio_id
   where u.auth_id = auth.uid() and n.activo and n.tipo = 'rutas';
  if v_res is not null then return v_res; end if;
  if exists (select 1 from comun.usuarios u where u.auth_id = auth.uid()) then return jsonb_build_object('otra_cuenta', true); end if;
  return null;
end $$;

-- Todo lo del encargado para un día: furgonetas, conductores, sitios y viajes. Hoy, además, los que se quedaron sin hacer.
create or replace function public.datos_rutas(p_fecha date) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['ver_viajes', 'programar']); v_hoy date := privado.hoy_rutas(y.negocio_id);
        v_fecha date := coalesce(p_fecha, v_hoy);
begin
  return jsonb_build_object('hoy', v_hoy, 'fecha', v_fecha, 'ahora', now(), 'marca', privado.marca_rutas(y.negocio_id),
    'vehiculos', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'numero', v.numero, 'color', v.color, 'grupo', v.grupo,
                          'matricula', v.matricula, 'conductor_id', v.conductor_id, 'activo', v.activo, 'huella', privado.huella_rutas(v.id, v_fecha))
                          order by v.activo desc, v.numero), '[]') from rutas.vehiculos_rutas v where v.negocio_id = y.negocio_id),
    'conductores', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'nombre', c.nombre, 'telefono', c.telefono, 'activo', c.activo)
                          order by lower(c.nombre)), '[]') from rutas.conductores_rutas c where c.negocio_id = y.negocio_id),
    'sitios', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'nombre', s.nombre, 'tipo', s.tipo, 'direccion', s.direccion,
                          'lat', s.lat, 'lng', s.lng, 'activo', s.activo) order by lower(s.nombre)), '[]')
                 from rutas.sitios_rutas s where s.negocio_id = y.negocio_id),
    'paradas', (select coalesce(jsonb_agg(privado.parada_json_rutas(p) order by p.vehiculo_id,
                          case p.estado when 'programada' then 2 when 'camino' then 1 else 0 end, p.cierre_at, p.orden, p.id), '[]')
                  from rutas.paradas_rutas p
                 where p.negocio_id = y.negocio_id and p.fecha = v_fecha and p.estado <> 'anulada'),
    'atrasadas', case when v_fecha = v_hoy then (select coalesce(jsonb_agg(privado.parada_json_rutas(p) order by p.fecha, p.orden, p.id), '[]')
                  from rutas.paradas_rutas p
                 where p.negocio_id = y.negocio_id and p.fecha < v_hoy and p.estado in ('programada', 'camino')) else '[]'::jsonb end);
end $$;

-- Lo del conductor: solo su furgoneta y solo sus paradas de hoy (y la que siga en camino de antes).
create or replace function public.mis_paradas_rutas() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['mis_paradas']); v rutas.vehiculos_rutas; v_hoy date := privado.hoy_rutas(y.negocio_id);
begin
  select * into v from rutas.vehiculos_rutas where negocio_id = y.negocio_id and conductor_id = y.conductor_id and activo;
  return jsonb_build_object('hoy', v_hoy, 'ahora', now(), 'marca', privado.marca_rutas(y.negocio_id),
    'conductor', (select c.nombre from rutas.conductores_rutas c where c.id = y.conductor_id),
    'furgoneta', case when v.id is not null then jsonb_build_object('numero', v.numero, 'color', v.color) end,
    'paradas', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'fecha', p.fecha, 'hora', to_char(p.hora, 'HH24:MI'), 'estado', p.estado,
                          'salida_at', p.salida_at, 'cierre_at', p.cierre_at, 'que', e.que,
                          'sitio', s.nombre, 'direccion', s.direccion, 'lat', s.lat, 'lng', s.lng)
                          order by case p.estado when 'programada' then 2 when 'camino' then 1 else 0 end, p.cierre_at, p.orden, p.id), '[]')
                  from rutas.paradas_rutas p join rutas.encargos_rutas e on e.id = p.encargo_id join rutas.sitios_rutas s on s.id = e.sitio_id
                 where p.negocio_id = y.negocio_id and p.vehiculo_id = v.id and p.estado <> 'anulada'
                   and (p.fecha = v_hoy or (p.estado = 'camino' and p.fecha < v_hoy))));
end $$;

-- ================================================================ programar viajes
create or replace function public.crear_viaje_rutas(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['programar']);
        v_sitio bigint := nullif(p->>'sitio_id', '')::bigint; v_veh bigint := nullif(p->>'vehiculo_id', '')::bigint;
        v_fecha date := privado.fecha_viaje_rutas(y.negocio_id, p->>'fecha'); v_hora time := nullif(p->>'hora', '')::time;
        v_clave uuid := nullif(p->>'clave', '')::uuid; v_enc bigint; r rutas.paradas_rutas;
begin
  if v_sitio is null or v_veh is null then raise exception 'FALTAN_DATOS'; end if;
  perform privado.bloquear_vehiculo_rutas(y.negocio_id, v_veh);
  if v_clave is not null then
    select q.* into r from rutas.encargos_rutas e join rutas.paradas_rutas q on q.encargo_id = e.id
     where e.negocio_id = y.negocio_id and e.clave = v_clave order by q.id limit 1;
    if found then return privado.parada_json_rutas(r); end if;
  end if;
  if not exists (select 1 from rutas.sitios_rutas where id = v_sitio and negocio_id = y.negocio_id and activo) then raise exception 'SITIO_NO_VALIDO'; end if;
  if (select count(*) from rutas.encargos_rutas where negocio_id = y.negocio_id and created_at > now() - interval '1 hour') >= 2000 then
    raise exception 'DEMASIADOS_INTENTOS';
  end if;
  insert into rutas.encargos_rutas (negocio_id, sitio_id, que, clave, creado_por)
  values (y.negocio_id, v_sitio, privado.texto_rutas(p->>'que', 200), v_clave, y.usuario_id) returning id into v_enc;
  insert into rutas.paradas_rutas (negocio_id, encargo_id, vehiculo_id, fecha, hora, orden, creado_por)
  values (y.negocio_id, v_enc, v_veh, v_fecha, v_hora, privado.hueco_rutas(v_veh, v_fecha, v_hora), y.usuario_id) returning * into r;
  return privado.parada_json_rutas(r);
end $$;

-- La parada para cambiarla: bloqueada, de mi empresa, sin empezar y sin que nadie la haya tocado desde que la vi.
create or replace function privado.parada_para_cambiar_rutas(p_negocio integer, p_id bigint, p_version integer) returns rutas.paradas_rutas
language plpgsql security definer set search_path = '' as $$
declare r rutas.paradas_rutas;
begin
  select * into r from rutas.paradas_rutas where id = p_id and negocio_id = p_negocio for update;
  if not found then raise exception 'NO_EXISTE'; end if;
  if p_version is null then raise exception 'FALTAN_DATOS'; end if;
  if r.estado <> 'programada' then raise exception 'YA_EMPEZADA'; end if;
  if r.version <> p_version then raise exception 'CAMBIADO_POR_OTRO'; end if;
  return r;
end $$;

-- Cambia a dónde va, qué lleva, la hora, el día o la furgoneta. Lo que no se manda se queda como está.
create or replace function public.cambiar_viaje_rutas(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['programar']); r rutas.paradas_rutas;
        v_id bigint := nullif(p->>'id', '')::bigint; v_veh bigint := nullif(p->>'vehiculo_id', '')::bigint; v_de bigint; v_x bigint;
        v_sitio bigint := nullif(p->>'sitio_id', '')::bigint; v_fecha date; v_hora time;
begin
  -- Primero las furgonetas (siempre en el mismo orden, para no esperarse una a otra) y luego la parada.
  select vehiculo_id into v_de from rutas.paradas_rutas where id = v_id and negocio_id = y.negocio_id;
  if not found then raise exception 'NO_EXISTE'; end if;
  v_veh := coalesce(v_veh, v_de);
  perform 1 from rutas.vehiculos_rutas where id = least(v_de, v_veh) and negocio_id = y.negocio_id for update;
  perform 1 from rutas.vehiculos_rutas where id = greatest(v_de, v_veh) and negocio_id = y.negocio_id for update;
  if not exists (select 1 from rutas.vehiculos_rutas where id = v_veh and negocio_id = y.negocio_id and activo) then raise exception 'FURGONETA_NO_VALIDA'; end if;
  r := privado.parada_para_cambiar_rutas(y.negocio_id, v_id, nullif(p->>'version', '')::integer);
  v_fecha := case when p ? 'fecha' then privado.fecha_viaje_rutas(y.negocio_id, p->>'fecha') else r.fecha end;
  v_hora := case when p ? 'hora' then nullif(p->>'hora', '')::time else r.hora end;
  if v_sitio is not null and not exists (select 1 from rutas.sitios_rutas where id = v_sitio and negocio_id = y.negocio_id and activo) then
    raise exception 'SITIO_NO_VALIDO';
  end if;
  update rutas.encargos_rutas set sitio_id = coalesce(v_sitio, sitio_id),
         que = case when p ? 'que' then privado.texto_rutas(p->>'que', 200) else que end, updated_at = now()
   where id = r.encargo_id;
  if (v_veh, v_fecha, v_hora) is distinct from (r.vehiculo_id, r.fecha, r.hora) then
    v_x := privado.hueco_rutas(v_veh, v_fecha, v_hora);
    update rutas.paradas_rutas set vehiculo_id = v_veh, fecha = v_fecha, hora = v_hora, orden = v_x where id = r.id returning * into r;
  else
    update rutas.paradas_rutas set updated_at = clock_timestamp() where id = r.id returning * into r;   -- sube la versión: el viaje cambió
  end if;
  return privado.parada_json_rutas(r);
end $$;

-- Cambia el orden de lo que le queda a una furgoneta. La huella dice que nadie lo ha tocado mientras tanto.
create or replace function public.ordenar_viajes_rutas(p_vehiculo bigint, p_fecha date, p_ids bigint[], p_huella text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['programar']); v_ids bigint[]; v_base integer;
begin
  perform privado.bloquear_vehiculo_rutas(y.negocio_id, p_vehiculo);
  if p_huella is distinct from privado.huella_rutas(p_vehiculo, p_fecha) then raise exception 'CAMBIADO_POR_OTRO'; end if;
  select array_agg(id order by id), min(orden) into v_ids, v_base
    from rutas.paradas_rutas where vehiculo_id = p_vehiculo and fecha = p_fecha and estado = 'programada';
  if v_ids is null or v_ids is distinct from (select array_agg(x order by x) from unnest(p_ids) x) then raise exception 'DATOS_NO_VALIDOS'; end if;
  update rutas.paradas_rutas q set orden = v_base + t.n - 1
    from unnest(p_ids) with ordinality t(id, n) where q.id = t.id;
  insert into rutas.historial_rutas (negocio_id, usuario_id, que, vehiculo_id, detalle)
  values (y.negocio_id, y.usuario_id, 'orden', p_vehiculo, jsonb_build_object('fecha', p_fecha, 'paradas', to_jsonb(p_ids)));
  return jsonb_build_object('huella', privado.huella_rutas(p_vehiculo, p_fecha));
end $$;

create or replace function public.anular_viaje_rutas(p_id bigint, p_version integer) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['programar']); r rutas.paradas_rutas;
begin
  perform 1 from rutas.vehiculos_rutas where id = (select vehiculo_id from rutas.paradas_rutas where id = p_id and negocio_id = y.negocio_id) for update;
  r := privado.parada_para_cambiar_rutas(y.negocio_id, p_id, p_version);
  update rutas.paradas_rutas set estado = 'anulada' where id = r.id;
  return jsonb_build_object('id', r.id);
end $$;

-- «No he podido» → se programa otra vez el mismo encargo, en otra furgoneta o en otro momento.
create or replace function public.reprogramar_viaje_rutas(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['programar']); r rutas.paradas_rutas; v_enc bigint;
        v_veh bigint := nullif(p->>'vehiculo_id', '')::bigint; v_hora time := nullif(p->>'hora', '')::time;
        v_fecha date := privado.fecha_viaje_rutas(y.negocio_id, p->>'fecha');
begin
  perform privado.bloquear_vehiculo_rutas(y.negocio_id, v_veh);
  select e.id into v_enc from rutas.encargos_rutas e join rutas.paradas_rutas q on q.encargo_id = e.id
   where q.id = nullif(p->>'id', '')::bigint and q.negocio_id = y.negocio_id and q.estado in ('no_podido', 'anulada') for update of e;
  if not found then raise exception 'NO_EXISTE'; end if;
  if exists (select 1 from rutas.paradas_rutas where encargo_id = v_enc and estado in ('programada', 'camino', 'entregada')) then
    raise exception 'YA_REPROGRAMADO';
  end if;
  insert into rutas.paradas_rutas (negocio_id, encargo_id, vehiculo_id, fecha, hora, orden, creado_por)
  values (y.negocio_id, v_enc, v_veh, v_fecha, v_hora, privado.hueco_rutas(v_veh, v_fecha, v_hora), y.usuario_id) returning * into r;
  return privado.parada_json_rutas(r);
end $$;

-- ================================================================ el conductor marca (también el encargado, si hace falta)
-- p: {id, accion: salgo | entregado | no_podido | deshacer, clave (una por pulsación), cuando (hora del móvil), motivo}
-- Nunca da error por llegar tarde o repetido: contesta {ok, codigo, estado} y lo deja apuntado, para que el móvil no se atasque.
create or replace function public.marcar_parada_rutas(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['mis_paradas', 'programar']);
        v_id bigint := nullif(p->>'id', '')::bigint; v_acc text := p->>'accion'; v_clave uuid := nullif(p->>'clave', '')::uuid;
        v_cuando timestamptz := coalesce(nullif(p->>'cuando', '')::timestamptz, now());
        v_motivo text := coalesce(nullif(p->>'motivo', ''), 'otro'); r rutas.paradas_rutas; m rutas.marcas_rutas;
        v_cod text := 'OK'; v_mia boolean; v_veh bigint;
begin
  if v_id is null or v_clave is null or v_acc is null or v_acc not in ('salgo', 'entregado', 'no_podido', 'deshacer')
     or v_motivo not in ('nadie', 'direccion', 'material', 'otro') then raise exception 'DATOS_NO_VALIDOS'; end if;
  if v_cuando > now() or v_cuando < now() - interval '3 days' then v_cuando := now(); end if;

  -- Furgoneta antes que parada, como al programar.
  select vehiculo_id into v_veh from rutas.paradas_rutas where id = v_id and negocio_id = y.negocio_id;
  if not found then return jsonb_build_object('ok', false, 'codigo', 'PARADA_CAMBIADA', 'estado', null); end if;
  perform 1 from rutas.vehiculos_rutas where id = v_veh for update;
  select * into r from rutas.paradas_rutas where id = v_id for update;
  if r.vehiculo_id <> v_veh then raise exception 'REINTENTAR'; end if;   -- la movieron justo ahora: el móvil lo manda otra vez
  v_mia := y.es_dueno or y.permisos ? 'programar'
           or exists (select 1 from rutas.vehiculos_rutas v where v.id = r.vehiculo_id and v.conductor_id = y.conductor_id);

  select * into m from rutas.marcas_rutas where negocio_id = y.negocio_id and clave = v_clave;
  if found then
    return jsonb_build_object('ok', m.resultado = 'OK', 'codigo', m.resultado, 'estado', case when v_mia then r.estado end, 'repetida', true);
  end if;

  if not v_mia or r.estado = 'anulada' then v_cod := 'PARADA_CAMBIADA';
  elsif v_acc = 'salgo' then
    if r.estado <> 'programada' then v_cod := case when r.estado = 'camino' then 'OK' else 'YA_CERRADA' end;
    elsif r.fecha > privado.hoy_rutas(y.negocio_id) then v_cod := 'NO_ES_HOY';
    elsif exists (select 1 from rutas.paradas_rutas where vehiculo_id = r.vehiculo_id and estado = 'camino') then v_cod := 'YA_EN_CAMINO';
    else update rutas.paradas_rutas set estado = 'camino', salida_at = v_cuando where id = v_id returning * into r; end if;
  elsif v_acc in ('entregado', 'no_podido') then
    if r.estado in ('entregada', 'no_podido') then
      v_cod := case when r.estado = case v_acc when 'entregado' then 'entregada' else 'no_podido' end then 'OK' else 'YA_CERRADA' end;
    elsif r.fecha > privado.hoy_rutas(y.negocio_id) then v_cod := 'NO_ES_HOY';
    else
      update rutas.paradas_rutas
         set estado = case v_acc when 'entregado' then 'entregada' else 'no_podido' end,
             motivo = case v_acc when 'no_podido' then v_motivo end, cierre_at = greatest(v_cuando, salida_at)
       where id = v_id returning * into r;
    end if;
  else -- deshacer: un paso atrás
    if r.estado = 'programada' then v_cod := 'NADA_QUE_DESHACER';
    elsif r.estado = 'camino' then update rutas.paradas_rutas set estado = 'programada', salida_at = null where id = v_id returning * into r;
    elsif exists (select 1 from rutas.paradas_rutas where encargo_id = r.encargo_id and id <> r.id and estado in ('programada', 'camino', 'entregada')) then
      v_cod := 'YA_REPROGRAMADO';
    elsif r.salida_at is not null and exists (select 1 from rutas.paradas_rutas where vehiculo_id = r.vehiculo_id and estado = 'camino') then
      v_cod := 'YA_EN_CAMINO';
    else
      update rutas.paradas_rutas set estado = case when salida_at is null then 'programada' else 'camino' end, cierre_at = null, motivo = null
       where id = v_id returning * into r;
    end if;
  end if;
  insert into rutas.marcas_rutas (negocio_id, clave, parada_id, usuario_id, accion, cuando, resultado)
  values (y.negocio_id, v_clave, v_id, y.usuario_id, v_acc, v_cuando, v_cod);
  return jsonb_build_object('ok', v_cod = 'OK', 'codigo', v_cod, 'estado', case when v_mia then r.estado end);
end $$;

-- ================================================================ fichas: sitios (encargado), furgonetas y conductores (dueño)
create or replace function public.guardar_sitio_rutas(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['programar']); v_id bigint := nullif(p->>'id', '')::bigint;
        v_nombre text := privado.texto_rutas(p->>'nombre', 80); v_tipo text := coalesce(nullif(p->>'tipo', ''), 'obra');
        v_lat double precision := nullif(p->>'lat', '')::double precision; v_lng double precision := nullif(p->>'lng', '')::double precision;
        v_activo boolean := coalesce((p->>'activo')::boolean, true);
begin
  if v_nombre is null then raise exception 'FALTAN_DATOS'; end if;
  if v_tipo not in ('almacen', 'obra', 'proveedor') or (v_lat is null) <> (v_lng is null)
     or not coalesce(v_lat between -90 and 90 and v_lng between -180 and 180, true) then raise exception 'DATOS_NO_VALIDOS'; end if;
  if v_id is null then
    if (select count(*) from rutas.sitios_rutas where negocio_id = y.negocio_id) >= 10000 then raise exception 'DEMASIADOS'; end if;
    insert into rutas.sitios_rutas (negocio_id, nombre, tipo, direccion, lat, lng)
    values (y.negocio_id, v_nombre, v_tipo, privado.texto_rutas(p->>'direccion', 200), v_lat, v_lng) returning id into v_id;
  else
    perform 1 from rutas.sitios_rutas where id = v_id and negocio_id = y.negocio_id for update;
    if not found then raise exception 'NO_EXISTE'; end if;
    if not v_activo and exists (select 1 from rutas.paradas_rutas q join rutas.encargos_rutas e on e.id = q.encargo_id
                                 where e.negocio_id = y.negocio_id and e.sitio_id = v_id and q.estado in ('programada', 'camino')) then raise exception 'TIENE_VIAJES'; end if;
    update rutas.sitios_rutas set nombre = v_nombre, tipo = v_tipo, direccion = privado.texto_rutas(p->>'direccion', 200),
           lat = v_lat, lng = v_lng, activo = v_activo, updated_at = now() where id = v_id;
  end if;
  return jsonb_build_object('id', v_id);
end $$;

create or replace function public.guardar_vehiculo_rutas(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['gestionar']); v_id bigint := nullif(p->>'id', '')::bigint;
        v_num integer := nullif(p->>'numero', '')::integer; v_color text := lower(btrim(coalesce(p->>'color', '')));
        v_con bigint := nullif(p->>'conductor_id', '')::bigint; v_activo boolean := coalesce((p->>'activo')::boolean, true);
begin
  if v_num is null then raise exception 'FALTAN_DATOS'; end if;
  if v_num not between 1 and 9999 or v_color !~ '^#[0-9a-f]{6}$' then raise exception 'DATOS_NO_VALIDOS'; end if;
  if v_con is not null and not exists (select 1 from rutas.conductores_rutas where id = v_con and negocio_id = y.negocio_id and activo) then
    raise exception 'DATOS_NO_VALIDOS';
  end if;
  if v_id is not null then
    perform 1 from rutas.vehiculos_rutas where id = v_id and negocio_id = y.negocio_id for update;
    if not found then raise exception 'NO_EXISTE'; end if;
  end if;
  if v_activo and exists (select 1 from rutas.vehiculos_rutas where negocio_id = y.negocio_id and activo and numero = v_num and id is distinct from v_id) then
    raise exception 'NUMERO_EN_USO';
  end if;
  if v_activo and v_con is not null and exists (select 1 from rutas.vehiculos_rutas where negocio_id = y.negocio_id and activo and conductor_id = v_con and id is distinct from v_id) then
    raise exception 'CONDUCTOR_CON_FURGONETA';
  end if;
  if v_id is null then
    insert into rutas.vehiculos_rutas (negocio_id, numero, color, grupo, matricula, conductor_id)
    values (y.negocio_id, v_num, v_color, privado.texto_rutas(p->>'grupo', 40), upper(privado.texto_rutas(p->>'matricula', 15)), v_con) returning id into v_id;
  else
    if not v_activo and exists (select 1 from rutas.paradas_rutas where vehiculo_id = v_id and estado in ('programada', 'camino')) then
      raise exception 'TIENE_VIAJES';
    end if;
    update rutas.vehiculos_rutas set numero = v_num, color = v_color, grupo = privado.texto_rutas(p->>'grupo', 40),
           matricula = upper(privado.texto_rutas(p->>'matricula', 15)), conductor_id = case when v_activo then v_con end, activo = v_activo, updated_at = now()
     where id = v_id;
  end if;
  return jsonb_build_object('id', v_id);
end $$;

-- Al dar de baja a un conductor, su furgoneta se queda sin conductor y su cuenta deja de entrar (salvo que sea el dueño).
create or replace function public.guardar_conductor_rutas(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['gestionar']); v_id bigint := nullif(p->>'id', '')::bigint;
        v_nombre text := privado.texto_rutas(p->>'nombre', 60); v_tel text := privado.telefono_rutas(p->>'telefono');
        v_activo boolean := coalesce((p->>'activo')::boolean, true);
begin
  if v_nombre is null then raise exception 'FALTAN_DATOS'; end if;
  if v_id is null then
    if (select count(*) from rutas.conductores_rutas where negocio_id = y.negocio_id) >= 5000 then raise exception 'DEMASIADOS'; end if;
    insert into rutas.conductores_rutas (negocio_id, nombre, telefono) values (y.negocio_id, v_nombre, v_tel) returning id into v_id;
  else
    update rutas.conductores_rutas set nombre = v_nombre, telefono = v_tel, activo = v_activo, updated_at = now()
     where id = v_id and negocio_id = y.negocio_id;
    if not found then raise exception 'NO_EXISTE'; end if;
    if not v_activo then
      update rutas.vehiculos_rutas set conductor_id = null, updated_at = now() where negocio_id = y.negocio_id and conductor_id = v_id;
      update rutas.miembros_rutas set activo = false where negocio_id = y.negocio_id and conductor_id = v_id and not es_dueno;
    end if;
  end if;
  return jsonb_build_object('id', v_id);
end $$;

-- ================================================================ el dueño: aspecto, accesos e historial
create or replace function public.guardar_marca_rutas(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.yo_rutas();
begin
  if not y.es_dueno then raise exception 'SIN_PERMISO'; end if;
  return privado.poner_marca_rutas(y.negocio_id, p);
end $$;

-- ¿Puede esta cuenta subir el logo de esta empresa? Solo la llama la Edge Function «subir-logo-rutas». Sin empresa: la suya.
create or replace function public.logo_permiso_rutas(p_auth uuid, p_negocio integer) returns integer
language plpgsql stable security definer set search_path = '' as $$
declare v integer;
begin
  select m.negocio_id into v from comun.usuarios u join rutas.miembros_rutas m on m.usuario_id = u.id
    join comun.negocios n on n.id = m.negocio_id
   where u.auth_id = p_auth and u.active and m.activo and m.es_dueno and n.activo and n.tipo = 'rutas'
     and (p_negocio is null or m.negocio_id = p_negocio);
  if found then return v; end if;
  if p_negocio is not null and exists (select 1 from comun.usuarios u join comun.negocios n on n.id = u.negocio_id
                                        where u.auth_id = p_auth and u.active and n.activo and n.tipo = 'plataforma')
     and exists (select 1 from comun.negocios where id = p_negocio and tipo = 'rutas') then return p_negocio; end if;
  raise exception 'SIN_PERMISO';
end $$;

create or replace function public.equipo_rutas() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['gestionar']);
begin
  return jsonb_build_object(
    'roles', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'nombre', r.nombre, 'permisos', r.permisos) order by r.id), '[]')
                from rutas.roles_rutas r where r.negocio_id = y.negocio_id and r.activo),
    'miembros', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'nombre', u.name, 'email', u.email, 'rol_id', m.rol_id,
                          'conductor_id', m.conductor_id, 'es_dueno', m.es_dueno, 'activo', (m.activo and u.active), 'yo', u.id = y.usuario_id)
                          order by m.es_dueno desc, lower(u.name)), '[]')
                   from rutas.miembros_rutas m join comun.usuarios u on u.id = m.usuario_id where m.negocio_id = y.negocio_id));
end $$;

-- Comprueba el rol y el conductor de una cuenta: quien solo ve sus paradas tiene que ser un conductor, y uno que no tenga ya otra cuenta.
create or replace function privado.acceso_valido_rutas(p_negocio integer, p_rol bigint, p_conductor bigint, p_usuario integer) returns void
language plpgsql stable security definer set search_path = '' as $$
declare v jsonb;
begin
  select permisos into v from rutas.roles_rutas where id = p_rol and negocio_id = p_negocio and activo;
  if not found then raise exception 'DATOS_NO_VALIDOS'; end if;
  if v ? 'mis_paradas' and p_conductor is null then raise exception 'FALTA_CONDUCTOR'; end if;
  if p_conductor is not null then
    if not exists (select 1 from rutas.conductores_rutas where id = p_conductor and negocio_id = p_negocio and activo) then raise exception 'DATOS_NO_VALIDOS'; end if;
    if exists (select 1 from rutas.miembros_rutas where conductor_id = p_conductor and activo and usuario_id is distinct from p_usuario) then raise exception 'CONDUCTOR_CON_CUENTA'; end if;
  end if;
end $$;

create or replace function public.dar_acceso_rutas(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['gestionar']); v_rol bigint := nullif(p->>'rol_id', '')::bigint;
        v_con bigint := nullif(p->>'conductor_id', '')::bigint; v_id integer;
begin
  perform privado.acceso_valido_rutas(y.negocio_id, v_rol, v_con, null);
  if (select count(*) from rutas.miembros_rutas where negocio_id = y.negocio_id and created_at > now() - interval '1 hour') >= 40 then
    raise exception 'DEMASIADOS_INTENTOS';
  end if;
  v_id := privado.crear_cuenta_rutas(y.negocio_id, p->>'email',
            coalesce(privado.texto_rutas(p->>'nombre', 60), (select nombre from rutas.conductores_rutas where id = v_con)));
  insert into rutas.miembros_rutas (usuario_id, negocio_id, rol_id, conductor_id) values (v_id, y.negocio_id, v_rol, v_con);
  insert into rutas.historial_rutas (negocio_id, usuario_id, que, conductor_id, detalle)
  values (y.negocio_id, y.usuario_id, 'acceso_nuevo', v_con, jsonb_build_object('cuenta', v_id, 'rol', v_rol));
  return jsonb_build_object('id', v_id, 'email', privado.limpiar_correo(p->>'email'));
end $$;

-- Cambia el rol, qué conductor es o si puede entrar (nunca al dueño ni a uno mismo).
create or replace function public.guardar_miembro_rutas(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['gestionar']); m rutas.miembros_rutas; v_rol bigint; v_con bigint; v_activo boolean;
begin
  select * into m from rutas.miembros_rutas where usuario_id = nullif(p->>'id', '')::integer and negocio_id = y.negocio_id for update;
  if not found then raise exception 'NO_EXISTE'; end if;
  if m.es_dueno or m.usuario_id = y.usuario_id then raise exception 'SIN_PERMISO'; end if;
  v_rol := coalesce(nullif(p->>'rol_id', '')::bigint, m.rol_id);
  v_con := case when p ? 'conductor_id' then nullif(p->>'conductor_id', '')::bigint else m.conductor_id end;
  v_activo := coalesce((p->>'activo')::boolean, m.activo);
  if v_activo or p ? 'rol_id' or p ? 'conductor_id' then perform privado.acceso_valido_rutas(y.negocio_id, v_rol, v_con, m.usuario_id); end if;
  update rutas.miembros_rutas set rol_id = v_rol, conductor_id = v_con, activo = v_activo where usuario_id = m.usuario_id;
  insert into rutas.historial_rutas (negocio_id, usuario_id, que, conductor_id, detalle)
  values (y.negocio_id, y.usuario_id, 'acceso_cambiado', v_con, jsonb_build_object('cuenta', m.usuario_id, 'rol', v_rol, 'activo', v_activo));
  return jsonb_build_object('id', m.usuario_id);
end $$;

-- Quién cambió qué. p: {antes_de (id, para seguir hacia atrás), parada_id, vehiculo_id}. De 50 en 50.
create or replace function public.historial_rutas(p jsonb) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.exigir_rutas(array['programar', 'gestionar']);
begin
  return (select coalesce(jsonb_agg(to_jsonb(x) order by x.id desc), '[]') from (
    select h.id, h.cuando, u.name as quien, h.que, h.parada_id, h.vehiculo_id, h.conductor_id, h.sitio_id, h.detalle
      from rutas.historial_rutas h left join comun.usuarios u on u.id = h.usuario_id
     where h.negocio_id = y.negocio_id
       and (nullif(p->>'antes_de', '') is null or h.id < (p->>'antes_de')::bigint)
       and (nullif(p->>'parada_id', '') is null or h.parada_id = (p->>'parada_id')::bigint)
       and (nullif(p->>'vehiculo_id', '') is null or h.vehiculo_id = (p->>'vehiculo_id')::bigint)
     order by h.id desc limit 50) x);
end $$;

-- La app avisa de un fallo. Se tachan correos y números largos por si se cuela alguno. Como mucho 60 por hora y empresa.
create or replace function public.apuntar_error_rutas(p_version text, p_pantalla text, p_mensaje text) returns void
language plpgsql security definer set search_path = '' as $$
declare y rutas.yo_rutas := privado.yo_rutas(); v text;
begin
  if (select count(*) from rutas.errores_rutas where negocio_id = y.negocio_id and created_at > now() - interval '1 hour') >= 60 then return; end if;
  v := regexp_replace(regexp_replace(coalesce(p_mensaje, ''), '[^[:space:]]+@[^[:space:]]+', '[correo]', 'g'), '[0-9][0-9 ]{5,}[0-9]', '[número]', 'g');
  insert into rutas.errores_rutas (negocio_id, version, pantalla, mensaje)
  values (y.negocio_id, coalesce(privado.texto_rutas(p_version, 20), '?'), coalesce(privado.texto_rutas(p_pantalla, 60), '?'), coalesce(privado.texto_rutas(v, 300), '?'));
end $$;

-- ================================================================ sin entrar y para la base común
-- La única que se puede llamar sin cuenta: nombre, color y logo. Vacío si no existe, no es de Rutas o está de baja.
create or replace function public.marca_publica_rutas(p_slug text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_strip_nulls(privado.marca_rutas(n.id))
    from comun.negocios n join comun.productos_contratados c on c.negocio_id = n.id and c.producto = 'rutas' and c.activo
   where n.slug = lower(btrim(p_slug)) and n.tipo = 'rutas' and n.activo limit 1
$$;

create or replace function public.marca_correo_rutas(p_negocio integer) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_strip_nulls(jsonb_build_object('nombre', m->>'nombre', 'logo', m->>'logo',
    'fondo', privado.color_legible_rutas(m->>'color'), 'tarjeta', '#FFFFFF', 'texto', '#17201F',
    'acento', privado.color_legible_rutas(m->>'color'), 'responder_a', nullif(btrim(n.correo_legal), ''),
    'entrar', 'https://rutas.autonomialab.es/?e=' || n.slug))
  from comun.negocios n cross join lateral (select privado.marca_rutas(n.id) as m) x
  where n.id = p_negocio and n.tipo = 'rutas'
$$;

create or replace function public.es_dueno_rutas(p_usuario integer) returns boolean
language sql stable security definer set search_path = '' as
$$ select exists (select 1 from rutas.miembros_rutas m where m.usuario_id = p_usuario and m.es_dueno and m.activo) $$;

-- ================================================================ panel de plataforma (solo la cuenta de Carlos)
create or replace function privado.ficha_empresa_rutas(p_id integer) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', n.id, 'nombre', n.nombre, 'slug', n.slug, 'activo', n.activo, 'alta', n.created_at, 'correo', n.correo_legal,
    'marca', privado.marca_rutas(n.id),
    'dueno', (select jsonb_build_object('nombre', u.name, 'email', u.email, 'activo', (u.active and m.activo))
                from rutas.miembros_rutas m join comun.usuarios u on u.id = m.usuario_id
               where m.negocio_id = n.id and m.es_dueno order by m.usuario_id limit 1),
    'cuentas', (select count(*) from rutas.miembros_rutas m where m.negocio_id = n.id),
    'furgonetas', (select count(*) from rutas.vehiculos_rutas v where v.negocio_id = n.id and v.activo),
    'errores_semana', (select count(*) from rutas.errores_rutas e where e.negocio_id = n.id and e.created_at > now() - interval '7 days'))
  from comun.negocios n where n.id = p_id and n.tipo = 'rutas'
$$;

create or replace function public.plataforma_yo_rutas() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform privado.exigir_plataforma_rutas();
  return (select jsonb_build_object('nombre', u.name, 'email', u.email) from comun.usuarios u where u.auth_id = auth.uid() limit 1);
end $$;

create or replace function public.plataforma_empresas_rutas() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform privado.exigir_plataforma_rutas();
  return coalesce((select jsonb_agg(privado.ficha_empresa_rutas(n.id) order by n.activo desc, lower(n.nombre))
                     from comun.negocios n where n.tipo = 'rutas'), '[]'::jsonb);
end $$;

create or replace function public.plataforma_alta_empresa_rutas(p_datos jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_id integer;
begin
  perform privado.exigir_plataforma_rutas();
  v_id := privado.alta_empresa_rutas(p_datos->>'nombre', p_datos->>'slug', p_datos->>'email', p_datos->>'dueno');
  if jsonb_typeof(p_datos->'marca') = 'object' then perform privado.poner_marca_rutas(v_id, p_datos->'marca'); end if;
  return privado.ficha_empresa_rutas(v_id);
end $$;

create or replace function public.plataforma_guardar_empresa_rutas(p_id integer, p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v text;
begin
  perform privado.exigir_plataforma_rutas();
  if not exists (select 1 from comun.negocios where id = p_id and tipo = 'rutas') then raise exception 'NO_EXISTE'; end if;
  if p ? 'nombre' then
    v := privado.texto_rutas(p->>'nombre', 60);
    if v is null then raise exception 'FALTAN_DATOS'; end if;
    update comun.negocios set nombre = v where id = p_id and tipo = 'rutas';
  end if;
  if p ? 'correo' then
    v := privado.limpiar_correo(p->>'correo');
    if v <> '' and (v !~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$' or length(v) > 254) then raise exception 'EMAIL_NO_VALIDO'; end if;
    update comun.negocios set correo_legal = nullif(v, '') where id = p_id and tipo = 'rutas';
  end if;
  if jsonb_typeof(p->'marca') = 'object' then perform privado.poner_marca_rutas(p_id, p->'marca'); end if;
  return privado.ficha_empresa_rutas(p_id);
end $$;

create or replace function public.plataforma_estado_empresa_rutas(p_id integer, p_activo boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform privado.exigir_plataforma_rutas();
  if p_activo is null then raise exception 'FALTAN_DATOS'; end if;
  update comun.negocios set activo = p_activo, baja_at = case when p_activo then null else now() end where id = p_id and tipo = 'rutas';
  if not found then raise exception 'NO_EXISTE'; end if;
  update comun.productos_contratados set activo = p_activo where negocio_id = p_id and producto = 'rutas';
  return privado.ficha_empresa_rutas(p_id);
end $$;

-- ================================================================ almacén de logos (solo donde existe el de Supabase)
do $$ begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('logos-rutas', 'logos-rutas', true, 2097152, array['image/png', 'image/jpeg', 'image/webp'])
    on conflict (id) do nothing;
  end if;
end $$;

-- ================================================================ permisos: todo cerrado y se abre solo lo justo
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as firma, n.nspname, p.proname
             from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname in ('public', 'privado') and p.proname like '%\_rutas' loop
    execute format('revoke all on function %s from public, anon, authenticated', f.firma);
    if f.nspname = 'public' then
      if f.proname in ('marca_correo_rutas', 'es_dueno_rutas', 'logo_permiso_rutas') then
        execute format('grant execute on function %s to service_role', f.firma);
      else
        execute format('grant execute on function %s to authenticated', f.firma);
      end if;
      if f.proname = 'marca_publica_rutas' then execute format('grant execute on function %s to anon', f.firma); end if;
    end if;
  end loop;
end $$;

commit;
