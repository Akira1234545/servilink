-- Ejecutar después de aplicar todas las migraciones. Los datos se revierten.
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
  quoted_request uuid;
  quote_id uuid;
  affected int;
  appointment constant timestamptz := ((now() at time zone 'America/La_Paz')::date + 2 + time '10:00') at time zone 'America/La_Paz';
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
  insert into public.favorite_services (service_id) values (service_id_to_test);
  if not exists (select 1 from public.favorite_services where service_id = service_id_to_test) then
    raise exception 'No se guardó el favorito';
  end if;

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
  insert into public.requests (service_id, description) values (service_id_to_test, 'Solicitud cotizada')
    returning id into quoted_request;
  insert into public.request_messages (request_id, body) values (quoted_request, 'Consulta del cliente');

  update public.requests set status = 'accepted' where id = accepted_request;
  get diagnostics affected = row_count;
  if affected <> 0 then raise exception 'El cliente cambió el estado de su solicitud'; end if;

  perform set_config('request.jwt.claim.sub', outsider_id::text, true);
  if exists (select 1 from public.favorite_services) or exists (select 1 from public.request_notifications) then
    raise exception 'Un tercero vio actividad privada';
  end if;
  if exists (select 1 from public.requests where id in (accepted_request, rejected_request)) then
    raise exception 'Un tercero accedió a las solicitudes';
  end if;

  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  if not exists (select 1 from public.request_notifications where request_id = quoted_request and event = 'message') then
    raise exception 'El proveedor no recibió la notificación del mensaje';
  end if;
  update public.request_notifications set read_at = now() where read_at is null;
  if exists (select 1 from public.request_notifications where read_at is null) then
    raise exception 'No se marcaron las notificaciones propias';
  end if;
  update public.services set publication_state = 'paused' where id = service_id_to_test;
  perform public.offer_request_quote(quoted_request, 50, 20, 'Inspección', 'Un día', appointment);
  select id into strict quote_id from public.request_quotes where request_id = quoted_request;
  perform set_config('request.jwt.claim.sub', outsider_id::text, true);
  if exists (select 1 from public.services where id = service_id_to_test)
    or exists (select 1 from public.request_quotes where id = quote_id)
    or exists (select 1 from public.request_messages where request_id = quoted_request) then
    raise exception 'Un tercero vio datos privados o una publicación pausada';
  end if;
  perform set_config('request.jwt.claim.sub', client_id::text, true);
  if not exists (select 1 from public.services where id = service_id_to_test) then
    raise exception 'El cliente perdió acceso a su servicio pausado';
  end if;
  perform public.answer_request_quote(quote_id, 'changes', 'Ajustar el alcance');
  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  perform public.offer_request_quote(quoted_request, 60, 20, 'Inspección y diagnóstico', 'Dos días', appointment);
  select id into strict quote_id from public.request_quotes where request_id = quoted_request and response = 'offered';
  perform set_config('request.jwt.claim.sub', client_id::text, true);
  perform public.answer_request_quote(quote_id, 'accepted', 'De acuerdo');
  if not exists (select 1 from public.requests where id = quoted_request and status = 'accepted') then
    raise exception 'Aceptar una cotización no actualizó la solicitud';
  end if;
  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  begin
    update public.requests set status = 'completed' where id = accepted_request;
    raise exception 'Se permitió completar sin aceptar';
  exception when raise_exception then
    if sqlerrm <> 'El cambio de estado no está permitido' then raise; end if;
  end;

  update public.requests set status = 'accepted' where id = accepted_request;
  insert into public.provider_hours (weekday, opens_minute, closes_minute)
    values (extract(isodow from appointment at time zone 'America/La_Paz')::smallint, 540, 720);
  insert into public.provider_days_off (day) values ((appointment at time zone 'America/La_Paz')::date);
  begin
    perform public.advance_service_request(accepted_request, 'propose', appointment);
    raise exception 'Se aceptó una propuesta en un día bloqueado';
  exception when raise_exception then
    if sqlerrm <> 'El horario está fuera de la disponibilidad del proveedor' then raise; end if;
  end;
  delete from public.provider_days_off where day = (appointment at time zone 'America/La_Paz')::date;
  begin
    perform public.advance_service_request(accepted_request, 'propose', appointment - interval '2 hours');
    raise exception 'Se aceptó una propuesta antes de abrir';
  exception when raise_exception then
    if sqlerrm <> 'El horario está fuera de la disponibilidad del proveedor' then raise; end if;
  end;
  perform public.advance_service_request(accepted_request, 'propose', appointment);
  perform set_config('request.jwt.claim.sub', client_id::text, true);
  perform public.advance_service_request(accepted_request, 'confirm_appointment', appointment);
  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  perform public.advance_service_request(accepted_request, 'propose', appointment + interval '1 hour');
  perform set_config('request.jwt.claim.sub', client_id::text, true);
  perform public.advance_service_request(accepted_request, 'confirm_appointment', appointment + interval '1 hour');
  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  perform public.advance_service_request(quoted_request, 'propose', appointment + interval '1 hour');
  perform set_config('request.jwt.claim.sub', client_id::text, true);
  begin
    perform public.advance_service_request(quoted_request, 'confirm_appointment', appointment + interval '1 hour');
    raise exception 'Se permitió reservar dos citas a la misma hora';
  exception when raise_exception then
    if sqlerrm <> 'El proveedor ya tiene una cita a esa hora' then raise; end if;
  end;
  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  perform public.advance_service_request(accepted_request, 'start');
  perform public.advance_service_request(accepted_request, 'deliver', note => 'Primera entrega');
  begin
    perform public.advance_service_request(accepted_request, 'confirm_delivery');
    raise exception 'El proveedor confirmó su propia entrega';
  exception when raise_exception then
    if sqlerrm <> 'Todavía no hay una entrega para confirmar' then raise; end if;
  end;
  perform set_config('request.jwt.claim.sub', client_id::text, true);
  perform public.advance_service_request(accepted_request, 'request_corrections', note => 'Ajustar informe');
  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  perform public.advance_service_request(accepted_request, 'deliver', note => 'Informe corregido');
  perform set_config('request.jwt.claim.sub', client_id::text, true);
  perform public.advance_service_request(accepted_request, 'confirm_delivery');
  perform public.publish_service_review(accepted_request, 4::smallint, 'Buen trabajo');
  perform public.publish_service_review(accepted_request, 5::smallint, 'Informe completo');
  if (select count(id) from public.service_reviews where service_id = service_id_to_test) <> 1
    or not exists (select id from public.service_reviews where service_id = service_id_to_test and rating = 5) then
    raise exception 'La edición duplicó la reseña o perdió la calificación';
  end if;
  perform set_config('request.jwt.claim.sub', owner_id::text, true);
  begin
    perform public.publish_service_review(accepted_request, 5::smallint, 'Reseña del proveedor');
    raise exception 'El proveedor reseñó su propio trabajo';
  exception when raise_exception then
    if sqlerrm <> 'Solo el cliente puede reseñar un trabajo cuya entrega confirmó' then raise; end if;
  end;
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
  if not exists (
    select 1 from public.requests
    where id = accepted_request
      and jsonb_array_length(status_history) = 2
      and status_history->0->>'status' = 'accepted'
      and status_history->1->>'status' = 'completed'
      and (status_history->1->>'at')::timestamptz = status_changed_at
      and scheduled_at = appointment + interval '1 hour'
      and jsonb_array_length(work_history) = 9
  ) or not exists (
    select 1 from public.requests
    where id = rejected_request
      and jsonb_array_length(status_history) = 1
      and status_history->0->>'status' = 'rejected'
  ) then
    raise exception 'No se registraron correctamente las transiciones';
  end if;
  begin
    update public.requests set status_history = '[]'::jsonb
      where id = accepted_request;
    raise exception 'El cliente pudo alterar el historial';
  exception when insufficient_privilege then null;
  end;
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
