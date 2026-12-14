-- Planning des commerciaux : structure et sécurité de la base.
-- À exécuter une seule fois dans Supabase > SQL Editor, sur un projet neuf.
-- Aucune donnée personnelle ici : l'équipe et le planning sont chargés par un second script, gardé hors du dépôt.

-- 1. Membres autorisés à se connecter (role = 'admin' pour les responsables)
create table if not exists public.members (
  email text primary key check (email = lower(email)),
  name text not null default '',
  role text not null default 'member' check (role in ('member', 'admin')),
  created_at timestamptz not null default now()
);

-- 2. Documents du planning : cells/<personne>_<date>, leaves/<id>, requests/<id>, settings/main, settings/team
create table if not exists public.docs (
  path text primary key check (path ~ '^(cells|leaves|requests|settings)/[A-Za-z0-9_.:@+~-]+$'),
  data jsonb not null,
  updated_at timestamptz not null default now(),
  updated_by text not null default ''
);

create or replace function public.touch_doc() returns trigger
language plpgsql set search_path = public as $$
begin
  new.updated_at := now();
  new.updated_by := lower(coalesce(auth.jwt() ->> 'email', ''));
  return new;
end $$;

drop trigger if exists docs_touch on public.docs;
create trigger docs_touch before insert or update on public.docs
  for each row execute function public.touch_doc();

-- 3. Fonctions de contrôle d'accès
create or replace function public.my_email() returns text
language sql stable set search_path = public as $$
  select lower(coalesce(auth.jwt() ->> 'email', ''))
$$;

create or replace function public.is_member() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.members where email = public.my_email())
$$;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.members where email = public.my_email() and role = 'admin')
$$;

-- Permet à l'écran de connexion de refuser une adresse inconnue sans envoyer d'e-mail
create or replace function public.email_allowed(e text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.members where email = lower(trim(e)))
$$;
revoke all on function public.email_allowed(text) from public;
grant execute on function public.email_allowed(text) to anon, authenticated;

-- Qui peut écrire quoi :
--   cells, leaves : tout membre ;
--   requests : un membre crée ou retire sa propre demande en attente, un responsable décide ;
--   settings : responsables seulement.
create or replace function public.can_write_doc(p text, d jsonb) returns boolean
language sql stable set search_path = public as $$
  select public.is_member() and (
    split_part(p, '/', 1) in ('cells', 'leaves')
    or (split_part(p, '/', 1) = 'requests'
        and (public.is_admin() or (d ->> 'st' = 'att' and lower(d ->> 'by') = public.my_email())))
    or (split_part(p, '/', 1) = 'settings' and public.is_admin())
  )
$$;

-- 4. Règles de sécurité (RLS)
alter table public.members enable row level security;
alter table public.docs enable row level security;

drop policy if exists members_read on public.members;
drop policy if exists members_insert on public.members;
drop policy if exists members_update on public.members;
drop policy if exists members_delete on public.members;
create policy members_read on public.members for select to authenticated using (public.is_member());
create policy members_insert on public.members for insert to authenticated with check (public.is_admin());
create policy members_update on public.members for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy members_delete on public.members for delete to authenticated using (public.is_admin() and email <> public.my_email());

drop policy if exists docs_read on public.docs;
drop policy if exists docs_insert on public.docs;
drop policy if exists docs_update on public.docs;
drop policy if exists docs_delete on public.docs;
create policy docs_read on public.docs for select to authenticated using (public.is_member());
create policy docs_insert on public.docs for insert to authenticated with check (public.can_write_doc(path, data));
create policy docs_update on public.docs for update to authenticated using (public.can_write_doc(path, data)) with check (public.can_write_doc(path, data));
create policy docs_delete on public.docs for delete to authenticated using (public.can_write_doc(path, data));

grant select, insert, update, delete on public.docs to authenticated;
grant select, insert, update, delete on public.members to authenticated;
revoke all on public.docs from anon;
revoke all on public.members from anon;

-- 5. Mises à jour en direct entre les écrans ouverts
do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'docs') then
    alter publication supabase_realtime add table public.docs;
  end if;
end $$;
