begin;

create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  full_name text not null default '' check (char_length(full_name) <= 100),
  description text not null default '' check (char_length(description) <= 1000),
  created_at timestamptz not null default now()
);

create table public.categories (
  id bigint generated always as identity primary key,
  name text not null unique
);

create table public.services (
  id uuid primary key default gen_random_uuid(),
  professional_id uuid not null references public.profiles on delete cascade,
  category_id bigint not null references public.categories,
  title text not null check (char_length(trim(title)) between 1 and 100),
  description text not null check (char_length(trim(description)) between 1 and 1500),
  price numeric(10,2) check (price >= 0 and price < 100000000),
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  created_at timestamptz not null default now()
);

create table public.requests (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null default auth.uid() references public.profiles on delete cascade,
  service_id uuid not null references public.services on delete restrict,
  description text not null check (char_length(trim(description)) between 1 and 1000),
  status text not null default 'pending' check (status in ('pending','accepted','rejected','completed')),
  created_at timestamptz not null default now()
);

create index on public.services (professional_id);
create index on public.services (category_id);
create index on public.requests (client_id);
create index on public.requests (service_id);

alter table public.profiles enable row level security;
alter table public.categories enable row level security;
alter table public.services enable row level security;
alter table public.requests enable row level security;

revoke all on public.profiles, public.categories, public.services, public.requests from anon, authenticated;
grant select on public.profiles, public.categories, public.services, public.requests to authenticated;
grant insert (id, full_name, description), update (full_name, description) on public.profiles to authenticated;
grant insert (professional_id, category_id, title, description, price, latitude, longitude),
  update (category_id, title, description, price, latitude, longitude), delete on public.services to authenticated;
grant insert (service_id, description), update (status) on public.requests to authenticated;

create policy profiles_read on public.profiles for select to authenticated using (true);
create policy profiles_create on public.profiles for insert to authenticated with check (id = (select auth.uid()));
create policy profiles_edit on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));
create policy categories_read on public.categories for select to authenticated using (true);
create policy services_read on public.services for select to authenticated using (true);
create policy services_create on public.services for insert to authenticated with check (professional_id = (select auth.uid()));
create policy services_edit on public.services for update to authenticated
  using (professional_id = (select auth.uid())) with check (professional_id = (select auth.uid()));
create policy services_delete on public.services for delete to authenticated using (professional_id = (select auth.uid()));
create policy requests_read on public.requests for select to authenticated using (
  client_id = (select auth.uid()) or exists (
    select 1 from public.services s where s.id = service_id and s.professional_id = (select auth.uid())
  )
);
create policy requests_create on public.requests for insert to authenticated with check (
  client_id = (select auth.uid()) and status = 'pending' and exists (
    select 1 from public.services s where s.id = service_id and s.professional_id <> (select auth.uid())
  )
);
create policy requests_edit on public.requests for update to authenticated using (
  exists (select 1 from public.services s where s.id = service_id and s.professional_id = (select auth.uid()))
) with check (
  exists (select 1 from public.services s where s.id = service_id and s.professional_id = (select auth.uid()))
);

create function public.check_request_transition() returns trigger
language plpgsql set search_path = '' as $$
begin
  if not ((old.status = 'pending' and new.status in ('accepted','rejected'))
      or (old.status = 'accepted' and new.status = 'completed')) then
    raise exception 'El cambio de estado no está permitido';
  end if;
  return new;
end;
$$;
create trigger check_request_transition before update on public.requests
for each row execute function public.check_request_transition();

insert into public.categories (name) values
  ('Electricidad'), ('Plomería'), ('Carpintería'), ('Limpieza'), ('Reparaciones'), ('Jardinería');
commit;
