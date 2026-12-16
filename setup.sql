-- O Nosso Universo: executar no SQL Editor de um projeto Supabase dedicado.
-- Executar uma vez. Não publicar os dados das contas no GitHub.
begin;
create table public.album_members (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 60)
);
create table public.memories (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null default auth.uid() references auth.users(id),
  title text not null check (char_length(title) between 1 and 100),
  memory_date date not null,
  description text not null default '' check (char_length(description) <= 3000),
  photos text[] not null default '{}' check (cardinality(photos) between 0 and 6),
  favorite boolean not null default false,
  created_at timestamptz not null default now()
);
create table public.memory_comments (
  id uuid primary key default gen_random_uuid(),
  memory_id uuid not null references public.memories(id) on delete cascade,
  author_id uuid not null default auth.uid() references auth.users(id),
  body text not null check (char_length(body) between 1 and 500),
  created_at timestamptz not null default now()
);
create index on public.memories (memory_date desc, created_at desc);
create index on public.memory_comments (memory_id, created_at);
alter table public.album_members enable row level security;
alter table public.memories enable row level security;
alter table public.memory_comments enable row level security;
revoke all on public.album_members, public.memories, public.memory_comments from public, anon, authenticated;
grant select on public.album_members to authenticated;
grant select, insert, delete on public.memories to authenticated;
grant update (title, memory_date, description, photos, favorite) on public.memories to authenticated;
grant select, insert, delete on public.memory_comments to authenticated;
-- Apenas membros autorizados podem consultar os nomes dos membros.
-- A função verifica só o próprio utilizador, evitando recursão nas políticas.
create function public.is_album_member() returns boolean language sql stable security definer set search_path = '' as $$
  select exists(select 1 from public.album_members where user_id = (select auth.uid()));
$$;
revoke all on function public.is_album_member() from public, anon, authenticated;
grant execute on function public.is_album_member() to authenticated;
create policy album_members_read on public.album_members for select to authenticated using ((select public.is_album_member()));
create policy memories_read on public.memories for select to authenticated using ((select public.is_album_member()));
create policy memories_insert on public.memories for insert to authenticated with check ((select public.is_album_member()) and author_id = (select auth.uid()));
create policy memories_update on public.memories for update to authenticated using ((select public.is_album_member())) with check ((select public.is_album_member()));
create policy memories_delete on public.memories for delete to authenticated using ((select public.is_album_member()));
create policy comments_read on public.memory_comments for select to authenticated using ((select public.is_album_member()));
create policy comments_insert on public.memory_comments for insert to authenticated with check ((select public.is_album_member()) and author_id = (select auth.uid()));
create policy comments_delete on public.memory_comments for delete to authenticated using ((select public.is_album_member()) and author_id = (select auth.uid()));
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('couple-photos', 'couple-photos', false, 5242880, array['image/jpeg','image/png','image/webp','image/gif','image/avif']);
create policy couple_photos_read on storage.objects for select to authenticated using (bucket_id = 'couple-photos' and (select public.is_album_member()));
create policy couple_photos_insert on storage.objects for insert to authenticated with check (bucket_id = 'couple-photos' and (select public.is_album_member()) and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy couple_photos_delete on storage.objects for delete to authenticated using (bucket_id = 'couple-photos' and (select public.is_album_member()));
commit;
