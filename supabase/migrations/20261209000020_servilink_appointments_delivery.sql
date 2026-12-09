begin;

alter table public.requests
  add column proposed_at timestamptz,
  add column started_at timestamptz,
  add column delivered_at timestamptz,
  add column work_history jsonb not null default '[]'::jsonb,
  add column delivery_summary text check (char_length(delivery_summary) <= 1500),
  add column delivery_feedback text check (char_length(delivery_feedback) <= 1500);

revoke update (scheduled_at) on public.requests from authenticated;

create function public.advance_service_request(target uuid, action text,
  appointment timestamptz default null, note text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare
  request_row public.requests%rowtype;
  provider_id uuid;
  actor uuid := auth.uid();
begin
  select * into request_row from public.requests where id = target for update;
  if not found or actor is null or request_row.status <> 'accepted' then
    raise exception 'La solicitud ya no está disponible para esta acción';
  end if;
  select professional_id into provider_id from public.services where id = request_row.service_id;

  case action
    when 'propose' then
      if actor <> provider_id or request_row.started_at is not null
        or appointment is null or appointment <= now()
        or appointment is not distinct from request_row.scheduled_at then
        raise exception 'Elige otro horario futuro antes de iniciar el servicio';
      end if;
      update public.requests set proposed_at = appointment where id = target;
    when 'confirm_appointment' then
      if actor <> request_row.client_id or appointment is null or appointment <= now()
        or appointment is distinct from request_row.proposed_at then
        raise exception 'La propuesta cambió o ya venció';
      end if;
      perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(provider_id::text, 0));
      if exists (
        select 1 from public.requests r join public.services s on s.id = r.service_id
        where s.professional_id = provider_id and r.id <> target
          and r.status = 'accepted' and r.scheduled_at = appointment
      ) then
        raise exception 'El proveedor ya tiene una cita a esa hora';
      end if;
      update public.requests set scheduled_at = appointment, proposed_at = null where id = target;
    when 'decline_appointment' then
      if actor <> request_row.client_id or appointment is null
        or appointment is distinct from request_row.proposed_at then
        raise exception 'La propuesta cambió';
      end if;
      update public.requests set proposed_at = null where id = target;
    when 'start' then
      if actor <> provider_id or request_row.scheduled_at is null
        or request_row.started_at is not null or request_row.proposed_at is not null then
        raise exception 'Confirma la cita antes de iniciar el trabajo';
      end if;
      update public.requests set started_at = now() where id = target;
    when 'deliver' then
      if actor <> provider_id or request_row.started_at is null or request_row.delivered_at is not null
        or coalesce(char_length(btrim(note)), 0) not between 1 and 1500 then
        raise exception 'Registra el inicio y describe el trabajo entregado';
      end if;
      update public.requests set delivered_at = now(), delivery_summary = btrim(note),
        delivery_feedback = null where id = target;
    when 'request_corrections' then
      if actor <> request_row.client_id or request_row.delivered_at is null
        or coalesce(char_length(btrim(note)), 0) not between 1 and 1500 then
        raise exception 'Describe los ajustes de una entrega pendiente';
      end if;
      update public.requests set delivered_at = null, delivery_feedback = btrim(note) where id = target;
    when 'confirm_delivery' then
      if actor <> request_row.client_id or request_row.delivered_at is null then
        raise exception 'Todavía no hay una entrega para confirmar';
      end if;
      update public.requests set status = 'completed' where id = target;
    else
      raise exception 'Acción no disponible';
  end case;
  update public.requests set work_history = work_history || jsonb_build_array(
    jsonb_build_object('action', action, 'at', now(), 'appointment', appointment,
      'note', case when action in ('deliver', 'request_corrections') then btrim(note) end)
  ) where id = target;
end;
$$;
revoke all on function public.advance_service_request(uuid,text,timestamptz,text) from public, anon;
grant execute on function public.advance_service_request(uuid,text,timestamptz,text) to authenticated;

create or replace function public.check_request_transition() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.status = old.status then
    if new.scheduled_at is distinct from old.scheduled_at and (
      old.status <> 'accepted' or new.scheduled_at is null or new.scheduled_at <= now()
    ) then
      raise exception 'Solo se puede programar una solicitud aceptada para una fecha futura';
    end if;
    return new;
  end if;

  if not ((old.status = 'pending' and new.status in ('accepted','rejected'))
      or (old.status = 'accepted' and new.status = 'completed')) then
    raise exception 'El cambio de estado no está permitido';
  end if;
  if new.status = 'completed' and (old.delivered_at is null or old.client_id is distinct from auth.uid()) then
    raise exception 'El cliente debe confirmar la entrega';
  end if;
  new.status_changed_at = now();
  new.status_history = old.status_history;
  if new.status_history = '[]'::jsonb and old.status <> 'pending' then
    new.status_history = jsonb_build_array(jsonb_build_object('status', old.status, 'at', old.status_changed_at));
  end if;
  new.status_history = new.status_history || jsonb_build_array(jsonb_build_object('status', new.status, 'at', new.status_changed_at));
  return new;
end;
$$;

commit;
