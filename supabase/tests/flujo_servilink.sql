-- Ejecutar después de aplicar la migración inicial. Todos los datos se revierten.
begin;

insert into auth.users (id) values
  ('a11ce000-0000-4000-8000-000000000001'),
  ('a11ce000-0000-4000-8000-000000000002'),
  ('a11ce000-0000-4000-8000-000000000003');

set local role authenticated;

do $test$
declare
  owner_id constant uuid := 'a11ce000-0000-4000-8000-000000000001';
  client_id constant uuid := 'a11ce000-0000-4000-8000-000000000002';
  outsider_id constant uuid := 'a11ce000-0000-4000-8000-000000000003';
  category_id_to_test bigint;
  service_id_to_test uuid;
  disposable_id uuid;
  accepted_request uuid;
  rejected_request uuid;
  affected int;
begin
  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  insert into public.profiles (id, full_name) values (owner_id, 'Profesional de prueba');
  insert into public.profiles (id) values (owner_id) on conflict (id) do nothing;
  update public.profiles set description = 'Perfil editado' where id = owner_id;
  if not exists (select 1 from public.profiles where id = owner_id and description = 'Perfil editado') then
    raise exception 'El profesional no pudo editar su perfil';
  end if;

  select id into strict category_id_to_test from public.categories where name = 'Electricidad';
  insert into public.services (professional_id, category_id, title, description, latitude, longitude)
    values (owner_id, category_id_to_test, 'Servicio de prueba', 'Descripción de prueba', -17.3935, -66.1570)
    returning id into service_id_to_test;
  update public.services set title = 'Servicio editado', price = 75 where id = service_id_to_test;
  if not exists (select 1 from public.services where id = service_id_to_test and title = 'Servicio editado' and price = 75) then
    raise exception 'El profesional no pudo editar su servicio';
  end if;

  insert into public.services (professional_id, category_id, title, description, latitude, longitude)
    values (owner_id, category_id_to_test, 'Servicio descartable', 'Prueba de borrado', -17, -66)
    returning id into disposable_id;
  delete from public.services where id = disposable_id;
  if exists (select 1 from public.services where id = disposable_id) then
    raise exception 'El profesional no pudo eliminar su servicio sin solicitudes';
  end if;

  begin
    insert into public.requests (service_id, description) values (service_id_to_test, 'Autosolicitud');
    raise exception 'Se permitió solicitar un servicio propio';
  exception when insufficient_privilege then null;
  end;

  perform set_config('request.jwt.claim.sub', client_id::text, true);
  insert into public.profiles (id, full_name) values (client_id, 'Cliente de prueba');

  update public.profiles set description = 'Cambio indebido' where id = owner_id;
  get diagnostics affected = row_count;
  if affected <> 0 then raise exception 'El cliente editó un perfil ajeno'; end if;

  update public.services set title = 'Cambio indebido' where id = service_id_to_test;
  get diagnostics affected = row_count;
  if affected <> 0 then raise exception 'El cliente editó un servicio ajeno'; end if;

  delete from public.services where id = service_id_to_test;
  get diagnostics affected = row_count;
  if affected <> 0 then raise exception 'El cliente eliminó un servicio ajeno'; end if;

  if not exists (select 1 from public.services where id = service_id_to_test
      and category_id = category_id_to_test and title ilike '%editado%') then
    raise exception 'El servicio no está disponible para el cliente';
  end if;

  insert into public.requests (service_id, description) values (service_id_to_test, 'Solicitud A')
    returning id into accepted_request;
  insert into public.requests (service_id, description) values (service_id_to_test, 'Solicitud B')
    returning id into rejected_request;

  update public.requests set status = 'accepted' where id = accepted_request;
  get diagnostics affected = row_count;
  if affected <> 0 then raise exception 'El cliente cambió el estado de su solicitud'; end if;

  perform set_config('request.jwt.claim.sub', outsider_id::text, true);
  if exists (select 1 from public.requests where id in (accepted_request, rejected_request)) then
    raise exception 'Un tercero accedió a las solicitudes';
  end if;

  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  begin
    update public.requests set status = 'completed' where id = accepted_request;
    raise exception 'Se permitió completar sin aceptar';
  exception when raise_exception then
    if sqlerrm <> 'El cambio de estado no está permitido' then raise; end if;
  end;

  update public.requests set status = 'accepted' where id = accepted_request;
  update public.requests set status = 'completed' where id = accepted_request;
  update public.requests set status = 'rejected' where id = rejected_request;

  begin
    update public.requests set status = 'accepted' where id = rejected_request;
    raise exception 'Se permitió reabrir una solicitud rechazada';
  exception when raise_exception then
    if sqlerrm <> 'El cambio de estado no está permitido' then raise; end if;
  end;

  begin
    delete from public.services where id = service_id_to_test;
    raise exception 'Se eliminó el servicio con solicitudes asociadas';
  exception when foreign_key_violation or restrict_violation then null;
  end;

  perform set_config('request.jwt.claim.sub', client_id::text, true);
  if not exists (select 1 from public.requests where id = accepted_request and status = 'completed')
    or not exists (select 1 from public.requests where id = rejected_request and status = 'rejected') then
    raise exception 'El cliente no vio ambos estados finales';
  end if;
end;
$test$;

set local role anon;
do $test$
begin
  begin
    perform 1 from public.services;
    raise exception 'El catálogo está accesible sin sesión';
  exception when insufficient_privilege then null;
  end;
end;
$test$;

rollback;
select 'OK: perfiles, servicios, solicitudes y permisos. Datos de prueba revertidos.' as resultado;
