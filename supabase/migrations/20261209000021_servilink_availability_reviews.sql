begin;

create table public.provider_hours (
  provider_id uuid not null default auth.uid() references public.profiles on delete cascade,
  weekday smallint not null check (weekday between 1 and 7),
  opens_minute smallint not null check (opens_minute between 0 and 1439),
  closes_minute smallint not null check (closes_minute between 1 and 1440 and closes_minute > opens_minute),
  primary key (provider_id, weekday)
);
create table public.provider_days_off (
  provider_id uuid not null default auth.uid() references public.profiles on delete cascade,
  day date not null,
  primary key (provider_id, day)
);
alter table public.provider_hours enable row level security;
alter table public.provider_days_off enable row level security;
revoke all on public.provider_hours, public.provider_days_off from anon, authenticated;
grant select, insert, update, delete on public.provider_hours, public.provider_days_off to authenticated;
create policy own_hours on public.provider_hours for all to authenticated
  using (provider_id = (select auth.uid())) with check (provider_id = (select auth.uid()));
create policy own_days_off on public.provider_days_off for all to authenticated
  using (provider_id = (select auth.uid())) with check (provider_id = (select auth.uid()));

create function servilink_private.check_provider_availability() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  provider uuid;
  appointment timestamptz;
  local_time timestamp;
  weekday_number int;
  minute_number int;
begin
  appointment := case
    when new.scheduled_at is distinct from old.scheduled_at then new.scheduled_at
    when new.proposed_at is distinct from old.proposed_at then new.proposed_at
  end;
  if appointment is null then return new; end if;
  select professional_id into provider from public.services where id = new.service_id;
  local_time := appointment at time zone 'America/La_Paz';
  weekday_number := extract(isodow from local_time);
  minute_number := extract(hour from local_time) * 60 + extract(minute from local_time);
  if exists (select 1 from public.provider_days_off where provider_id = provider and day = local_time::date)
    or (exists (select 1 from public.provider_hours where provider_id = provider)
      and not exists (select 1 from public.provider_hours
        where provider_id = provider and weekday = weekday_number
          and minute_number >= opens_minute and minute_number < closes_minute)) then
    raise exception 'El horario está fuera de la disponibilidad del proveedor';
  end if;
  return new;
end;
$$;
revoke all on function servilink_private.check_provider_availability() from public;
create trigger check_provider_availability before update of proposed_at, scheduled_at on public.requests
  for each row execute function servilink_private.check_provider_availability();

create table public.service_reviews (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null unique references public.requests on delete cascade,
  service_id uuid not null references public.services on delete restrict,
  rating smallint not null check (rating between 1 and 5),
  comment text not null default '' check (char_length(comment) <= 1000),
  created_at timestamptz not null default now()
);
create index on public.service_reviews (service_id, created_at desc);
alter table public.service_reviews enable row level security;
revoke all on public.service_reviews from anon, authenticated;
grant select (id, service_id, rating, comment, created_at) on public.service_reviews to authenticated;
create policy reviews_read on public.service_reviews for select to authenticated
  using (exists (select 1 from public.services where id = service_id));

create function public.publish_service_review(target uuid, stars smallint, review_text text)
returns void language plpgsql security definer set search_path = '' as $$
declare service_key uuid;
begin
  select service_id into service_key from public.requests
    where id = target and client_id = auth.uid() and status = 'completed' and delivered_at is not null;
  if not found then raise exception 'Solo el cliente puede reseñar un trabajo cuya entrega confirmó'; end if;
  insert into public.service_reviews(request_id, service_id, rating, comment)
    values (target, service_key, stars, coalesce(btrim(review_text), ''))
  on conflict (request_id) do update set rating = excluded.rating, comment = excluded.comment;
end;
$$;
revoke all on function public.publish_service_review(uuid,smallint,text) from public, anon;
grant execute on function public.publish_service_review(uuid,smallint,text) to authenticated;

commit;
