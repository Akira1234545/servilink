alter table public.services
  add column if not exists features text not null default '' check (char_length(features) <= 1200),
  add column if not exists photo_urls text[] not null default '{}' check (
    cardinality(photo_urls) <= 5
    and array_position(photo_urls, null) is null
    and char_length(array_to_string(photo_urls, '')) <= 5000
    and array_to_string(photo_urls, E'\n') ~ E'^(https://[^[:space:]]+(\nhttps://[^[:space:]]+)*)?$'
  );

alter table public.requests
  add column if not exists status_history jsonb not null default '[]'::jsonb;

grant insert (features, photo_urls), update (features, photo_urls)
  on public.services to authenticated;

create or replace function public.check_request_transition() returns trigger
language plpgsql set search_path = '' as $$
begin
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
