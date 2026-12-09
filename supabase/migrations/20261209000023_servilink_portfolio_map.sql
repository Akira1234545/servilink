begin;
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('servilink-service-photos', 'servilink-service-photos', true, 5242880,
  array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

create policy servilink_photo_upload on storage.objects for insert to authenticated
  with check (bucket_id = 'servilink-service-photos' and
    (storage.foldername(name))[1] = (select auth.uid())::text);
create policy servilink_photo_owner_read on storage.objects for select to authenticated
  using (bucket_id = 'servilink-service-photos' and
    (storage.foldername(name))[1] = (select auth.uid())::text);
create policy servilink_photo_owner_delete on storage.objects for delete to authenticated
  using (bucket_id = 'servilink-service-photos' and
    (storage.foldername(name))[1] = (select auth.uid())::text);

alter table public.services add column service_mode text not null default 'unspecified'
  check (service_mode in ('unspecified','onsite','remote','hybrid'));
grant insert (service_mode), update (service_mode) on public.services to authenticated;
commit;
