begin;
do $demo$
declare
  account_a uuid;
  account_b uuid;
  provider uuid;
  customer uuid;
  service_key uuid;
  request_key uuid;
  quote_key uuid;
  item record;
  slot timestamptz;
begin
  select professional_id into strict account_a from public.services where title = 'Diagnóstico de iluminación — prueba A';
  select professional_id into strict account_b from public.services where title = 'Revisión de grifería — prueba B';
  if account_a = account_b then raise exception 'Las publicaciones deben pertenecer a cuentas distintas'; end if;

  for item in select * from (values
    (1, 'Electricidad', 'Revisión de tablero eléctrico', 'Revisión visual del tablero, identificación de circuitos y recomendaciones de mantenimiento.', 120, 'Centro · Plaza 14 de Septiembre', -17.39373, -66.15691, 'completed', 'Se requiere identificar dos circuitos sin rotular en una oficina.'),
    (2, 'Plomería', 'Diagnóstico de fuga en lavaplatos', 'Inspección de conexiones y sifón. Incluye diagnóstico y propuesta de reparación.', 85, 'Zona de Plaza Quintanilla', -17.381, -66.151, 'scheduled', 'Hay humedad en el mueble bajo el lavaplatos al usar el grifo.'),
    (3, 'Carpintería', 'Ajuste de puertas y bisagras', 'Ajuste de bisagras, alineación de puertas y evaluación de herrajes.', 150, 'Centro · Plaza 14 de Septiembre', -17.39373, -66.15691, 'revision', 'Dos puertas de un mueble rozan en el borde y una bisagra está floja.'),
    (4, 'Limpieza', 'Limpieza después de una mudanza', 'Limpieza de pisos, cocina y baño. Se cotiza según superficie y condiciones.', 240, 'Zona de Plaza Quintanilla', -17.381, -66.151, 'pending', 'Departamento vacío de dos dormitorios. Solicito detalle de lo que incluye.'),
    (5, 'Reparaciones', 'Diagnóstico de laptop con sobrecalentamiento', 'Revisión de ventilación, temperatura y estado del equipo. Diagnóstico previo a cualquier reemplazo.', 100, 'Centro · Plaza 14 de Septiembre', -17.39373, -66.15691, 'adjustment', 'La laptop se apaga cuando se usa durante más de una hora.'),
    (6, 'Jardinería', 'Mantenimiento de patio y macetas', 'Poda ligera, limpieza de macetas y recomendaciones de riego.', 130, 'Zona de Plaza Quintanilla', -17.381, -66.151, 'rejected', 'Solicito retiro de ramas de gran tamaño además del mantenimiento de macetas.'),
    (7, 'Electricidad', 'Revisión de luminarias en comercio', 'Inspección de luminarias interiores y diagnóstico de parpadeo.', 110, 'Centro · Plaza 14 de Septiembre', -17.39373, -66.15691, 'proposal', 'Tres luminarias parpadean al encenderlas. Se prefiere atender por la tarde.'),
    (8, 'Plomería', 'Cambio de grifería de baño', 'Retiro e instalación de grifería y comprobación de fugas.', 95, 'Zona de Plaza Quintanilla', -17.381, -66.151, 'delivery', 'Se compró una grifería y se solicita instalarla en el lavamanos.')
  ) as v(n, category, title, details, price, area, lat, lng, scenario, brief)
  loop
    provider := case when item.n % 2 = 1 then account_a else account_b end;
    customer := case when item.n % 2 = 1 then account_b else account_a end;
    service_key := md5('servilink-demo-cocha-service-' || item.n)::uuid;
    request_key := md5('servilink-demo-cocha-request-' || item.n)::uuid;
    if exists (select 1 from public.requests where id = request_key) then continue; end if;
    slot := ((now() at time zone 'America/La_Paz')::date + item.n + 1 + time '15:00') at time zone 'America/La_Paz';
    perform set_config('request.jwt.claim.sub', provider::text, true);
    insert into public.services(id, professional_id, category_id, title, description, price, latitude, longitude, service_area, service_mode, features)
      values (service_key, provider, (select id from public.categories where name = item.category),
        'Demo · ' || item.title, item.details || ' Ejemplo simulado para la presentación.', item.price,
        item.lat, item.lng, item.area, 'onsite', E'Diagnóstico inicial\nAlcance acordado en la cotización')
    on conflict (id) do nothing;

    perform set_config('request.jwt.claim.sub', customer::text, true);
    insert into public.requests(id, service_id, description, preferred_time, priority)
      values (request_key, service_key, 'Caso simulado · ' || item.brief, 'Tarde, a coordinar',
        case when item.n = 2 then 'urgent' else 'normal' end);

    if item.scenario = 'pending' then continue; end if;
    insert into public.request_messages(request_id, body)
      values (request_key, 'Demo · ¿Podrías confirmar qué incluye el servicio?');
    perform set_config('request.jwt.claim.sub', provider::text, true);

    if item.scenario = 'rejected' then
      insert into public.request_messages(request_id, body)
        values (request_key, 'Demo · La poda de ramas grandes queda fuera del alcance.');
      update public.requests set status = 'rejected' where id = request_key;
      continue;
    end if;

    perform public.offer_request_quote(request_key, item.price, 25, item.details, 'Una visita', now() + interval '10 days');
    select id into strict quote_key from public.request_quotes where request_id = request_key and response = 'offered';
    perform set_config('request.jwt.claim.sub', customer::text, true);

    if item.scenario in ('revision','adjustment') then
      perform public.answer_request_quote(quote_key, 'changes', 'Demo · Ya cuento con los materiales. ¿Puedes ajustar el importe?');
      if item.scenario = 'adjustment' then continue; end if;
      perform set_config('request.jwt.claim.sub', provider::text, true);
      perform public.offer_request_quote(request_key, item.price, 0, item.details || ' El cliente aporta los materiales.', 'Una visita', now() + interval '10 days');
      continue;
    end if;

    perform public.answer_request_quote(quote_key, 'accepted', 'Demo · De acuerdo con el alcance.');
    perform set_config('request.jwt.claim.sub', provider::text, true);
    perform public.advance_service_request(request_key, 'propose', slot);
    if item.scenario = 'proposal' then continue; end if;
    perform set_config('request.jwt.claim.sub', customer::text, true);
    perform public.advance_service_request(request_key, 'confirm_appointment', slot);
    if item.scenario = 'scheduled' then
      perform set_config('request.jwt.claim.sub', provider::text, true);
      perform public.advance_service_request(request_key, 'propose', slot + interval '1 hour');
      perform set_config('request.jwt.claim.sub', customer::text, true);
      perform public.advance_service_request(request_key, 'confirm_appointment', slot + interval '1 hour');
      continue;
    end if;

    perform set_config('request.jwt.claim.sub', provider::text, true);
    perform public.advance_service_request(request_key, 'start');
    perform public.advance_service_request(request_key, 'deliver', note => 'Demo · Trabajo realizado y comprobaciones registradas.');
    if item.scenario = 'delivery' then continue; end if;
    perform set_config('request.jwt.claim.sub', customer::text, true);
    perform public.advance_service_request(request_key, 'request_corrections', note => 'Demo · Añadir al informe el detalle de los circuitos revisados.');
    perform set_config('request.jwt.claim.sub', provider::text, true);
    perform public.advance_service_request(request_key, 'deliver', note => 'Demo · Informe actualizado con los circuitos identificados.');
    perform set_config('request.jwt.claim.sub', customer::text, true);
    perform public.advance_service_request(request_key, 'confirm_delivery');
    perform public.publish_service_review(request_key, 5::smallint, 'Demostración · El informe incluyó las correcciones solicitadas.');
  end loop;
end;
$demo$;
commit;

select r.status, count(*) as solicitudes,
  count(*) filter (where r.scheduled_at is not null) as con_cita,
  count(*) filter (where r.proposed_at is not null) as por_confirmar
from public.requests r join public.services s on s.id = r.service_id
where s.title like 'Demo · %' group by r.status order by r.status;
