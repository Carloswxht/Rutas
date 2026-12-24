-- Pruebas de la base de Rutas con dos empresas inventadas. Se pasan con pruebas/base.sh, nunca en Supabase.
\set ON_ERROR_STOP on
\set QUIET on
set timezone = 'Europe/Madrid';   -- «hoy» es el de la empresa
create schema prueba; grant usage on schema prueba to authenticated, anon, service_role; grant create on schema prueba to authenticated;
create table prueba.v (k text primary key, v text); grant select, insert, update on prueba.v to authenticated, service_role;
create function prueba.g(p text) returns text language sql stable as $$ select v from prueba.v where k = p $$;
create function prueba.pon(p text, x text) returns void language sql as $$ insert into prueba.v values (p, x) on conflict (k) do update set v = excluded.v $$;
create function prueba.es(p text, a text, b text) returns void language plpgsql as $$
begin if a is distinct from b then raise exception 'FALLA: % → salió «%», se esperaba «%»', p, a, b; end if; raise notice 'bien: %', p; end $$;
create function prueba.falla(p text, q text, cod text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then perform prueba.es(p, sqlerrm, cod); return; end;
  raise exception 'FALLA: % → no dio error y se esperaba %', p, cod;
end $$;
create function prueba.soy(p text) returns void language plpgsql security definer as $$
declare v uuid := (select auth_id from comun.usuarios where email = p);
begin if p <> '' and v is null then raise exception 'no hay cuenta %', p; end if; perform set_config('prueba.uid', coalesce(v::text, ''), false); end $$;
-- Mirar tablas cerradas desde la prueba.
create function prueba.mira(q text) returns text language plpgsql security definer as $$ declare v text; begin execute q into v; return v; end $$;

insert into comun.negocios (slug, nombre, tipo) values ('autonomialab', 'autonomIA Lab', 'plataforma'), ('bar-x', 'Bar X', 'multibar');
insert into comun.usuarios (negocio_id, email, name, password_hash)
  select id, case tipo when 'plataforma' then 'plataforma@prueba.test' else 'bar@prueba.test' end, 'Cuenta', 'x' from comun.negocios;

-- ---------------------------------------------------------------- cerrado
set role anon;
select prueba.falla('sin cuenta no se leen tablas', 'select * from rutas.paradas_rutas', 'permission denied for schema rutas');
select prueba.falla('sin cuenta no se llama a datos', 'select public.datos_rutas(null)', 'permission denied for function datos_rutas');
select prueba.falla('sin cuenta no se mira quién es dueño', 'select public.es_dueno_rutas(1)', 'permission denied for function es_dueno_rutas');
reset role; set role authenticated;
select prueba.falla('con cuenta tampoco se leen tablas', 'select * from rutas.sitios_rutas', 'permission denied for schema rutas');
select prueba.falla('con cuenta no se llama a permiso del logo', 'select public.logo_permiso_rutas(null, 1)', 'permission denied for function logo_permiso_rutas');
select prueba.soy('');
select prueba.falla('sesión caducada', 'select public.datos_rutas(null)', 'SESION_CADUCADA');
select prueba.es('sin sesión yo es vacío', public.yo_rutas()::text, null);
select prueba.falla('nadie sin permiso da altas', $$select public.plataforma_alta_empresa_rutas('{"nombre":"X"}')$$, 'SIN_PERMISO');
select prueba.soy('bar@prueba.test');
select prueba.es('la cuenta de un bar no entra', public.yo_rutas()->>'otra_cuenta', 'true');
select prueba.falla('la cuenta de un bar no ve viajes', 'select public.datos_rutas(null)', 'SESION_CADUCADA');
select prueba.falla('la cuenta de un bar no ve empresas', 'select public.plataforma_empresas_rutas()', 'SIN_PERMISO');

-- ---------------------------------------------------------------- altas desde la plataforma
select prueba.soy('plataforma@prueba.test');
select prueba.pon('A', public.plataforma_alta_empresa_rutas('{"nombre":"Parquet Ejemplo","slug":"ejemplo-a","email":" Ana@prueba.test. ","dueno":"Ana","marca":{"nombre":"Ejemplo A","color":"#1D5FBF"}}')->>'id');
select prueba.pon('B', public.plataforma_alta_empresa_rutas('{"nombre":"Fontaneros Ejemplo","slug":"ejemplo-b","email":"berta@prueba.test","dueno":"Berta"}')->>'id');
select prueba.falla('dirección repetida', $$select public.plataforma_alta_empresa_rutas('{"nombre":"Z","slug":"ejemplo-a","email":"z@prueba.test"}')$$, 'SLUG_EN_USO');
select prueba.falla('correo repetido', $$select public.plataforma_alta_empresa_rutas('{"nombre":"Z","slug":"ejemplo-z","email":"ana@prueba.test"}')$$, 'EMAIL_EN_USO');
select prueba.falla('la plataforma no toca otros productos', $$select public.plataforma_estado_empresa_rutas((prueba.mira('select id from comun.negocios where slug=''bar-x'''))::int, false)$$, 'NO_EXISTE');
select prueba.es('dos empresas', jsonb_array_length(public.plataforma_empresas_rutas())::text, '2');
reset role;
select prueba.es('almacén de logos', (select public || ' ' || file_size_limit from storage.buckets where id = 'logos-rutas'), 'true 2097152');

-- ---------------------------------------------------------------- imagen
set role anon;
select prueba.es('imagen pública, y nada más', public.marca_publica_rutas(' Ejemplo-A ')::text, '{"color": "#1d5fbf", "nombre": "Ejemplo A"}');
select prueba.es('enlace que no existe', public.marca_publica_rutas('nada')::text, null);
select prueba.es('enlace de un bar', public.marca_publica_rutas('bar-x')::text, null);
reset role; set role authenticated;
select prueba.soy('ana@prueba.test');
select prueba.es('manifiesto de la empresa', (select x->>'name' || ' ' || (x->>'start_url') || ' ' || (x->>'theme_color') from public.manifiesto_rutas('ejemplo-a') x), 'Ejemplo A https://rutas.autonomialab.es/?e=ejemplo-a #1d5fbf');
select prueba.es('manifiesto sin empresa', (select x->>'name' || ' ' || (x->>'start_url') from public.manifiesto_rutas('bar-x') x), 'Rutas https://rutas.autonomialab.es/');
select prueba.falla('logo de fuera', $$select public.guardar_marca_rutas('{"color":"#1d5fbf","logo":"https://otro.test/logo.png"}')$$, 'LOGO_NO_VALIDO');
select prueba.falla('logo de la carpeta de otra empresa', format($$select public.guardar_marca_rutas('{"color":"#1d5fbf","logo":"https://dorunbacwnkwdatfscri.supabase.co/storage/v1/object/public/logos-rutas/%s/abcdefgh12.png"}')$$, prueba.g('B')), 'LOGO_NO_VALIDO');
select prueba.es('logo propio', (public.guardar_marca_rutas(format('{"color":"#ffff00","logo":"https://dorunbacwnkwdatfscri.supabase.co/storage/v1/object/public/logos-rutas/%s/abcdefgh12.png"}', prueba.g('A'))::jsonb)->>'logo' is not null)::text, 'true');
select prueba.es('el logo es el icono de la app', right(public.manifiesto_rutas('ejemplo-a')->'icons'->0->>'src', 14), 'abcdefgh12.png');
reset role; set role service_role;
select prueba.es('correo: amarillo ilegible pasa al color de Rutas', public.marca_correo_rutas(prueba.g('A')::int)->>'fondo', '#163a40');
select prueba.es('correo: enlace de la empresa', public.marca_correo_rutas(prueba.g('A')::int)->>'entrar', 'https://rutas.autonomialab.es/?e=ejemplo-a');
select prueba.es('dueña', public.es_dueno_rutas(prueba.mira('select id from comun.usuarios where email=''ana@prueba.test''')::int)::text, 'true');
select prueba.es('el logo: la dueña, el suyo', public.logo_permiso_rutas(prueba.mira('select auth_id from comun.usuarios where email=''ana@prueba.test''')::uuid, null)::text, prueba.g('A'));
select prueba.falla('el logo: la dueña, el de otra no', format('select public.logo_permiso_rutas(%L, %s)', prueba.mira('select auth_id from comun.usuarios where email=''ana@prueba.test'''), prueba.g('B')), 'SIN_PERMISO');
select prueba.es('el logo: la plataforma, cualquiera', public.logo_permiso_rutas(prueba.mira('select auth_id from comun.usuarios where email=''plataforma@prueba.test''')::uuid, prueba.g('B')::int)::text, prueba.g('B'));
reset role; set role authenticated;

-- ---------------------------------------------------------------- fichas
select prueba.soy('berta@prueba.test');
select prueba.pon('sB', public.guardar_sitio_rutas('{"nombre":"Obra de B"}')->>'id');
select prueba.pon('cB', public.guardar_conductor_rutas('{"nombre":"Benito"}')->>'id');
select prueba.pon('vB', public.guardar_vehiculo_rutas('{"numero":1,"color":"#1d5fbf"}')->>'id');
select prueba.soy('ana@prueba.test');
select prueba.pon('s1', public.guardar_sitio_rutas('{"nombre":"Obra Norte","direccion":"Calle Inventada, 1","lat":37.4,"lng":-5.98}')->>'id');
select prueba.pon('s2', public.guardar_sitio_rutas('{"nombre":"Obra Sur"}')->>'id');
select prueba.falla('medio punto en el mapa', $$select public.guardar_sitio_rutas('{"nombre":"X","lat":37}')$$, 'DATOS_NO_VALIDOS');
select prueba.falla('coordenada imposible', $$select public.guardar_sitio_rutas('{"nombre":"X","lat":370,"lng":1}')$$, 'DATOS_NO_VALIDOS');
select prueba.pon('c1', public.guardar_conductor_rutas('{"nombre":"Carla","telefono":"600 000 001"}')->>'id');
select prueba.pon('c2', public.guardar_conductor_rutas('{"nombre":"Diego"}')->>'id');
select prueba.falla('teléfono malo', $$select public.guardar_conductor_rutas('{"nombre":"X","telefono":"12"}')$$, 'TELEFONO_NO_VALIDO');
select prueba.pon('v1', public.guardar_vehiculo_rutas(format('{"numero":1,"color":"#1d5fbf","conductor_id":%s}', prueba.g('c1'))::jsonb)->>'id');
select prueba.pon('v2', public.guardar_vehiculo_rutas(format('{"numero":2,"color":"#b8500b","conductor_id":%s}', prueba.g('c2'))::jsonb)->>'id');
select prueba.falla('número repetido', $$select public.guardar_vehiculo_rutas('{"numero":1,"color":"#1d5fbf"}')$$, 'NUMERO_EN_USO');
select prueba.falla('conductor con dos furgonetas', format($$select public.guardar_vehiculo_rutas('{"numero":3,"color":"#1d5fbf","conductor_id":%s}')$$, prueba.g('c1')), 'CONDUCTOR_CON_FURGONETA');
select prueba.falla('conductor de otra empresa', format($$select public.guardar_vehiculo_rutas('{"numero":3,"color":"#1d5fbf","conductor_id":%s}')$$, prueba.g('cB')), 'DATOS_NO_VALIDOS');

-- ---------------------------------------------------------------- accesos
select prueba.pon('rE', (select x->>'id' from jsonb_array_elements(public.equipo_rutas()->'roles') x where x->>'nombre' = 'Encargado'));
select prueba.pon('rC', (select x->>'id' from jsonb_array_elements(public.equipo_rutas()->'roles') x where x->>'nombre' = 'Conductor'));
select public.dar_acceso_rutas(format('{"email":"eva@prueba.test","nombre":"Eva","rol_id":%s}', prueba.g('rE'))::jsonb) \g /dev/null
select public.dar_acceso_rutas(format('{"email":"emilio@prueba.test","nombre":"Emilio","rol_id":%s}', prueba.g('rE'))::jsonb) \g /dev/null
select prueba.falla('un conductor necesita ser alguien', format($$select public.dar_acceso_rutas('{"email":"q@prueba.test","rol_id":%s}')$$, prueba.g('rC')), 'FALTA_CONDUCTOR');
select prueba.pon('mal', public.dar_acceso_rutas(format('{"email":"carla-mal@prueba.test","rol_id":%s,"conductor_id":%s}', prueba.g('rC'), prueba.g('c1'))::jsonb)->>'id');
select prueba.falla('un conductor, una cuenta', format($$select public.dar_acceso_rutas('{"email":"q@prueba.test","rol_id":%s,"conductor_id":%s}')$$, prueba.g('rC'), prueba.g('c1')), 'CONDUCTOR_CON_CUENTA');
select public.guardar_miembro_rutas(format('{"id":%s,"activo":false}', prueba.g('mal'))::jsonb) \g /dev/null
select prueba.es('correo mal escrito: se quita y se da otro', public.dar_acceso_rutas(format('{"email":"carla@prueba.test.","rol_id":%s,"conductor_id":%s}', prueba.g('rC'), prueba.g('c1'))::jsonb)->>'email', 'carla@prueba.test');
select prueba.falla('la cuenta vieja no vuelve a la vez', format($$select public.guardar_miembro_rutas('{"id":%s,"activo":true}')$$, prueba.g('mal')), 'CONDUCTOR_CON_CUENTA');
select public.dar_acceso_rutas(format('{"email":"diego@prueba.test","rol_id":%s,"conductor_id":%s}', prueba.g('rC'), prueba.g('c2'))::jsonb) \g /dev/null
select prueba.falla('nadie se cambia a sí mismo', format($$select public.guardar_miembro_rutas('{"id":%s,"activo":false}')$$, prueba.mira('select id from comun.usuarios where email=''ana@prueba.test''')), 'SIN_PERMISO');
select prueba.soy('carla-mal@prueba.test');
select prueba.falla('cuenta desactivada', 'select public.mis_paradas_rutas()', 'CUENTA_DESACTIVADA');

-- ---------------------------------------------------------------- permisos por rol
select prueba.soy('eva@prueba.test');
select prueba.falla('la encargada no toca furgonetas', $$select public.guardar_vehiculo_rutas('{"numero":9,"color":"#1d5fbf"}')$$, 'SIN_PERMISO');
select prueba.falla('la encargada no da accesos', 'select public.equipo_rutas()', 'SIN_PERMISO');
select prueba.falla('la encargada no cambia el logo', $$select public.guardar_marca_rutas('{"color":"#1d5fbf"}')$$, 'SIN_PERMISO');
select prueba.falla('la encargada no ve paradas de conductor', 'select public.mis_paradas_rutas()', 'SIN_PERMISO');
select prueba.soy('carla@prueba.test');
select prueba.falla('la conductora no ve toda la empresa', 'select public.datos_rutas(null)', 'SIN_PERMISO');
select prueba.falla('la conductora no programa', format($$select public.crear_viaje_rutas('{"sitio_id":%s,"vehiculo_id":%s}')$$, prueba.g('s1'), prueba.g('v1')), 'SIN_PERMISO');
select prueba.falla('la conductora no ve el historial', $$select public.historial_rutas('{}')$$, 'SIN_PERMISO');

-- ---------------------------------------------------------------- programar
create function prueba.viaje(p_sitio text, p_veh text, p_mas jsonb default '{}') returns jsonb language sql as
$$ select public.crear_viaje_rutas(jsonb_build_object('sitio_id', prueba.g(p_sitio), 'vehiculo_id', prueba.g(p_veh)) || p_mas) $$;
create function prueba.orden(p_veh text) returns text language sql as
$$ select string_agg(coalesce(x->>'que', '-'), ' ') from jsonb_array_elements(public.datos_rutas(null)->'paradas') x where x->>'vehiculo_id' = prueba.g(p_veh) $$;
create function prueba.par(p text) returns jsonb language sql as
$$ select x from jsonb_array_elements(public.datos_rutas(null)->'paradas') x where x->>'id' = prueba.g(p) $$;
create function prueba.huella(p_veh text) returns text language sql as
$$ select x->>'huella' from jsonb_array_elements(public.datos_rutas(null)->'vehiculos') x where x->>'id' = prueba.g(p_veh) $$;
select prueba.soy('eva@prueba.test');
select prueba.pon('p10', prueba.viaje('s1', 'v1', '{"que":"diez","hora":"10:00"}')->>'id');
select prueba.pon('p12', prueba.viaje('s2', 'v1', '{"que":"doce","hora":"12:00"}')->>'id');
select prueba.pon('p11', prueba.viaje('s2', 'v1', '{"que":"once","hora":"11:00","clave":"00000000-0000-0000-0000-000000000001"}')->>'id');
select prueba.es('pulsar dos veces no lo crea dos', prueba.viaje('s2', 'v1', '{"que":"once","hora":"11:00","clave":"00000000-0000-0000-0000-000000000001"}')->>'id', prueba.g('p11'));
select prueba.pon('pz', prueba.viaje('s1', 'v1', '{"que":"luego"}')->>'id');
select prueba.es('cada viaje en su hora', prueba.orden('v1'), 'diez once doce luego');
select prueba.es('que entre otro no cuenta como cambio', prueba.par('p12')->>'version', '1');
select prueba.es('quién lo programó', prueba.par('p10')->>'por', 'Eva');
select prueba.falla('sitio de otra empresa', $$select prueba.viaje('sB', 'v1')$$, 'SITIO_NO_VALIDO');
select prueba.falla('furgoneta de otra empresa', $$select prueba.viaje('s1', 'vB')$$, 'FURGONETA_NO_VALIDA');
select prueba.falla('ayer no se programa', format($$select prueba.viaje('s1', 'v1', '{"fecha":"%s"}')$$, current_date - 3), 'FECHA_NO_VALIDA');
-- Dos encargados con la misma pantalla abierta.
select prueba.soy('emilio@prueba.test');
select prueba.es('Emilio cambia la hora', public.cambiar_viaje_rutas(format('{"id":%s,"version":1,"hora":"10:30"}', prueba.g('p12'))::jsonb)->>'version', '2');
select prueba.es('y se recoloca', prueba.orden('v1'), 'diez doce once luego');
select prueba.soy('eva@prueba.test');
select prueba.falla('Eva no lo pisa', format($$select public.cambiar_viaje_rutas('{"id":%s,"version":1,"que":"otra cosa"}')$$, prueba.g('p12')), 'CAMBIADO_POR_OTRO');
select prueba.falla('Eva no lo anula sin verlo', format('select public.anular_viaje_rutas(%s, 1)', prueba.g('p12')), 'CAMBIADO_POR_OTRO');
select prueba.pon('h', prueba.huella('v1'));
select prueba.pon('h2', public.ordenar_viajes_rutas(prueba.g('v1')::bigint, current_date, array[prueba.g('pz'), prueba.g('p10'), prueba.g('p11'), prueba.g('p12')]::bigint[], prueba.g('h'))->>'huella');
select prueba.es('orden a mano', prueba.orden('v1'), 'luego diez once doce');
select prueba.falla('ordenar con la pantalla vieja', format('select public.ordenar_viajes_rutas(%s, current_date, array[%s]::bigint[], %L)', prueba.g('v1'), prueba.g('p10'), prueba.g('h')), 'CAMBIADO_POR_OTRO');
select prueba.falla('ordenar a medias', format('select public.ordenar_viajes_rutas(%s, current_date, array[%s]::bigint[], %L)', prueba.g('v1'), prueba.g('p10'), prueba.g('h2')), 'DATOS_NO_VALIDOS');
select prueba.es('pasar a otra furgoneta', public.cambiar_viaje_rutas(format('{"id":%s,"version":2,"vehiculo_id":%s}', prueba.g('p12'), prueba.g('v2'))::jsonb)->>'vehiculo_id', prueba.g('v2'));
select prueba.falla('furgoneta con viajes no se da de baja', $q$do $x$ begin perform prueba.soy('ana@prueba.test'); perform public.guardar_vehiculo_rutas(format('{"id":%s,"numero":2,"color":"#b8500b","activo":false}', prueba.g('v2'))::jsonb); end $x$$q$, 'TIENE_VIAJES');
select prueba.falla('sitio con viajes no se da de baja', format($$select public.guardar_sitio_rutas('{"id":%s,"nombre":"Obra Norte","activo":false}')$$, prueba.g('s1')), 'TIENE_VIAJES');

-- ---------------------------------------------------------------- otra empresa no ve ni toca nada
select prueba.soy('berta@prueba.test');
select prueba.es('B no ve viajes de A', jsonb_array_length(public.datos_rutas(null)->'paradas')::text, '0');
select prueba.es('B solo ve su sitio', jsonb_array_length(public.datos_rutas(null)->'sitios')::text, '1');
select prueba.falla('B no cambia viajes de A', format($$select public.cambiar_viaje_rutas('{"id":%s,"version":1,"que":"x"}')$$, prueba.g('p10')), 'NO_EXISTE');
select prueba.falla('B no anula viajes de A', format('select public.anular_viaje_rutas(%s, 1)', prueba.g('p10')), 'NO_EXISTE');
select prueba.falla('B no ordena en A', format('select public.ordenar_viajes_rutas(%s, current_date, array[%s]::bigint[], %L)', prueba.g('v1'), prueba.g('p10'), prueba.g('h2')), 'FURGONETA_NO_VALIDA');
select prueba.falla('B no cambia sitios de A', format($$select public.guardar_sitio_rutas('{"id":%s,"nombre":"x"}')$$, prueba.g('s1')), 'NO_EXISTE');
select prueba.falla('B no cambia conductores de A', format($$select public.guardar_conductor_rutas('{"id":%s,"nombre":"x"}')$$, prueba.g('c1')), 'NO_EXISTE');
select prueba.falla('B no cambia furgonetas de A', format($$select public.guardar_vehiculo_rutas('{"id":%s,"numero":7,"color":"#1d5fbf"}')$$, prueba.g('v1')), 'NO_EXISTE');
select prueba.falla('B no cambia cuentas de A', format($$select public.guardar_miembro_rutas('{"id":%s,"activo":false}')$$, prueba.g('mal')), 'NO_EXISTE');
select prueba.falla('B no usa roles de A', format($$select public.dar_acceso_rutas('{"email":"q@prueba.test","rol_id":%s}')$$, prueba.g('rE')), 'DATOS_NO_VALIDOS');
create function prueba.marca(p text, a text, k integer, mas jsonb default '{}') returns jsonb language sql as
$$ select public.marcar_parada_rutas(jsonb_build_object('id', prueba.g(p), 'accion', a, 'clave', lpad(k::text, 32, '0')::uuid) || mas) $$;
select prueba.es('B no marca paradas de A', prueba.marca('p10', 'entregado', 50)->>'codigo', 'PARADA_CAMBIADA');
select prueba.es('el historial de B es solo suyo', (select count(*)::text from jsonb_array_elements(public.historial_rutas('{}')) x where x->>'quien' <> 'Berta'), '0');

-- ---------------------------------------------------------------- el conductor
select prueba.soy('diego@prueba.test');
select prueba.es('Diego solo ve lo suyo', (select string_agg(x->>'que', ' ') from jsonb_array_elements(public.mis_paradas_rutas()->'paradas') x), 'doce');
select prueba.es('Diego no marca lo de Carla', prueba.marca('p10', 'salgo', 60)->>'codigo', 'PARADA_CAMBIADA');
select prueba.es('ni se entera de cómo va', prueba.marca('p10', 'salgo', 60)->>'estado', null);
select prueba.soy('carla@prueba.test');
select prueba.es('Carla ve las suyas en orden', (select string_agg(x->>'que', ' ') from jsonb_array_elements(public.mis_paradas_rutas()->'paradas') x), 'luego diez once');
select prueba.es('sin teléfonos ni compañeros', (public.mis_paradas_rutas()::text ~ '600000001|Diego')::text, 'false');
select prueba.es('Salgo', prueba.marca('pz', 'salgo', 1)->>'estado', 'camino');
select prueba.es('Salgo repetido (sin señal)', prueba.marca('pz', 'salgo', 1)->>'repetida', 'true');
select prueba.es('un viaje cada vez', prueba.marca('p10', 'salgo', 2)->>'codigo', 'YA_EN_CAMINO');
select prueba.es('Entregado', prueba.marca('pz', 'entregado', 3)->>'estado', 'entregada');
select prueba.es('Entregado, otra pulsación', prueba.marca('pz', 'entregado', 4)->>'ok', 'true');
select prueba.es('Salgo atrasado no la reabre', prueba.marca('pz', 'salgo', 5)->>'codigo', 'YA_CERRADA');
select prueba.es('Deshacer vuelve a camino', prueba.marca('pz', 'deshacer', 6)->>'estado', 'camino');
select prueba.es('un reenvío viejo tras deshacer no cambia nada', prueba.marca('pz', 'entregado', 3)->>'estado', 'camino');
select prueba.es('Entregado otra vez', prueba.marca('pz', 'entregado', 7)->>'estado', 'entregada');
select prueba.es('No he podido', prueba.marca('p10', 'no_podido', 8, '{"motivo":"nadie"}')->>'estado', 'no_podido');
select prueba.falla('motivo inventado', $$select prueba.marca('p11', 'no_podido', 9, '{"motivo":"x"}')$$, 'DATOS_NO_VALIDOS');
select prueba.es('hora futura del móvil: se usa la de la base', prueba.marca('p11', 'salgo', 10, '{"cuando":"2099-01-01T00:00:00Z"}')->>'estado', 'camino');
select prueba.es('… y no la del móvil', (prueba.mira(format('select salida_at <= now() from rutas.paradas_rutas where id = %s', prueba.g('p11')))), 'true');
select prueba.soy('eva@prueba.test');
select prueba.falla('lo que ya salió no se cambia', format($$select public.cambiar_viaje_rutas('{"id":%s,"version":%s,"que":"x"}')$$, prueba.g('p11'), prueba.par('p11')->>'version'), 'YA_EMPEZADA');
select prueba.pon('p10b', public.reprogramar_viaje_rutas(format('{"id":%s,"vehiculo_id":%s,"hora":"17:00"}', prueba.g('p10'), prueba.g('v2'))::jsonb)->>'id');
select prueba.es('reprogramado: lleva lo mismo', prueba.par('p10b')->>'que', 'diez');
select prueba.falla('no se reprograma dos veces', format($$select public.reprogramar_viaje_rutas('{"id":%s,"vehiculo_id":%s}')$$, prueba.g('p10'), prueba.g('v1')), 'YA_REPROGRAMADO');
select prueba.soy('carla@prueba.test');
select prueba.es('Carla ya no lo deshace', prueba.marca('p10', 'deshacer', 11)->>'codigo', 'YA_REPROGRAMADO');
select prueba.soy('eva@prueba.test');
select public.anular_viaje_rutas(prueba.g('p10b')::bigint, 1) \g /dev/null
select prueba.es('anulado: no sale pero sigue guardado', coalesce(prueba.par('p10b')->>'id', 'no sale') || ' / ' || prueba.mira(format('select estado from rutas.paradas_rutas where id = %s', prueba.g('p10b'))), 'no sale / anulada');
select prueba.soy('diego@prueba.test');
select prueba.es('Diego marca algo anulado', prueba.marca('p10b', 'entregado', 12)->>'codigo', 'PARADA_CAMBIADA');
-- Mañana y viajes atrasados
select prueba.soy('eva@prueba.test');
select prueba.pon('pm', prueba.viaje('s1', 'v2', format('{"que":"mañana","fecha":"%s"}', (public.datos_rutas(null)->>'hoy')::date + 1)::jsonb)->>'id');
select prueba.soy('diego@prueba.test');
select prueba.es('lo de mañana no se marca hoy', prueba.marca('pm', 'salgo', 13)->>'codigo', 'NO_ES_HOY');
reset role;
update rutas.paradas_rutas set fecha = fecha - 2 where id = prueba.g('p12')::bigint;
set role authenticated; select prueba.soy('eva@prueba.test');
select prueba.es('lo que quedó sin hacer se ve hoy', public.datos_rutas(null)->'atrasadas'->0->>'que', 'doce');

-- ---------------------------------------------------------------- historial, errores, bajas
select prueba.es('historial de una parada', (select string_agg(x->>'que', ' ' order by (x->>'id')::bigint) from jsonb_array_elements(public.historial_rutas(jsonb_build_object('parada_id', prueba.g('pz')))) x),
  'viaje_nuevo salida entrega deshecho entrega');
select prueba.es('el historial no guarda teléfonos', prueba.mira($$select count(*) from rutas.historial_rutas where detalle::text like '%600000001%'$$), '0');
select public.apuntar_error_rutas('v0.1', 'mapa', 'fallo de ana@prueba.test tel 600 000 001') \g /dev/null
select prueba.es('errores sin datos personales', prueba.mira('select mensaje from rutas.errores_rutas'), 'fallo de [correo] tel [número]');
select prueba.soy('ana@prueba.test');
select public.guardar_conductor_rutas(format('{"id":%s,"nombre":"Diego","activo":false}', prueba.g('c2'))::jsonb) \g /dev/null
select prueba.soy('diego@prueba.test');
select prueba.falla('conductor de baja no entra', 'select public.mis_paradas_rutas()', 'CUENTA_DESACTIVADA');
select prueba.soy('plataforma@prueba.test');
select public.plataforma_estado_empresa_rutas(prueba.g('B')::int, false) \g /dev/null
select prueba.soy('berta@prueba.test');
select prueba.falla('empresa de baja no entra', 'select public.datos_rutas(null)', 'SESION_CADUCADA');
select prueba.es('empresa de baja sin imagen', public.marca_publica_rutas('ejemplo-b')::text, null);
select prueba.soy('plataforma@prueba.test');
select prueba.es('y vuelve con todo', public.plataforma_estado_empresa_rutas(prueba.g('B')::int, true)->>'furgonetas', '1');

-- ---------------------------------------------------------------- 100 furgonetas, 500 viajes en un día y 100.000 antiguos
reset role;
select prueba.pon('C', privado.alta_empresa_rutas('Grande Ejemplo', 'ejemplo-c', 'cesar@prueba.test', 'César')::text);
insert into rutas.vehiculos_rutas (negocio_id, numero, color) select prueba.g('C')::int, n, '#1d5fbf' from generate_series(1, 100) n;
insert into rutas.sitios_rutas (negocio_id, nombre) select prueba.g('C')::int, 'Obra ' || n from generate_series(1, 300) n;
with s as (select array_agg(id) a from rutas.sitios_rutas where negocio_id = prueba.g('C')::int)
insert into rutas.encargos_rutas (negocio_id, sitio_id, que) select prueba.g('C')::int, a[1 + n % 300], 'Cosa ' || n from s, generate_series(1, 100500) n;
with v as (select array_agg(id) a from rutas.vehiculos_rutas where negocio_id = prueba.g('C')::int),
     e as (select id, row_number() over (order by id) n from rutas.encargos_rutas where negocio_id = prueba.g('C')::int)
insert into rutas.paradas_rutas (negocio_id, encargo_id, vehiculo_id, fecha, orden, estado)
  select prueba.g('C')::int, e.id, a[1 + n % 100], privado.hoy_rutas(prueba.g('C')::int) - case when n <= 500 then 0 else 1 + (n % 200)::int end, n,
         case when n <= 500 then 'programada' else 'entregada' end from v, e;
analyze;
set role authenticated; select prueba.soy('cesar@prueba.test');
do $$ declare t timestamptz := clock_timestamp(); j jsonb; ms numeric;
begin
  j := public.datos_rutas(null); ms := round(extract(epoch from clock_timestamp() - t) * 1000);
  perform prueba.es('100 furgonetas y 500 viajes', jsonb_array_length(j->'vehiculos') || ' ' || jsonb_array_length(j->'paradas'), '100 500');
  raise notice 'datos_rutas con 100 furgonetas: % ms, % KB', ms, length(j::text) / 1024;
  if ms > 1500 then raise exception 'FALLA: datos_rutas tarda % ms', ms; end if;
end $$;
