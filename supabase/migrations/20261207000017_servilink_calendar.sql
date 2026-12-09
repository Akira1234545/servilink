begin;

alter table public.requests add column if not exists scheduled_at timestamptz;
grant update (scheduled_at) on public.requests to authenticated;

create or replace function public.check_request_transition() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.scheduled_at is distinct from old.scheduled_at then
    if old.status <> 'accepted' or new.status <> 'accepted'
      or new.scheduled_at is null or new.scheduled_at <= now() then
      raise exception 'Solo se puede programar una solicitud aceptada para una fecha futura';
    end if;
    return new;
  end if;

  if not ((old.status = 'pending' and new.status in ('accepted','rejected'))
      or (old.status = 'accepted' and new.status = 'completed')) then
    raise exception 'El cambio de estado no está permitido';
  end if;
  new.status_changed_at = now();
  new.status_history = old.status_history;
  if new.status_history = '[]'::jsonb and old.status <> 'pending' then
    new.status_history = jsonb_build_array(
      jsonb_build_object('status', old.status, 'at', old.status_changed_at)
    );
  end if;
  new.status_history = new.status_history || jsonb_build_array(
    jsonb_build_object('status', new.status, 'at', new.status_changed_at)
  );
  return new;
end;
$$;

commit;
