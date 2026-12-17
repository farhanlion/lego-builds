-- Run once in a NEW dedicated Supabase project, before accepting signups.
begin;
create schema if not exists private;
revoke all on schema private from public;
create table private.first_admin (singleton boolean primary key default true check(singleton), user_id uuid not null);
create table public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 username text unique not null check(username ~ '^[a-z0-9_]{3,40}$'),
 role text not null default 'member' check(role in ('admin','member')),
 created_at timestamptz not null default now()
);
create function private.new_user() returns trigger language plpgsql security definer set search_path='' as $$
declare handle text; assigned_role text := 'member';
begin
  insert into private.first_admin(singleton,user_id) values(true,new.id) on conflict do nothing;
  if exists(select 1 from private.first_admin where user_id=new.id) then assigned_role := 'admin'; end if;
  handle := left(regexp_replace(lower(coalesce(new.raw_user_meta_data->>'username','builder')), '[^a-z0-9_]', '', 'g'), 23);
  if length(handle)<3 then handle := 'builder'; end if;
  insert into public.profiles(id,username,role) values(new.id,handle,assigned_role) on conflict(username) do nothing;
  if not found then
    insert into public.profiles(id,username,role) values(new.id,'b_'||replace(new.id::text,'-',''),assigned_role);
  end if;
  return new;
end $$;
revoke all on function private.new_user() from public;
create trigger lego_new_user after insert on auth.users for each row execute function private.new_user();
create table public.builds (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.profiles(id) on delete cascade,
 title text not null check(length(trim(title)) between 1 and 100),
 caption text not null default '' check(length(caption)<=2000),
 category text not null check(category in ('Architecture','Vehicles','Space','Fantasy','Technic','Other')),
 photo_path text not null check(length(photo_path)<=200 and photo_path like user_id::text||'/%'),
 created_at timestamptz not null default now()
);
create table public.comments (
 id uuid primary key default gen_random_uuid(), build_id uuid not null references public.builds(id) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade,
 body text not null check(length(trim(body)) between 1 and 1000), created_at timestamptz not null default now()
);
create table public.build_reactions (
 build_id uuid references public.builds(id) on delete cascade, user_id uuid references public.profiles(id) on delete cascade,
 emoji text check(emoji in ('❤️','🔥','🤩','👏','😂')), primary key(build_id,user_id,emoji)
);
create table public.comment_reactions (
 comment_id uuid references public.comments(id) on delete cascade, user_id uuid references public.profiles(id) on delete cascade,
 emoji text check(emoji in ('❤️','🔥','🤩','👏','😂')), primary key(comment_id,user_id,emoji)
);
create index builds_user_idx on public.builds(user_id);
create index builds_created_idx on public.builds(created_at desc);
create index comments_build_idx on public.comments(build_id,created_at);
create index comments_user_idx on public.comments(user_id);
create index build_reactions_user_idx on public.build_reactions(user_id);
create index comment_reactions_user_idx on public.comment_reactions(user_id);
alter table public.profiles enable row level security;
alter table public.builds enable row level security;
alter table public.comments enable row level security;
alter table public.build_reactions enable row level security;
alter table public.comment_reactions enable row level security;
revoke all on public.profiles,public.builds,public.comments,public.build_reactions,public.comment_reactions from anon,authenticated;
grant select on public.profiles,public.builds,public.comments,public.build_reactions,public.comment_reactions to anon,authenticated;
grant insert,delete on public.builds,public.comments,public.build_reactions,public.comment_reactions to authenticated;
create policy profiles_read on public.profiles for select using(true);
create policy builds_read on public.builds for select using(true);
create policy builds_add on public.builds for insert to authenticated with check(user_id=(select auth.uid()));
create policy builds_delete on public.builds for delete to authenticated using(user_id=(select auth.uid()) or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));
create policy comments_read on public.comments for select using(true);
create policy comments_add on public.comments for insert to authenticated with check(user_id=(select auth.uid()));
create policy comments_delete on public.comments for delete to authenticated using(user_id=(select auth.uid()) or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));
create policy br_read on public.build_reactions for select using(true);
create policy br_add on public.build_reactions for insert to authenticated with check(user_id=(select auth.uid()));
create policy br_delete on public.build_reactions for delete to authenticated using(user_id=(select auth.uid()));
create policy cr_read on public.comment_reactions for select using(true);
create policy cr_add on public.comment_reactions for insert to authenticated with check(user_id=(select auth.uid()));
create policy cr_delete on public.comment_reactions for delete to authenticated using(user_id=(select auth.uid()));
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('lego-photos','lego-photos',true,10485760,array['image/jpeg','image/png','image/webp','image/gif']);
create policy lego_upload on storage.objects for insert to authenticated with check(bucket_id='lego-photos' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy lego_storage_read on storage.objects for select to authenticated using(bucket_id='lego-photos' and ((storage.foldername(name))[1]=(select auth.uid())::text or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin')));
create policy lego_storage_delete on storage.objects for delete to authenticated using(bucket_id='lego-photos' and ((storage.foldername(name))[1]=(select auth.uid())::text or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin')));
commit;
