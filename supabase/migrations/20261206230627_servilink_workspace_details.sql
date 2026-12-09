alter table public.profiles
  add column if not exists specialty text not null default '' check (char_length(specialty) <= 90),
  add column if not exists coverage_area text not null default '' check (char_length(coverage_area) <= 120);

alter table public.services
  add column if not exists service_area text not null default '' check (char_length(service_area) <= 120),
  add column if not exists availability text not null default '' check (char_length(availability) <= 160);

alter table public.requests
  add column if not exists preferred_time text not null default '' check (char_length(preferred_time) <= 120),
  add column if not exists priority text not null default 'normal' check (priority in ('normal', 'urgent')),
  add column if not exists status_changed_at timestamptz;

grant update (specialty, coverage_area) on public.profiles to authenticated;
grant insert (service_area, availability), update (service_area, availability) on public.services to authenticated;
grant insert (preferred_time, priority) on public.requests to authenticated;

create or replace function public.check_request_transition() returns trigger
language plpgsql set search_path = '' as $$
begin
  if not ((old.status = 'pending' and new.status in ('accepted','rejected'))
      or (old.status = 'accepted' and new.status = 'completed')) then
    raise exception 'El cambio de estado no está permitido';
  end if;
  new.status_changed_at = now();
  return new;
end;
$$;
