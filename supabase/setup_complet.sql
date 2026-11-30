-- =====================================================================
-- ClassCheck — INSTALLATION COMPLÈTE sur un projet Supabase VIDE
-- Généré à partir de supabase/migrations/001 → 008 (dans l'ordre).
--
-- Utilisation : Supabase → SQL Editor → New query → coller TOUT ce fichier → Run.
-- Durée : quelques secondes. Le script est réexécutable.
-- Comptes de test créés (mot de passe Test1234!) :
--   directeur@ecole.tn, karim@ecole.tn, salma@ecole.tn,
--   ali@ecole.tn, sara@ecole.tn, omar@ecole.tn
-- ⚠ Contient des données de test : ne pas exécuter sur une base de production.
-- =====================================================================


-- #####################################################################
-- 001_tables.sql
-- #####################################################################
-- =====================================================================
-- ClassCheck — 001 : tables
-- À exécuter dans l'ordre (001 → 005) dans le SQL Editor de Supabase.
-- =====================================================================

create extension if not exists pgcrypto with schema extensions;

-- Date du jour à l'heure de Tunis (évite les décalages UTC autour de minuit).
create or replace function public.aujourdhui()
returns date language sql stable as $$
  select (now() at time zone 'Africa/Tunis')::date
$$;

-- ---------------------------------------------------------------------
-- Profils (1 ligne par compte auth.users)
-- ---------------------------------------------------------------------
create table if not exists public.profils (
  id              uuid primary key references auth.users(id) on delete cascade,
  nom             text not null,
  email           text,
  role            text not null default 'etudiant'
                  check (role in ('etudiant', 'enseignant', 'directeur')),
  classe          text,
  -- 5 embeddings de 192 valeurs concaténés (960 nombres). Jamais de photo.
  face_embedding  float8[],
  nb_captures     int not null default 0,
  actif           boolean not null default true,
  created_at      timestamptz not null default now(),
  constraint face_embedding_taille
    check (face_embedding is null or array_length(face_embedding, 1) = 960)
);

-- ---------------------------------------------------------------------
-- Cours et séances
-- ---------------------------------------------------------------------
create table if not exists public.cours (
  id             uuid primary key default gen_random_uuid(),
  code           text unique,
  nom            text not null,
  nom_court      text,
  classe         text not null,
  salle          text,
  enseignant_id  uuid references public.profils(id) on delete set null,
  created_at     timestamptz not null default now()
);

create table if not exists public.seances (
  id                  uuid primary key default gen_random_uuid(),
  cours_id            uuid not null references public.cours(id) on delete cascade,
  date                date not null,
  heure_debut         time not null,
  heure_fin           time not null,
  salle               text,
  statut              text not null default 'planifiee'
                      check (statut in ('planifiee', 'ouverte', 'cloturee')),
  ouverte_a           timestamptz,
  fenetre_minutes     int check (fenetre_minutes between 1 and 120),
  visage_obligatoire  boolean not null default true,
  cloturee_a          timestamptz,
  created_at          timestamptz not null default now(),
  check (heure_fin > heure_debut)
);

-- ---------------------------------------------------------------------
-- Présences
-- ---------------------------------------------------------------------
create table if not exists public.presences (
  id           uuid primary key default gen_random_uuid(),
  seance_id    uuid not null references public.seances(id) on delete cascade,
  etudiant_id  uuid not null references public.profils(id) on delete cascade,
  statut       text not null check (statut in ('present', 'absent', 'retard')),
  methode      text not null
               check (methode in ('qr_visage', 'qr', 'manuel', 'auto_cloture', 'auto_declaration')),
  valide_par   uuid references public.profils(id) on delete set null,
  pointe_a     timestamptz,
  distance     float8,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (seance_id, etudiant_id)   -- empêche tout double pointage
);

-- ---------------------------------------------------------------------
-- Pointage en 2 étapes : QR (30 s) → ticket (2 min, usage unique)
-- ---------------------------------------------------------------------
create table if not exists public.qr_tokens (
  id         uuid primary key default gen_random_uuid(),
  seance_id  uuid not null references public.seances(id) on delete cascade,
  token      text not null unique,
  cree_a     timestamptz not null default now(),
  expire_a   timestamptz not null
);

create table if not exists public.tickets_pointage (
  id           uuid primary key default gen_random_uuid(),
  seance_id    uuid not null references public.seances(id) on delete cascade,
  etudiant_id  uuid not null references public.profils(id) on delete cascade,
  qr_token_id  uuid references public.qr_tokens(id) on delete set null,
  cree_a       timestamptz not null default now(),
  expire_a     timestamptz not null,
  utilise_a    timestamptz,
  tentatives   int not null default 0
);

-- ---------------------------------------------------------------------
-- Auto-déclarations, réclamations, notifications (Sprint 2)
-- ---------------------------------------------------------------------
create table if not exists public.auto_declarations (
  id           uuid primary key default gen_random_uuid(),
  seance_id    uuid not null references public.seances(id) on delete cascade,
  etudiant_id  uuid not null references public.profils(id) on delete cascade,
  type         text not null check (type in ('retard', 'absence_justifiee')),
  motif        text not null check (length(trim(motif)) > 0),
  statut       text not null default 'en_attente'
               check (statut in ('en_attente', 'validee', 'refusee')),
  traite_par   uuid references public.profils(id) on delete set null,
  traite_a     timestamptz,
  created_at   timestamptz not null default now(),
  unique (seance_id, etudiant_id)
);

create table if not exists public.reclamations (
  id                    uuid primary key default gen_random_uuid(),
  presence_id           uuid not null references public.presences(id) on delete cascade,
  etudiant_id           uuid not null references public.profils(id) on delete cascade,
  motif                 text not null check (length(trim(motif)) > 0),
  justificatif_url      text,
  statut                text not null default 'en_attente'
                        check (statut in ('en_attente', 'acceptee', 'refusee', 'transmise')),
  avis_enseignant       text,
  decision_par          uuid references public.profils(id) on delete set null,
  commentaire_decision  text,
  traite_a              timestamptz,
  created_at            timestamptz not null default now()
);

create table if not exists public.notifications (
  id               uuid primary key default gen_random_uuid(),
  destinataire_id  uuid not null references public.profils(id) on delete cascade,
  titre            text not null,
  message          text not null,
  type             text,
  lu               boolean not null default false,
  created_at       timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- Règles de l'établissement (ligne unique id = 1)
-- ---------------------------------------------------------------------
create table if not exists public.regles (
  id                  int primary key default 1 check (id = 1),
  seuil_exclusion     int not null default 5 check (seuil_exclusion > 0),
  fenetre_pointage    int not null default 15 check (fenetre_pointage between 1 and 120),
  renouvellement_qr   int not null default 30 check (renouvellement_qr between 10 and 300),
  visage_obligatoire  boolean not null default true,
  seuil_visage        float8 not null default 1.0 check (seuil_visage > 0),
  updated_at          timestamptz not null default now()
);
insert into public.regles (id) values (1) on conflict (id) do nothing;

-- ---------------------------------------------------------------------
-- Journal d'audit (alimenté uniquement par triggers / fonctions)
-- ---------------------------------------------------------------------
create table if not exists public.audit_log (
  id           bigint generated always as identity primary key,
  acteur_id    uuid references public.profils(id) on delete set null,
  action       text not null,
  table_cible  text,
  cible_id     text,
  details      jsonb not null default '{}'::jsonb,
  motif        text,
  created_at   timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- Index
-- ---------------------------------------------------------------------
create index if not exists idx_cours_enseignant on public.cours(enseignant_id);
create index if not exists idx_cours_classe on public.cours(classe);
create index if not exists idx_seances_cours_date on public.seances(cours_id, date);
create index if not exists idx_seances_date on public.seances(date);
create index if not exists idx_presences_etudiant on public.presences(etudiant_id);
create index if not exists idx_qr_tokens_seance on public.qr_tokens(seance_id, expire_a);
create index if not exists idx_tickets_etudiant on public.tickets_pointage(etudiant_id);
create index if not exists idx_profils_classe on public.profils(classe) where role = 'etudiant';
create index if not exists idx_notifications_dest on public.notifications(destinataire_id, created_at desc);
create index if not exists idx_audit_date on public.audit_log(created_at desc);

-- ---------------------------------------------------------------------
-- Création automatique du profil à l'inscription
-- Les comptes enseignant/directeur créés depuis l'application sont
-- INACTIFS jusqu'à activation par le directeur (sinon n'importe qui
-- pourrait s'inscrire comme directeur).
-- ---------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_role text := coalesce(new.raw_user_meta_data->>'role', 'etudiant');
begin
  if v_role not in ('etudiant', 'enseignant', 'directeur') then
    v_role := 'etudiant';
  end if;
  insert into public.profils (id, nom, email, role, classe, actif)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data->>'nom'), ''), split_part(new.email, '@', 1)),
    new.email,
    v_role,
    nullif(trim(new.raw_user_meta_data->>'classe'), ''),
    v_role = 'etudiant'
  );
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- #####################################################################
-- 002_rls.sql
-- #####################################################################
-- =====================================================================
-- ClassCheck — 002 : sécurité (RLS + droits par colonne)
-- Principe : étudiant → ses données ; enseignant → ses cours ; directeur → tout.
-- Les écritures sensibles (présences, QR, tickets) passent UNIQUEMENT
-- par les fonctions SQL de 003 (security definer).
-- =====================================================================

-- ---------------------------------------------------------------------
-- Fonctions d'aide (security definer : pas de récursion RLS)
-- ---------------------------------------------------------------------
create or replace function public.mon_role()
returns text language sql stable security definer set search_path = public as $$
  select role from public.profils where id = auth.uid() and actif
$$;

create or replace function public.ma_classe()
returns text language sql stable security definer set search_path = public as $$
  select classe from public.profils where id = auth.uid() and role = 'etudiant' and actif
$$;

create or replace function public.est_directeur()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.profils
    where id = auth.uid() and role = 'directeur' and actif
  )
$$;

create or replace function public.est_enseignant_seance(p_seance_id uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1
    from public.seances s
    join public.cours c on c.id = s.cours_id
    join public.profils p on p.id = c.enseignant_id
    where s.id = p_seance_id and c.enseignant_id = auth.uid() and p.actif
  )
$$;

create or replace function public.est_etudiant_seance(p_seance_id uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1
    from public.seances s
    join public.cours c on c.id = s.cours_id
    where s.id = p_seance_id and c.classe = public.ma_classe()
  )
$$;

-- Un enseignant voit les étudiants des classes où il enseigne.
create or replace function public.enseigne_a_la_classe(p_classe text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.cours c
    where c.enseignant_id = auth.uid() and c.classe = p_classe
  )
$$;

revoke execute on function public.mon_role(), public.ma_classe(), public.est_directeur(),
  public.est_enseignant_seance(uuid), public.est_etudiant_seance(uuid),
  public.enseigne_a_la_classe(text) from public, anon;
grant execute on function public.mon_role(), public.ma_classe(), public.est_directeur(),
  public.est_enseignant_seance(uuid), public.est_etudiant_seance(uuid),
  public.enseigne_a_la_classe(text) to authenticated;

-- ---------------------------------------------------------------------
-- Activation de la RLS sur toutes les tables
-- ---------------------------------------------------------------------
alter table public.profils            enable row level security;
alter table public.cours              enable row level security;
alter table public.seances            enable row level security;
alter table public.presences          enable row level security;
alter table public.qr_tokens          enable row level security;
alter table public.tickets_pointage   enable row level security;
alter table public.auto_declarations  enable row level security;
alter table public.reclamations       enable row level security;
alter table public.notifications      enable row level security;
alter table public.regles             enable row level security;
alter table public.audit_log          enable row level security;

-- ---------------------------------------------------------------------
-- Droits de base : rien pour anon ; écritures limitées pour authenticated
-- ---------------------------------------------------------------------
revoke all on all tables in schema public from anon;

-- profils : la colonne face_embedding n'est lisible/modifiable par PERSONNE
-- via l'API (ni même son propriétaire) ; seules les fonctions SQL y accèdent.
revoke all on public.profils from authenticated;
grant select (id, nom, email, role, classe, nb_captures, actif, created_at)
  on public.profils to authenticated;
grant update (nom, classe) on public.profils to authenticated;

-- Tables écrites uniquement par les fonctions SQL
revoke insert, update, delete on public.presences, public.qr_tokens,
  public.tickets_pointage, public.audit_log from authenticated;
grant select on public.presences, public.qr_tokens, public.tickets_pointage,
  public.audit_log to authenticated;

-- Notifications : l'utilisateur ne peut que marquer comme lu
revoke insert, update, delete on public.notifications from authenticated;
grant select on public.notifications to authenticated;
grant update (lu) on public.notifications to authenticated;

-- Réclamations / auto-déclarations : création par l'étudiant, traitement par RPC (Sprint 2)
revoke update, delete on public.reclamations, public.auto_declarations from authenticated;
grant select, insert on public.reclamations, public.auto_declarations to authenticated;

-- ---------------------------------------------------------------------
-- Politiques
-- ---------------------------------------------------------------------

-- profils
drop policy if exists profils_select on public.profils;
create policy profils_select on public.profils for select to authenticated using (
  id = auth.uid()
  or public.est_directeur()
  or role in ('enseignant', 'directeur')                       -- noms des enseignants
  or (role = 'etudiant' and public.enseigne_a_la_classe(classe))
);

drop policy if exists profils_update_soi on public.profils;
create policy profils_update_soi on public.profils for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

-- cours
drop policy if exists cours_select on public.cours;
create policy cours_select on public.cours for select to authenticated using (
  public.est_directeur() or enseignant_id = auth.uid() or classe = public.ma_classe()
);
drop policy if exists cours_directeur on public.cours;
create policy cours_directeur on public.cours for all to authenticated
  using (public.est_directeur()) with check (public.est_directeur());

-- seances
drop policy if exists seances_select on public.seances;
create policy seances_select on public.seances for select to authenticated using (
  public.est_directeur()
  or exists (
    select 1 from public.cours c
    where c.id = cours_id
      and (c.enseignant_id = auth.uid() or c.classe = public.ma_classe())
  )
);
drop policy if exists seances_directeur on public.seances;
create policy seances_directeur on public.seances for all to authenticated
  using (public.est_directeur()) with check (public.est_directeur());

-- presences
drop policy if exists presences_select on public.presences;
create policy presences_select on public.presences for select to authenticated using (
  etudiant_id = auth.uid()
  or public.est_enseignant_seance(seance_id)
  or public.est_directeur()
);

-- qr_tokens : jamais visibles par les étudiants
drop policy if exists qr_tokens_select on public.qr_tokens;
create policy qr_tokens_select on public.qr_tokens for select to authenticated using (
  public.est_enseignant_seance(seance_id) or public.est_directeur()
);

-- tickets_pointage
drop policy if exists tickets_select on public.tickets_pointage;
create policy tickets_select on public.tickets_pointage for select to authenticated using (
  etudiant_id = auth.uid() or public.est_directeur()
);

-- auto_declarations
drop policy if exists autodecl_select on public.auto_declarations;
create policy autodecl_select on public.auto_declarations for select to authenticated using (
  etudiant_id = auth.uid()
  or public.est_enseignant_seance(seance_id)
  or public.est_directeur()
);
drop policy if exists autodecl_insert on public.auto_declarations;
create policy autodecl_insert on public.auto_declarations for insert to authenticated with check (
  etudiant_id = auth.uid()
  and statut = 'en_attente'
  and public.est_etudiant_seance(seance_id)
);

-- reclamations
drop policy if exists reclamations_select on public.reclamations;
create policy reclamations_select on public.reclamations for select to authenticated using (
  etudiant_id = auth.uid()
  or public.est_directeur()
  or exists (
    select 1 from public.presences p
    where p.id = presence_id and public.est_enseignant_seance(p.seance_id)
  )
);
drop policy if exists reclamations_insert on public.reclamations;
create policy reclamations_insert on public.reclamations for insert to authenticated with check (
  etudiant_id = auth.uid()
  and statut = 'en_attente'
  and exists (select 1 from public.presences p where p.id = presence_id and p.etudiant_id = auth.uid())
);

-- notifications
drop policy if exists notifications_select on public.notifications;
create policy notifications_select on public.notifications for select to authenticated
  using (destinataire_id = auth.uid());
drop policy if exists notifications_update on public.notifications;
create policy notifications_update on public.notifications for update to authenticated
  using (destinataire_id = auth.uid()) with check (destinataire_id = auth.uid());

-- regles : lecture pour tous les connectés, modification par le directeur
drop policy if exists regles_select on public.regles;
create policy regles_select on public.regles for select to authenticated using (true);
drop policy if exists regles_update on public.regles;
create policy regles_update on public.regles for update to authenticated
  using (public.est_directeur()) with check (public.est_directeur());

-- audit_log : lecture directeur uniquement
drop policy if exists audit_select on public.audit_log;
create policy audit_select on public.audit_log for select to authenticated
  using (public.est_directeur());

-- ---------------------------------------------------------------------
-- Realtime : présences en direct (la RLS s'applique aussi au temps réel)
-- ---------------------------------------------------------------------
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'presences'
  ) then
    alter publication supabase_realtime add table public.presences;
  end if;
end $$;

-- #####################################################################
-- 003_rpc_pointage.sql
-- #####################################################################
-- =====================================================================
-- ClassCheck — 003 : fonctions de pointage (RPC)
--   Enseignant : ouvrir_seance → generer_qr (toutes les 30 s) → cloturer_seance
--   Étudiant   : scanner_qr (ticket 2 min) → valider_pointage (visage)
-- Les refus renvoient {ok:false, erreur:'code'} et sont tracés dans audit_log.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Outils internes
-- ---------------------------------------------------------------------

-- Distance euclidienne minimale entre un embedding (192) et les N embeddings
-- de référence concaténés (N × 192).
create or replace function public.distance_min_visage(p_sonde float8[], p_refs float8[])
returns float8 language plpgsql immutable as $$
declare
  v_dim constant int := 192;
  v_n int := coalesce(array_length(p_refs, 1), 0) / 192;
  v_min float8 := 'infinity';
  v_somme float8;
begin
  if coalesce(array_length(p_sonde, 1), 0) <> v_dim or v_n = 0 then
    return 'infinity';
  end if;
  for k in 0 .. v_n - 1 loop
    v_somme := 0;
    for i in 1 .. v_dim loop
      v_somme := v_somme + power(p_sonde[i] - p_refs[k * v_dim + i], 2);
    end loop;
    v_min := least(v_min, sqrt(v_somme));
  end loop;
  return v_min;
end $$;

-- Journalise un refus de pointage et renvoie le JSON d'erreur.
create or replace function public._refus_pointage(p_code text, p_seance_id uuid, p_details jsonb default '{}'::jsonb)
returns json language plpgsql security definer set search_path = public as $$
begin
  insert into public.audit_log (acteur_id, action, table_cible, cible_id, details)
  values (auth.uid(), 'pointage_refuse', 'seances', p_seance_id::text,
          jsonb_build_object('erreur', p_code) || coalesce(p_details, '{}'::jsonb));
  return json_build_object('ok', false, 'erreur', p_code);
end $$;

-- ---------------------------------------------------------------------
-- Enseignant : ouverture de séance (fenêtre de pointage)
-- ---------------------------------------------------------------------
create or replace function public.ouvrir_seance(
  p_seance_id uuid,
  p_fenetre int default null,
  p_visage boolean default null
) returns json language plpgsql security definer set search_path = public as $$
declare
  v public.seances;
  r public.regles;
begin
  select * into r from public.regles where id = 1;
  select * into v from public.seances where id = p_seance_id for update;
  if not found then raise exception 'seance_introuvable'; end if;
  if not public.est_enseignant_seance(p_seance_id) then raise exception 'acces_refuse'; end if;
  if v.statut = 'cloturee' then raise exception 'seance_cloturee'; end if;
  if v.date <> public.aujourdhui() then raise exception 'seance_pas_aujourdhui'; end if;

  update public.seances set
    statut = 'ouverte',
    -- une séance déjà ouverte garde son heure d'ouverture (la fenêtre ne se rallonge pas)
    ouverte_a = case when v.statut = 'ouverte' then v.ouverte_a else now() end,
    fenetre_minutes = coalesce(p_fenetre, v.fenetre_minutes, r.fenetre_pointage),
    -- si la règle impose le visage, l'enseignant ne peut pas le désactiver
    visage_obligatoire = r.visage_obligatoire or coalesce(p_visage, true)
  where id = p_seance_id
  returning * into v;

  if v.ouverte_a >= now() - interval '2 seconds' then
    insert into public.audit_log (acteur_id, action, table_cible, cible_id, details)
    values (auth.uid(), 'seance_ouverte', 'seances', p_seance_id::text,
            jsonb_build_object('fenetre_minutes', v.fenetre_minutes,
                               'visage_obligatoire', v.visage_obligatoire));
  end if;

  return row_to_json(v);
end $$;

-- ---------------------------------------------------------------------
-- Enseignant : nouveau QR (valable « renouvellement_qr » secondes, 30 par défaut)
-- ---------------------------------------------------------------------
create or replace function public.generer_qr(p_seance_id uuid)
returns json language plpgsql security definer set search_path = public as $$
declare
  v public.seances;
  r public.regles;
  t public.qr_tokens;
begin
  select * into r from public.regles where id = 1;
  select * into v from public.seances where id = p_seance_id;
  if not found then raise exception 'seance_introuvable'; end if;
  if not public.est_enseignant_seance(p_seance_id) then raise exception 'acces_refuse'; end if;
  if v.statut = 'cloturee' then raise exception 'seance_cloturee'; end if;
  if v.statut <> 'ouverte' then raise exception 'seance_non_ouverte'; end if;
  if now() > v.ouverte_a + make_interval(mins => v.fenetre_minutes) then
    raise exception 'hors_fenetre';
  end if;

  -- ménage : anciens codes de cette séance
  delete from public.qr_tokens
  where seance_id = p_seance_id and expire_a < now() - interval '10 minutes';

  insert into public.qr_tokens (seance_id, token, expire_a)
  values (p_seance_id,
          encode(extensions.gen_random_bytes(16), 'hex'),
          now() + make_interval(secs => r.renouvellement_qr))
  returning * into t;

  return json_build_object(
    'seance_id', p_seance_id,
    'token', t.token,
    'expire_a', t.expire_a,
    'duree', r.renouvellement_qr,
    'fin_fenetre', v.ouverte_a + make_interval(mins => v.fenetre_minutes)
  );
end $$;

-- ---------------------------------------------------------------------
-- Étudiant — étape 1 : scan du QR → ticket de 2 minutes
-- ---------------------------------------------------------------------
create or replace function public.scanner_qr(p_seance_id uuid, p_token text)
returns json language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_s record;
  v_t public.qr_tokens;
  v_ticket public.tickets_pointage;
begin
  if v_uid is null then return json_build_object('ok', false, 'erreur', 'non_connecte'); end if;

  select s.*, c.classe, c.nom as cours_nom into v_s
  from public.seances s join public.cours c on c.id = s.cours_id
  where s.id = p_seance_id;
  if not found then return public._refus_pointage('qr_invalide', null); end if;

  if not exists (
    select 1 from public.profils
    where id = v_uid and role = 'etudiant' and actif and classe = v_s.classe
  ) then
    return public._refus_pointage('non_inscrit', p_seance_id);
  end if;

  if v_s.statut = 'cloturee' then return public._refus_pointage('seance_cloturee', p_seance_id); end if;
  if v_s.statut <> 'ouverte' then return public._refus_pointage('seance_non_ouverte', p_seance_id); end if;
  if now() > v_s.ouverte_a + make_interval(mins => v_s.fenetre_minutes) then
    return public._refus_pointage('hors_fenetre', p_seance_id);
  end if;
  if exists (select 1 from public.presences where seance_id = p_seance_id and etudiant_id = v_uid) then
    return public._refus_pointage('deja_pointe', p_seance_id);
  end if;

  select * into v_t from public.qr_tokens where seance_id = p_seance_id and token = p_token;
  if not found then return public._refus_pointage('qr_invalide', p_seance_id); end if;
  if v_t.expire_a < now() then
    return public._refus_pointage('qr_expire', p_seance_id,
      jsonb_build_object('expire_depuis_s', extract(epoch from now() - v_t.expire_a)::int));
  end if;

  insert into public.tickets_pointage (seance_id, etudiant_id, qr_token_id, expire_a)
  values (p_seance_id, v_uid, v_t.id, now() + interval '2 minutes')
  returning * into v_ticket;

  return json_build_object(
    'ok', true,
    'ticket_id', v_ticket.id,
    'expire_a', v_ticket.expire_a,
    'visage_obligatoire', v_s.visage_obligatoire,
    'cours_nom', v_s.cours_nom,
    'salle', coalesce(v_s.salle, '')
  );
end $$;

-- ---------------------------------------------------------------------
-- Étudiant — étape 2 : validation (visage + vivacité) → présence
-- p_embedding : 192 valeurs calculées sur le selfie (la photo n'est pas envoyée)
-- ---------------------------------------------------------------------
create or replace function public.valider_pointage(
  p_ticket_id uuid,
  p_methode text default 'qr_visage',
  p_embedding float8[] default null,
  p_vivacite boolean default false
) returns json language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_ticket public.tickets_pointage;
  v_s record;
  v_r public.regles;
  v_refs float8[];
  v_dist float8;
  v_presence public.presences;
begin
  select * into v_r from public.regles where id = 1;

  select * into v_ticket from public.tickets_pointage
  where id = p_ticket_id and etudiant_id = v_uid
  for update;
  if not found then return public._refus_pointage('ticket_invalide', null); end if;

  if v_ticket.utilise_a is not null then
    return public._refus_pointage('ticket_deja_utilise', v_ticket.seance_id);
  end if;
  if v_ticket.expire_a < now() then
    return public._refus_pointage('ticket_expire', v_ticket.seance_id);
  end if;

  select s.*, c.nom as cours_nom into v_s
  from public.seances s join public.cours c on c.id = s.cours_id
  where s.id = v_ticket.seance_id;
  if v_s.statut = 'cloturee' then return public._refus_pointage('seance_cloturee', v_ticket.seance_id); end if;

  if exists (select 1 from public.presences where seance_id = v_ticket.seance_id and etudiant_id = v_uid) then
    return public._refus_pointage('deja_pointe', v_ticket.seance_id);
  end if;

  if p_methode not in ('qr_visage', 'qr') then
    return public._refus_pointage('methode_invalide', v_ticket.seance_id);
  end if;
  if v_s.visage_obligatoire and p_methode <> 'qr_visage' then
    return public._refus_pointage('visage_requis', v_ticket.seance_id);
  end if;

  if p_methode = 'qr_visage' then
    -- 3 essais maximum par ticket (anti force brute)
    update public.tickets_pointage set tentatives = tentatives + 1
    where id = p_ticket_id returning * into v_ticket;
    if v_ticket.tentatives > 3 then
      return public._refus_pointage('trop_de_tentatives', v_ticket.seance_id);
    end if;

    if not coalesce(p_vivacite, false) then
      return public._refus_pointage('vivacite_echouee', v_ticket.seance_id);
    end if;
    if coalesce(array_length(p_embedding, 1), 0) <> 192 then
      return public._refus_pointage('embedding_invalide', v_ticket.seance_id);
    end if;

    select face_embedding into v_refs from public.profils where id = v_uid;
    if v_refs is null then
      return public._refus_pointage('visage_non_enregistre', v_ticket.seance_id);
    end if;

    v_dist := public.distance_min_visage(p_embedding, v_refs);
    if v_dist > v_r.seuil_visage then
      return public._refus_pointage('visage_non_reconnu', v_ticket.seance_id,
        jsonb_build_object('distance', round(v_dist::numeric, 3), 'seuil', v_r.seuil_visage));
    end if;
  end if;

  begin
    insert into public.presences (seance_id, etudiant_id, statut, methode, pointe_a, distance)
    values (v_ticket.seance_id, v_uid, 'present', p_methode, now(), v_dist)
    returning * into v_presence;
  exception when unique_violation then
    return public._refus_pointage('deja_pointe', v_ticket.seance_id);
  end;

  update public.tickets_pointage set utilise_a = now() where id = p_ticket_id;

  insert into public.audit_log (acteur_id, action, table_cible, cible_id, details)
  values (v_uid, 'pointage_valide', 'presences', v_presence.id::text,
          jsonb_build_object('seance_id', v_ticket.seance_id, 'methode', p_methode,
                             'distance', case when v_dist is null then null else round(v_dist::numeric, 3) end));

  return json_build_object(
    'ok', true,
    'statut', v_presence.statut,
    'pointe_a', v_presence.pointe_a,
    'distance', v_dist,
    'cours_nom', v_s.cours_nom,
    'salle', coalesce(v_s.salle, '')
  );
end $$;

-- ---------------------------------------------------------------------
-- Enseignant : clôture → les non-pointés passent en absent
-- ---------------------------------------------------------------------
create or replace function public.cloturer_seance(p_seance_id uuid)
returns json language plpgsql security definer set search_path = public as $$
declare
  v public.seances;
  v_classe text;
  v_nb_auto int;
  v_noms text[];
  v_presents int;
  v_absents int;
begin
  select * into v from public.seances where id = p_seance_id for update;
  if not found then raise exception 'seance_introuvable'; end if;
  if not (public.est_enseignant_seance(p_seance_id) or public.est_directeur()) then
    raise exception 'acces_refuse';
  end if;
  if v.statut = 'cloturee' then raise exception 'seance_cloturee'; end if;

  select c.classe into v_classe from public.cours c where c.id = v.cours_id;

  with ins as (
    insert into public.presences (seance_id, etudiant_id, statut, methode, valide_par)
    select p_seance_id, p.id, 'absent', 'auto_cloture', auth.uid()
    from public.profils p
    where p.role = 'etudiant' and p.actif and p.classe = v_classe
      and not exists (
        select 1 from public.presences x where x.seance_id = p_seance_id and x.etudiant_id = p.id
      )
    returning etudiant_id
  )
  select count(*), coalesce(array_agg(pr.nom order by pr.nom), '{}')
  into v_nb_auto, v_noms
  from ins join public.profils pr on pr.id = ins.etudiant_id;

  update public.seances set statut = 'cloturee', cloturee_a = now() where id = p_seance_id;
  -- plus aucun pointage possible : codes et tickets invalidés
  delete from public.qr_tokens where seance_id = p_seance_id;
  update public.tickets_pointage set expire_a = now()
  where seance_id = p_seance_id and utilise_a is null and expire_a > now();

  select count(*) filter (where statut in ('present', 'retard')),
         count(*) filter (where statut = 'absent')
  into v_presents, v_absents
  from public.presences where seance_id = p_seance_id;

  insert into public.audit_log (acteur_id, action, table_cible, cible_id, details)
  values (auth.uid(), 'seance_cloturee', 'seances', p_seance_id::text,
          jsonb_build_object('presents', v_presents, 'absents', v_absents,
                             'absents_automatiques', v_nb_auto, 'noms', to_jsonb(v_noms)));

  return json_build_object(
    'presents', v_presents,
    'absents', v_absents,
    'absents_automatiques', v_nb_auto,
    'noms', to_jsonb(v_noms)
  );
end $$;

-- ---------------------------------------------------------------------
-- Compteur « 24 présents sur 30 » (agrégat, sans exposer les autres étudiants)
-- ---------------------------------------------------------------------
create or replace function public.compteur_seance(p_seance_id uuid)
returns json language plpgsql stable security definer set search_path = public as $$
declare
  v_classe text;
  v_total int;
  v_presents int;
begin
  if not (public.est_etudiant_seance(p_seance_id)
          or public.est_enseignant_seance(p_seance_id)
          or public.est_directeur()) then
    raise exception 'acces_refuse';
  end if;
  select c.classe into v_classe
  from public.seances s join public.cours c on c.id = s.cours_id where s.id = p_seance_id;
  select count(*) into v_total from public.profils
  where role = 'etudiant' and actif and classe = v_classe;
  select count(*) into v_presents from public.presences
  where seance_id = p_seance_id and statut in ('present', 'retard');
  return json_build_object('presents', v_presents, 'total', v_total);
end $$;

-- ---------------------------------------------------------------------
-- Enregistrement du visage : 5 embeddings × 192 = 960 valeurs
-- ---------------------------------------------------------------------
create or replace function public.enregistrer_visage(p_embeddings float8[])
returns int language plpgsql security definer set search_path = public as $$
declare
  v_existait boolean;
begin
  if auth.uid() is null then raise exception 'non_connecte'; end if;
  if coalesce(array_length(p_embeddings, 1), 0) <> 960 then
    raise exception 'nb_captures_invalide';
  end if;
  select face_embedding is not null into v_existait from public.profils where id = auth.uid();
  update public.profils set face_embedding = p_embeddings, nb_captures = 5 where id = auth.uid();
  insert into public.audit_log (acteur_id, action, table_cible, cible_id, details)
  values (auth.uid(), case when v_existait then 'visage_reenregistre' else 'visage_enregistre' end,
          'profils', auth.uid()::text, jsonb_build_object('captures', 5));
  return 5;
end $$;

-- ---------------------------------------------------------------------
-- Droits d'exécution
-- ---------------------------------------------------------------------
revoke execute on function public._refus_pointage(text, uuid, jsonb) from public, anon, authenticated;
revoke execute on function public.distance_min_visage(float8[], float8[]) from public, anon;

revoke execute on function
  public.ouvrir_seance(uuid, int, boolean),
  public.generer_qr(uuid),
  public.scanner_qr(uuid, text),
  public.valider_pointage(uuid, text, float8[], boolean),
  public.cloturer_seance(uuid),
  public.compteur_seance(uuid),
  public.enregistrer_visage(float8[])
from public, anon;

grant execute on function
  public.distance_min_visage(float8[], float8[]),
  public.ouvrir_seance(uuid, int, boolean),
  public.generer_qr(uuid),
  public.scanner_qr(uuid, text),
  public.valider_pointage(uuid, text, float8[], boolean),
  public.cloturer_seance(uuid),
  public.compteur_seance(uuid),
  public.enregistrer_visage(float8[])
to authenticated;

-- #####################################################################
-- 004_audit.sql
-- #####################################################################
-- =====================================================================
-- ClassCheck — 004 : triggers du journal d'audit
-- Toute correction manuelle ou décision écrit une ligne dans audit_log,
-- avec un motif OBLIGATOIRE.
--
-- Convention : une fonction (RPC) qui modifie une présence, une
-- réclamation ou une auto-déclaration fournit le motif via
--     perform set_config('app.motif', 'texte du motif', true);
-- avant son UPDATE. Sans motif, le trigger refuse la modification.
-- =====================================================================

create or replace function public._motif_courant()
returns text language sql stable as $$
  select nullif(trim(current_setting('app.motif', true)), '')
$$;

-- ---------------------------------------------------------------------
-- Présences : correction de statut
-- ---------------------------------------------------------------------
create or replace function public.trg_audit_presences()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_motif text := public._motif_courant();
begin
  if new.statut is distinct from old.statut then
    if v_motif is null then
      raise exception 'motif_obligatoire';
    end if;
    new.updated_at := now();
    insert into public.audit_log (acteur_id, action, table_cible, cible_id, details, motif)
    values (auth.uid(), 'correction_presence', 'presences', new.id::text,
            jsonb_build_object('seance_id', new.seance_id, 'etudiant_id', new.etudiant_id,
                               'ancien', old.statut, 'nouveau', new.statut,
                               'methode', new.methode),
            v_motif);
  end if;
  return new;
end $$;

drop trigger if exists audit_presences on public.presences;
create trigger audit_presences
  before update on public.presences
  for each row execute function public.trg_audit_presences();

-- ---------------------------------------------------------------------
-- Réclamations : décision (enseignant ou directeur)
-- ---------------------------------------------------------------------
create or replace function public.trg_audit_reclamations()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_motif text := coalesce(nullif(trim(new.commentaire_decision), ''), public._motif_courant());
begin
  if new.statut is distinct from old.statut then
    if v_motif is null then
      raise exception 'motif_obligatoire';
    end if;
    new.traite_a := now();
    insert into public.audit_log (acteur_id, action, table_cible, cible_id, details, motif)
    values (auth.uid(), 'decision_reclamation', 'reclamations', new.id::text,
            jsonb_build_object('etudiant_id', new.etudiant_id, 'presence_id', new.presence_id,
                               'ancien', old.statut, 'nouveau', new.statut),
            v_motif);
  end if;
  return new;
end $$;

drop trigger if exists audit_reclamations on public.reclamations;
create trigger audit_reclamations
  before update on public.reclamations
  for each row execute function public.trg_audit_reclamations();

-- ---------------------------------------------------------------------
-- Auto-déclarations : validation / refus
-- ---------------------------------------------------------------------
create or replace function public.trg_audit_auto_declarations()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_motif text := public._motif_courant();
begin
  if new.statut is distinct from old.statut then
    if v_motif is null then
      raise exception 'motif_obligatoire';
    end if;
    new.traite_a := now();
    insert into public.audit_log (acteur_id, action, table_cible, cible_id, details, motif)
    values (auth.uid(), 'decision_auto_declaration', 'auto_declarations', new.id::text,
            jsonb_build_object('etudiant_id', new.etudiant_id, 'seance_id', new.seance_id,
                               'type', new.type, 'ancien', old.statut, 'nouveau', new.statut),
            v_motif);
  end if;
  return new;
end $$;

drop trigger if exists audit_auto_declarations on public.auto_declarations;
create trigger audit_auto_declarations
  before update on public.auto_declarations
  for each row execute function public.trg_audit_auto_declarations();

-- ---------------------------------------------------------------------
-- Règles de l'établissement
-- ---------------------------------------------------------------------
create or replace function public.trg_audit_regles()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  new.updated_at := now();
  insert into public.audit_log (acteur_id, action, table_cible, cible_id, details, motif)
  values (auth.uid(), 'regles_modifiees', 'regles', '1',
          jsonb_build_object('avant', to_jsonb(old) - 'updated_at', 'apres', to_jsonb(new) - 'updated_at'),
          public._motif_courant());
  return new;
end $$;

drop trigger if exists audit_regles on public.regles;
create trigger audit_regles
  before update on public.regles
  for each row execute function public.trg_audit_regles();

-- ---------------------------------------------------------------------
-- Comptes : changement de rôle ou activation
-- ---------------------------------------------------------------------
create or replace function public.trg_audit_profils()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.role is distinct from old.role or new.actif is distinct from old.actif then
    insert into public.audit_log (acteur_id, action, table_cible, cible_id, details, motif)
    values (auth.uid(), 'compte_modifie', 'profils', new.id::text,
            jsonb_build_object('role', jsonb_build_array(old.role, new.role),
                               'actif', jsonb_build_array(old.actif, new.actif)),
            public._motif_courant());
  end if;
  return new;
end $$;

drop trigger if exists audit_profils on public.profils;
create trigger audit_profils
  after update on public.profils
  for each row execute function public.trg_audit_profils();

revoke execute on function public._motif_courant() from public, anon;

-- #####################################################################
-- 005_seed.sql
-- #####################################################################
-- =====================================================================
-- ClassCheck — 005 : données de test (réexécutable)
--   1 directeur, 1 enseignant, 3 étudiants (DSI 2), 2 cours,
--   séances des 3 dernières semaines (clôturées, avec présences)
--   + séances du jour et de la fin de semaine (planifiées).
-- Mot de passe de tous les comptes : Test1234!
-- ⚠ À NE PAS exécuter sur une base de production.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Nettoyage des anciennes données de test
-- ---------------------------------------------------------------------
delete from public.cours where code in ('FLT-DSI2', 'BDA-DSI2');
delete from auth.users where email in (
  'directeur@ecole.tn', 'karim@ecole.tn',
  'ali@ecole.tn', 'sara@ecole.tn', 'omar@ecole.tn'
);

-- ---------------------------------------------------------------------
-- Comptes (auth.users + auth.identities ; le profil est créé par trigger)
-- ---------------------------------------------------------------------
do $$
declare
  u record;
begin
  for u in
    select * from (values
      ('00000000-0000-4000-a000-000000000001'::uuid, 'directeur@ecole.tn', 'M. Directeur',  'directeur',  null),
      ('00000000-0000-4000-a000-000000000002'::uuid, 'karim@ecole.tn',     'M. Karim',      'enseignant', null),
      ('00000000-0000-4000-a000-000000000011'::uuid, 'ali@ecole.tn',       'Ali Ben Salah', 'etudiant',   'DSI 2'),
      ('00000000-0000-4000-a000-000000000012'::uuid, 'sara@ecole.tn',      'Sara Mansouri', 'etudiant',   'DSI 2'),
      ('00000000-0000-4000-a000-000000000013'::uuid, 'omar@ecole.tn',      'Omar Haddad',   'etudiant',   'DSI 2')
    ) as t(id, email, nom, role, classe)
  loop
    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, email_change, email_change_token_new, recovery_token
    ) values (
      '00000000-0000-0000-0000-000000000000', u.id, 'authenticated', 'authenticated',
      u.email, extensions.crypt('Test1234!', extensions.gen_salt('bf')), now(),
      '{"provider":"email","providers":["email"]}'::jsonb,
      jsonb_strip_nulls(jsonb_build_object('nom', u.nom, 'role', u.role, 'classe', u.classe)),
      now(), now(), '', '', '', ''
    );

    insert into auth.identities (
      id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at
    ) values (
      gen_random_uuid(), u.id, u.id::text,
      jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true),
      'email', now(), now(), now()
    );
  end loop;

  -- Les comptes de test enseignant/directeur sont actifs d'emblée.
  update public.profils set actif = true
  where id in ('00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000002');
end $$;

-- ---------------------------------------------------------------------
-- Cours
-- ---------------------------------------------------------------------
insert into public.cours (id, code, nom, nom_court, classe, salle, enseignant_id) values
  ('00000000-0000-4000-b000-000000000001', 'FLT-DSI2', 'Développement mobile Flutter',
   'Flutter', 'DSI 2', 'Salle B2', '00000000-0000-4000-a000-000000000002'),
  ('00000000-0000-4000-b000-000000000002', 'BDA-DSI2', 'Bases de données avancées',
   'BD avancées', 'DSI 2', 'Salle A1', '00000000-0000-4000-a000-000000000002');

-- ---------------------------------------------------------------------
-- Séances : Flutter lun/mer/ven 10:00–12:00, BD mar/jeu 14:00–16:00,
-- et les deux cours aujourd'hui quoi qu'il arrive (pour les tests).
-- ---------------------------------------------------------------------
with jours as (
  select d::date as d, extract(isodow from d)::int as dow
  from generate_series(
    (public.aujourdhui() - 21)::timestamp,
    (public.aujourdhui() + (7 - extract(isodow from public.aujourdhui())::int))::timestamp,
    interval '1 day'
  ) as d
),
plan as (
  select j.d, '00000000-0000-4000-b000-000000000001'::uuid as cours_id,
         time '10:00' as hd, time '12:00' as hf, 'Salle B2' as salle
  from jours j where j.dow in (1, 3, 5) or j.d = public.aujourdhui()
  union all
  select j.d, '00000000-0000-4000-b000-000000000002'::uuid,
         time '14:00', time '16:00', 'Salle A1'
  from jours j where j.dow in (2, 4) or j.d = public.aujourdhui()
)
insert into public.seances (cours_id, date, heure_debut, heure_fin, salle, statut,
                            ouverte_a, fenetre_minutes, visage_obligatoire, cloturee_a)
select
  p.cours_id, p.d, p.hd, p.hf, p.salle,
  case when p.d < public.aujourdhui() then 'cloturee' else 'planifiee' end,
  case when p.d < public.aujourdhui() then (p.d + p.hd) at time zone 'Africa/Tunis' end,
  case when p.d < public.aujourdhui() then 15 end,
  true,
  case when p.d < public.aujourdhui() then (p.d + p.hf) at time zone 'Africa/Tunis' end
from plan p;

-- ---------------------------------------------------------------------
-- Présences des séances passées (profils variés : Omar est « à risque »)
-- ---------------------------------------------------------------------
with passees as (
  select s.id, s.date, s.heure_debut,
         row_number() over (partition by s.cours_id order by s.date) as n
  from public.seances s
  where s.cours_id in ('00000000-0000-4000-b000-000000000001', '00000000-0000-4000-b000-000000000002')
    and s.statut = 'cloturee'
),
grille as (
  select p.*, e.id as etudiant_id,
    case e.id
      when '00000000-0000-4000-a000-000000000011' then
        case when p.n % 7 = 3 then 'absent' when p.n % 5 = 4 then 'retard' else 'present' end
      when '00000000-0000-4000-a000-000000000012' then
        case when p.n % 8 = 2 then 'absent' else 'present' end
      else
        case when p.n % 2 = 0 then 'absent' else 'present' end
    end as statut
  from passees p
  cross join (values
    ('00000000-0000-4000-a000-000000000011'::uuid),
    ('00000000-0000-4000-a000-000000000012'::uuid),
    ('00000000-0000-4000-a000-000000000013'::uuid)
  ) as e(id)
)
insert into public.presences (seance_id, etudiant_id, statut, methode, pointe_a, valide_par)
select
  g.id, g.etudiant_id, g.statut,
  case g.statut when 'present' then 'qr_visage' when 'retard' then 'manuel' else 'auto_cloture' end,
  case when g.statut <> 'absent'
       then ((g.date + g.heure_debut) at time zone 'Africa/Tunis')
            + make_interval(mins => case g.statut when 'retard' then 18 else 3 end)
  end,
  case when g.statut = 'present' then null else '00000000-0000-4000-a000-000000000002'::uuid end
from grille g;

-- Vérification rapide
select role, nom, email, classe, actif from public.profils order by role, nom;

-- #####################################################################
-- 006_corrections.sql
-- #####################################################################
-- =====================================================================
-- ClassCheck — 006 : corrections de la base (droits, sécurité, visage)
--
-- Problèmes constatés sur la base Supabase :
--  1. `authenticated` n'avait AUCUN droit SELECT sur cours / seances / regles
--     → les écrans d'accueil et l'emploi du temps ne pouvaient rien charger.
--  2. `authenticated` avait TRUNCATE sur toutes les tables (TRUNCATE ignore la RLS).
--  3. Un étudiant pouvait modifier sa propre `classe` et lire les données
--     d'une autre classe.
--  4. Fonctions de trigger exécutables via l'API (/rest/v1/rpc/...).
--  5. search_path non fixé sur 3 fonctions (alerte du linter Supabase).
--  6. Reconnaissance faciale plus stricte : vote sur les 5 captures,
--     contrôle de cohérence à l'enregistrement, refus d'un visage déjà
--     enregistré sur un autre compte.
-- Réexécutable.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 0. Table presences incomplète sur la base en ligne (créée avec une
--    ancienne version du script) : colonnes et contraintes manquantes.
--    Sans elles, valider_pointage échouait et le double pointage n'était
--    pas bloqué par la base.
-- ---------------------------------------------------------------------
alter table public.presences
  add column if not exists valide_par uuid references public.profils(id) on delete set null,
  add column if not exists pointe_a timestamptz,
  add column if not exists distance float8,
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'presences_seance_id_etudiant_id_key') then
    alter table public.presences add constraint presences_seance_id_etudiant_id_key unique (seance_id, etudiant_id);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'presences_methode_check') then
    alter table public.presences add constraint presences_methode_check
      check (methode in ('qr_visage', 'qr', 'manuel', 'auto_cloture', 'auto_declaration'));
  end if;
end $$;
update public.presences p set pointe_a = ((s.date + s.heure_debut) at time zone 'Africa/Tunis')
  + make_interval(mins => case p.statut when 'retard' then 18 else 3 end)
from public.seances s where s.id = p.seance_id and p.statut <> 'absent' and p.pointe_a is null;

-- ---------------------------------------------------------------------
-- 1–2. Droits de table
-- ---------------------------------------------------------------------
revoke truncate, references, trigger on all tables in schema public from authenticated, anon;

grant select, insert, update, delete on public.cours, public.seances to authenticated;  -- RLS : directeur seul en écriture
grant select, update on public.regles to authenticated;                                -- RLS : directeur seul en écriture

-- ---------------------------------------------------------------------
-- 3. Profils : l'utilisateur ne modifie que son nom (la classe est gérée
--    par le directeur, sinon un étudiant changerait de classe à volonté).
-- ---------------------------------------------------------------------
revoke update on public.profils from authenticated;
grant update (nom) on public.profils to authenticated;

-- ---------------------------------------------------------------------
-- 4–5. Fonctions internes
-- ---------------------------------------------------------------------
alter function public.aujourdhui() set search_path = public;
alter function public._motif_courant() set search_path = public;
alter function public.distance_min_visage(float8[], float8[]) set search_path = public;

revoke execute on function
  public.handle_new_user(),
  public.trg_audit_presences(),
  public.trg_audit_reclamations(),
  public.trg_audit_auto_declarations(),
  public.trg_audit_regles(),
  public.trg_audit_profils()
from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- 6. Visage : règles plus précises
-- ---------------------------------------------------------------------
alter table public.regles
  add column if not exists votes_visage int not null default 2
    check (votes_visage between 1 and 5);
comment on column public.regles.votes_visage is
  'Nombre minimal de captures de référence (sur 5) qui doivent être sous le seuil pour accepter un visage.';

-- Nombre de références (blocs de 192) à une distance <= p_seuil de la sonde.
create or replace function public.votes_visage(p_sonde float8[], p_refs float8[], p_seuil float8)
returns int language plpgsql immutable set search_path = public as $$
declare
  v_dim constant int := 192;
  v_n int := coalesce(array_length(p_refs, 1), 0) / 192;
  v_votes int := 0;
  v_somme float8;
begin
  if coalesce(array_length(p_sonde, 1), 0) <> v_dim then return 0; end if;
  for k in 0 .. v_n - 1 loop
    v_somme := 0;
    for i in 1 .. v_dim loop
      v_somme := v_somme + power(p_sonde[i] - p_refs[k * v_dim + i], 2);
    end loop;
    if sqrt(v_somme) <= p_seuil then v_votes := v_votes + 1; end if;
  end loop;
  return v_votes;
end $$;

-- Plus grande distance entre deux captures d'un même enregistrement.
create or replace function public.dispersion_visage(p_refs float8[])
returns float8 language plpgsql immutable set search_path = public as $$
declare
  v_dim constant int := 192;
  v_n int := coalesce(array_length(p_refs, 1), 0) / 192;
  v_max float8 := 0;
  v_somme float8;
begin
  for a in 0 .. v_n - 2 loop
    for b in a + 1 .. v_n - 1 loop
      v_somme := 0;
      for i in 1 .. v_dim loop
        v_somme := v_somme + power(p_refs[a * v_dim + i] - p_refs[b * v_dim + i], 2);
      end loop;
      v_max := greatest(v_max, sqrt(v_somme));
    end loop;
  end loop;
  return v_max;
end $$;

revoke execute on function public.votes_visage(float8[], float8[], float8),
  public.dispersion_visage(float8[]) from public, anon;
grant execute on function public.votes_visage(float8[], float8[], float8),
  public.dispersion_visage(float8[]) to authenticated;

-- Enregistrement : 5 captures cohérentes et visage non déjà utilisé ailleurs.
create or replace function public.enregistrer_visage(p_embeddings float8[])
returns int language plpgsql security definer set search_path = public as $$
declare
  v_existait boolean;
  v_r public.regles;
  v_autre uuid;
begin
  if auth.uid() is null then raise exception 'non_connecte'; end if;
  if coalesce(array_length(p_embeddings, 1), 0) <> 960 then
    raise exception 'nb_captures_invalide';
  end if;
  select * into v_r from public.regles where id = 1;

  -- Les 5 captures doivent montrer la même personne.
  if public.dispersion_visage(p_embeddings) > v_r.seuil_visage * 1.3 then
    raise exception 'captures_incoherentes';
  end if;

  -- Un même visage ne peut pas servir à deux comptes (prête-nom).
  select p.id into v_autre
  from public.profils p
  where p.id <> auth.uid() and p.face_embedding is not null
    and public.votes_visage(p_embeddings[1:192], p.face_embedding, v_r.seuil_visage * 0.8) >= 2
  limit 1;
  if v_autre is not null then
    insert into public.audit_log (acteur_id, action, table_cible, cible_id, details)
    values (auth.uid(), 'visage_refuse', 'profils', auth.uid()::text,
            jsonb_build_object('raison', 'visage_deja_utilise'));
    raise exception 'visage_deja_utilise';
  end if;

  select face_embedding is not null into v_existait from public.profils where id = auth.uid();
  update public.profils set face_embedding = p_embeddings, nb_captures = 5 where id = auth.uid();
  insert into public.audit_log (acteur_id, action, table_cible, cible_id, details)
  values (auth.uid(), case when v_existait then 'visage_reenregistre' else 'visage_enregistre' end,
          'profils', auth.uid()::text,
          jsonb_build_object('captures', 5,
                             'dispersion', round(public.dispersion_visage(p_embeddings)::numeric, 3)));
  return 5;
end $$;

-- Validation : distance minimale <= seuil ET au moins `votes_visage` captures d'accord.
create or replace function public.valider_pointage(
  p_ticket_id uuid,
  p_methode text default 'qr_visage',
  p_embedding float8[] default null,
  p_vivacite boolean default false
) returns json language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_ticket public.tickets_pointage;
  v_s record;
  v_r public.regles;
  v_refs float8[];
  v_dist float8;
  v_votes int;
  v_presence public.presences;
begin
  select * into v_r from public.regles where id = 1;

  select * into v_ticket from public.tickets_pointage
  where id = p_ticket_id and etudiant_id = v_uid
  for update;
  if not found then return public._refus_pointage('ticket_invalide', null); end if;

  if v_ticket.utilise_a is not null then
    return public._refus_pointage('ticket_deja_utilise', v_ticket.seance_id);
  end if;
  if v_ticket.expire_a < now() then
    return public._refus_pointage('ticket_expire', v_ticket.seance_id);
  end if;

  select s.*, c.nom as cours_nom into v_s
  from public.seances s join public.cours c on c.id = s.cours_id
  where s.id = v_ticket.seance_id;
  if v_s.statut = 'cloturee' then return public._refus_pointage('seance_cloturee', v_ticket.seance_id); end if;

  if exists (select 1 from public.presences where seance_id = v_ticket.seance_id and etudiant_id = v_uid) then
    return public._refus_pointage('deja_pointe', v_ticket.seance_id);
  end if;

  if p_methode not in ('qr_visage', 'qr') then
    return public._refus_pointage('methode_invalide', v_ticket.seance_id);
  end if;
  if v_s.visage_obligatoire and p_methode <> 'qr_visage' then
    return public._refus_pointage('visage_requis', v_ticket.seance_id);
  end if;

  if p_methode = 'qr_visage' then
    update public.tickets_pointage set tentatives = tentatives + 1
    where id = p_ticket_id returning * into v_ticket;
    if v_ticket.tentatives > 3 then
      return public._refus_pointage('trop_de_tentatives', v_ticket.seance_id);
    end if;

    if not coalesce(p_vivacite, false) then
      return public._refus_pointage('vivacite_echouee', v_ticket.seance_id);
    end if;
    if coalesce(array_length(p_embedding, 1), 0) <> 192 then
      return public._refus_pointage('embedding_invalide', v_ticket.seance_id);
    end if;

    select face_embedding into v_refs from public.profils where id = v_uid;
    if v_refs is null then
      return public._refus_pointage('visage_non_enregistre', v_ticket.seance_id);
    end if;

    v_dist := public.distance_min_visage(p_embedding, v_refs);
    v_votes := public.votes_visage(p_embedding, v_refs, v_r.seuil_visage);
    if v_dist > v_r.seuil_visage or v_votes < least(v_r.votes_visage, array_length(v_refs, 1) / 192) then
      return public._refus_pointage('visage_non_reconnu', v_ticket.seance_id,
        jsonb_build_object('distance', round(v_dist::numeric, 3), 'seuil', v_r.seuil_visage,
                           'votes', v_votes, 'votes_requis', v_r.votes_visage));
    end if;
  end if;

  begin
    insert into public.presences (seance_id, etudiant_id, statut, methode, pointe_a, distance)
    values (v_ticket.seance_id, v_uid, 'present', p_methode, now(), v_dist)
    returning * into v_presence;
  exception when unique_violation then
    return public._refus_pointage('deja_pointe', v_ticket.seance_id);
  end;

  update public.tickets_pointage set utilise_a = now() where id = p_ticket_id;

  insert into public.audit_log (acteur_id, action, table_cible, cible_id, details)
  values (v_uid, 'pointage_valide', 'presences', v_presence.id::text,
          jsonb_build_object('seance_id', v_ticket.seance_id, 'methode', p_methode,
                             'distance', case when v_dist is null then null else round(v_dist::numeric, 3) end,
                             'votes', v_votes));

  return json_build_object(
    'ok', true,
    'statut', v_presence.statut,
    'pointe_a', v_presence.pointe_a,
    'distance', v_dist,
    'cours_nom', v_s.cours_nom,
    'salle', coalesce(v_s.salle, '')
  );
end $$;

revoke execute on function public.enregistrer_visage(float8[]),
  public.valider_pointage(uuid, text, float8[], boolean) from public, anon;
grant execute on function public.enregistrer_visage(float8[]),
  public.valider_pointage(uuid, text, float8[], boolean) to authenticated;

-- #####################################################################
-- 007_sprint2.sql
-- #####################################################################
-- =====================================================================
-- ClassCheck — 007 : Sprint 2
--   auto-déclarations, réclamations (Storage), corrections manuelles,
--   notifications, statistiques, gestion des comptes et des emplois du temps.
-- Toutes les écritures sensibles passent par des fonctions (RPC) qui
-- fournissent le motif à l'audit via set_config('app.motif', …).
-- Réexécutable.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Schéma
-- ---------------------------------------------------------------------
-- Absence justifiée (certificat accepté, auto-déclaration validée) :
-- elle reste une absence mais ne compte plus pour le seuil d'exclusion.
alter table public.presences add column if not exists justifiee boolean not null default false;

-- Une seule réclamation active par présence.
create unique index if not exists uq_reclamation_active
  on public.reclamations(presence_id) where statut in ('en_attente', 'transmise');
create index if not exists idx_reclamations_etudiant on public.reclamations(etudiant_id, created_at desc);
create index if not exists idx_autodecl_seance on public.auto_declarations(seance_id);

-- Notifications en temps réel (cloche de l'étudiant).
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'notifications'
  ) then
    alter publication supabase_realtime add table public.notifications;
  end if;
end $$;

-- L'audit des présences couvre aussi le passage en « justifiée ».
create or replace function public.trg_audit_presences()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_motif text := public._motif_courant();
begin
  if new.statut is distinct from old.statut or new.justifiee is distinct from old.justifiee then
    if v_motif is null then
      raise exception 'motif_obligatoire';
    end if;
    new.updated_at := now();
    insert into public.audit_log (acteur_id, action, table_cible, cible_id, details, motif)
    values (auth.uid(), 'correction_presence', 'presences', new.id::text,
            jsonb_build_object('seance_id', new.seance_id, 'etudiant_id', new.etudiant_id,
                               'ancien', old.statut, 'nouveau', new.statut,
                               'justifiee', new.justifiee, 'methode', new.methode),
            v_motif);
  end if;
  return new;
end $$;
revoke execute on function public.trg_audit_presences() from public, anon, authenticated;

-- ---------------------------------------------------------------------
-- Notifications
-- ---------------------------------------------------------------------
create or replace function public._notifier(p_dest uuid, p_titre text, p_message text, p_type text)
returns void language sql security definer set search_path = public as $$
  insert into public.notifications (destinataire_id, titre, message, type)
  values (p_dest, p_titre, p_message, p_type)
$$;
revoke execute on function public._notifier(uuid, text, text, text) from public, anon, authenticated;

-- Nombre d'absences NON justifiées d'un étudiant dans un cours.
create or replace function public._absences_cours(p_etudiant uuid, p_cours uuid)
returns int language sql stable security definer set search_path = public as $$
  select count(*)::int
  from public.presences p join public.seances s on s.id = p.seance_id
  where p.etudiant_id = p_etudiant and s.cours_id = p_cours
    and p.statut = 'absent' and not p.justifiee
$$;
revoke execute on function public._absences_cours(uuid, uuid) from public, anon, authenticated;

-- Alerte « seuil d'absences proche / atteint » à chaque nouvelle absence.
create or replace function public.trg_alerte_absences()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_cours record;
  v_seuil int;
  v_nb int;
begin
  if new.statut <> 'absent' or new.justifiee then return null; end if;
  if tg_op = 'UPDATE' and old.statut = 'absent' and not old.justifiee then return null; end if;

  select c.id, coalesce(c.nom_court, c.nom) as nom into v_cours
  from public.seances s join public.cours c on c.id = s.cours_id where s.id = new.seance_id;
  select seuil_exclusion into v_seuil from public.regles where id = 1;
  v_nb := public._absences_cours(new.etudiant_id, v_cours.id);

  if v_nb >= v_seuil then
    perform public._notifier(new.etudiant_id, 'Seuil d''absences atteint',
      format('%s absences sur %s autorisées en %s', v_nb, v_seuil, v_cours.nom), 'seuil');
  elsif v_nb = v_seuil - 1 then
    perform public._notifier(new.etudiant_id, 'Seuil d''absences proche',
      format('%s absences sur %s autorisées en %s', v_nb, v_seuil, v_cours.nom), 'seuil');
  end if;
  return null;
end $$;
revoke execute on function public.trg_alerte_absences() from public, anon, authenticated;

drop trigger if exists alerte_absences on public.presences;
create trigger alerte_absences
  after insert or update of statut, justifiee on public.presences
  for each row execute function public.trg_alerte_absences();

-- ---------------------------------------------------------------------
-- Storage : justificatifs (bucket privé, dossier = id de l'étudiant)
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('justificatifs', 'justificatifs', false, 5242880,
        array['image/jpeg', 'image/png', 'image/webp', 'application/pdf'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists justificatifs_insert on storage.objects;
create policy justificatifs_insert on storage.objects for insert to authenticated with check (
  bucket_id = 'justificatifs' and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists justificatifs_select on storage.objects;
create policy justificatifs_select on storage.objects for select to authenticated using (
  bucket_id = 'justificatifs' and (
    (storage.foldername(name))[1] = auth.uid()::text
    or public.est_directeur()
    or exists (
      select 1 from public.reclamations r join public.presences p on p.id = r.presence_id
      where r.justificatif_url = storage.objects.name and public.est_enseignant_seance(p.seance_id)
    )
  )
);

-- ---------------------------------------------------------------------
-- Enseignant / directeur : correction manuelle (motif obligatoire)
-- ---------------------------------------------------------------------
create or replace function public.corriger_presence(
  p_seance_id uuid, p_etudiant_id uuid, p_statut text, p_motif text
) returns json language plpgsql security definer set search_path = public as $$
declare
  v_p public.presences;
  v_classe text;
begin
  if not (public.est_enseignant_seance(p_seance_id) or public.est_directeur()) then
    raise exception 'acces_refuse';
  end if;
  if p_statut not in ('present', 'absent', 'retard') then raise exception 'statut_invalide'; end if;
  if nullif(trim(p_motif), '') is null then raise exception 'motif_obligatoire'; end if;

  select c.classe into v_classe from public.seances s join public.cours c on c.id = s.cours_id
  where s.id = p_seance_id;
  if not exists (select 1 from public.profils where id = p_etudiant_id and role = 'etudiant'
                 and classe = v_classe) then
    raise exception 'non_inscrit';
  end if;

  perform set_config('app.motif', trim(p_motif), true);
  update public.presences
  set statut = p_statut, methode = 'manuel', valide_par = auth.uid(),
      justifiee = case when p_statut = 'absent' then justifiee else false end,
      pointe_a = coalesce(pointe_a, case when p_statut <> 'absent' then now() end)
  where seance_id = p_seance_id and etudiant_id = p_etudiant_id
  returning * into v_p;

  if not found then
    insert into public.presences (seance_id, etudiant_id, statut, methode, valide_par, pointe_a)
    values (p_seance_id, p_etudiant_id, p_statut, 'manuel', auth.uid(),
            case when p_statut <> 'absent' then now() end)
    returning * into v_p;
    insert into public.audit_log (acteur_id, action, table_cible, cible_id, details, motif)
    values (auth.uid(), 'correction_presence', 'presences', v_p.id::text,
            jsonb_build_object('seance_id', p_seance_id, 'etudiant_id', p_etudiant_id,
                               'ancien', null, 'nouveau', p_statut, 'methode', 'manuel'),
            trim(p_motif));
  end if;
  return row_to_json(v_p);
end $$;

-- ---------------------------------------------------------------------
-- Enseignant : validation / refus d'une auto-déclaration
-- ---------------------------------------------------------------------
create or replace function public.traiter_auto_declaration(
  p_id uuid, p_valider boolean, p_motif text default null
) returns json language plpgsql security definer set search_path = public as $$
declare
  v public.auto_declarations;
  v_cours text;
  v_date date;
  v_motif text;
begin
  select * into v from public.auto_declarations where id = p_id for update;
  if not found then raise exception 'introuvable'; end if;
  if not (public.est_enseignant_seance(v.seance_id) or public.est_directeur()) then
    raise exception 'acces_refuse';
  end if;
  if v.statut <> 'en_attente' then raise exception 'deja_traitee'; end if;

  v_motif := coalesce(nullif(trim(p_motif), ''),
                      case when p_valider then 'Auto-déclaration validée : ' || v.motif
                           else 'Auto-déclaration refusée' end);
  perform set_config('app.motif', v_motif, true);

  update public.auto_declarations
  set statut = case when p_valider then 'validee' else 'refusee' end, traite_par = auth.uid()
  where id = p_id returning * into v;

  if p_valider then
    if v.type = 'retard' then
      insert into public.presences (seance_id, etudiant_id, statut, methode, valide_par, pointe_a)
      values (v.seance_id, v.etudiant_id, 'retard', 'auto_declaration', auth.uid(), now())
      on conflict (seance_id, etudiant_id) do update
        set statut = 'retard', methode = 'auto_declaration', valide_par = auth.uid(), justifiee = false;
    else
      insert into public.presences (seance_id, etudiant_id, statut, methode, valide_par, justifiee)
      values (v.seance_id, v.etudiant_id, 'absent', 'auto_declaration', auth.uid(), true)
      on conflict (seance_id, etudiant_id) do update
        set statut = 'absent', methode = 'auto_declaration', valide_par = auth.uid(), justifiee = true;
    end if;
  end if;

  select coalesce(c.nom_court, c.nom), s.date into v_cours, v_date
  from public.seances s join public.cours c on c.id = s.cours_id where s.id = v.seance_id;
  perform public._notifier(v.etudiant_id,
    case when p_valider then 'Auto-déclaration validée' else 'Auto-déclaration refusée' end,
    format('Votre %s du %s (%s) %s',
           case when v.type = 'retard' then 'retard' else 'absence' end,
           to_char(v_date, 'DD/MM'), v_cours,
           case when p_valider then 'est enregistré(e).' else 'n''a pas été acceptée.' end),
    'auto_declaration');
  return row_to_json(v);
end $$;

-- ---------------------------------------------------------------------
-- Réclamations
--   enseignant : en_attente → acceptee | refusee | transmise
--   étudiant   : refusee → transmise (recours auprès du directeur)
--   directeur  : en_attente | transmise → acceptee | refusee (décision finale)
-- ---------------------------------------------------------------------
create or replace function public.traiter_reclamation(
  p_id uuid, p_decision text, p_commentaire text
) returns json language plpgsql security definer set search_path = public as $$
declare
  v public.reclamations;
  v_seance uuid;
  v_dir boolean := public.est_directeur();
  v_cours text;
  v_date date;
  v_titre text;
  v_msg text;
begin
  select r.* into v from public.reclamations r where r.id = p_id for update;
  if not found then raise exception 'introuvable'; end if;
  select p.seance_id into v_seance from public.presences p where p.id = v.presence_id;
  if not (v_dir or public.est_enseignant_seance(v_seance)) then raise exception 'acces_refuse'; end if;
  if p_decision not in ('acceptee', 'refusee', 'transmise') then raise exception 'decision_invalide'; end if;
  if nullif(trim(p_commentaire), '') is null then raise exception 'motif_obligatoire'; end if;

  if v_dir then
    if v.statut not in ('en_attente', 'transmise') then raise exception 'deja_traitee'; end if;
    if p_decision = 'transmise' then raise exception 'decision_invalide'; end if;
  else
    if v.statut <> 'en_attente' then raise exception 'deja_traitee'; end if;
  end if;

  perform set_config('app.motif', trim(p_commentaire), true);
  update public.reclamations set
    statut = p_decision,
    decision_par = auth.uid(),
    avis_enseignant = case when v_dir then avis_enseignant else trim(p_commentaire) end,
    commentaire_decision = trim(p_commentaire)
  where id = p_id returning * into v;

  if p_decision = 'acceptee' then
    update public.presences set justifiee = true where id = v.presence_id and statut = 'absent';
  end if;

  select coalesce(c.nom_court, c.nom), s.date into v_cours, v_date
  from public.seances s join public.cours c on c.id = s.cours_id where s.id = v_seance;
  v_titre := case p_decision when 'acceptee' then 'Réclamation acceptée'
                             when 'refusee' then 'Réclamation refusée'
                             else 'Réclamation transmise' end;
  v_msg := case p_decision
    when 'acceptee' then format('%s · %s est maintenant justifiée', v_cours, to_char(v_date, 'DD/MM'))
    when 'refusee' then format('%s · %s : %s', v_cours, to_char(v_date, 'DD/MM'), trim(p_commentaire))
    else 'Le directeur examine votre dossier' end;
  perform public._notifier(v.etudiant_id, v_titre, v_msg, 'reclamation');
  return row_to_json(v);
end $$;

create or replace function public.contester_reclamation(p_id uuid, p_motif text)
returns json language plpgsql security definer set search_path = public as $$
declare
  v public.reclamations;
begin
  select * into v from public.reclamations where id = p_id and etudiant_id = auth.uid() for update;
  if not found then raise exception 'introuvable'; end if;
  if v.statut <> 'refusee' then raise exception 'recours_impossible'; end if;
  if v.decision_par is not null and exists (
       select 1 from public.profils where id = v.decision_par and role = 'directeur') then
    raise exception 'recours_impossible';   -- la décision du directeur est finale
  end if;
  if nullif(trim(p_motif), '') is null then raise exception 'motif_obligatoire'; end if;
  perform set_config('app.motif', 'Recours de l''étudiant : ' || trim(p_motif), true);
  update public.reclamations set statut = 'transmise', commentaire_decision = null
  where id = p_id returning * into v;
  return row_to_json(v);
end $$;

-- ---------------------------------------------------------------------
-- Statistiques (security invoker : la RLS filtre ce que chacun voit)
-- ---------------------------------------------------------------------
create or replace function public.stats_presences(
  p_debut date default null, p_fin date default null,
  p_classe text default null, p_cours_id uuid default null
) returns json language sql stable security invoker set search_path = public as $$
  with base as (
    select p.etudiant_id, p.statut, p.justifiee, s.id as seance_id, s.date,
           c.id as cours_id, coalesce(c.nom_court, c.nom) as cours, c.classe,
           pr.nom
    from public.presences p
    join public.seances s on s.id = p.seance_id
    join public.cours c on c.id = s.cours_id
    left join public.profils pr on pr.id = p.etudiant_id
    where (p_debut is null or s.date >= p_debut)
      and (p_fin is null or s.date <= p_fin)
      and (p_classe is null or c.classe = p_classe)
      and (p_cours_id is null or c.id = p_cours_id)
      and (public.est_directeur() or c.enseignant_id = auth.uid() or p.etudiant_id = auth.uid())
  ),
  par_etudiant as (
    select etudiant_id, nom, classe,
           count(*) filter (where statut = 'present') as presents,
           count(*) filter (where statut = 'retard') as retards,
           count(*) filter (where statut = 'absent') as absences,
           count(*) filter (where statut = 'absent' and not justifiee) as absences_nj,
           count(*) as total
    from base group by etudiant_id, nom, classe
  )
  select json_build_object(
    'total', (select count(*) from base),
    'taux', coalesce((select round(count(*) filter (where statut <> 'absent')::numeric / nullif(count(*), 0), 4) from base), 1),
    'nb_seances', (select count(distinct seance_id) from base),
    'retards', (select count(*) filter (where statut = 'retard') from base),
    'par_classe', coalesce((select json_agg(x order by x.classe) from (
        select classe, round(count(*) filter (where statut <> 'absent')::numeric / count(*), 4) as taux
        from base group by classe) x), '[]'),
    'par_cours', coalesce((select json_agg(x order by x.cours) from (
        select cours_id, cours, classe, count(distinct seance_id) as seances,
               round(count(*) filter (where statut <> 'absent')::numeric / count(*), 4) as taux
        from base group by cours_id, cours, classe) x), '[]'),
    'etudiants', coalesce((select json_agg(e order by e.absences desc, e.nom) from par_etudiant e), '[]')
  )
$$;

-- Étudiants dont les absences non justifiées approchent ou dépassent le seuil.
create or replace function public.etudiants_a_risque()
returns table (etudiant_id uuid, nom text, classe text, cours_id uuid, cours text, absences int, seuil int)
language sql stable security invoker set search_path = public as $$
  select p.etudiant_id, pr.nom, c.classe, c.id, coalesce(c.nom_court, c.nom),
         count(*)::int, (select seuil_exclusion from public.regles where id = 1)
  from public.presences p
  join public.seances s on s.id = p.seance_id
  join public.cours c on c.id = s.cours_id
  join public.profils pr on pr.id = p.etudiant_id
  where p.statut = 'absent' and not p.justifiee
  group by p.etudiant_id, pr.nom, c.classe, c.id, c.nom_court, c.nom
  having count(*) >= (select seuil_exclusion from public.regles where id = 1) - 1
  order by count(*) desc, pr.nom
$$;

-- ---------------------------------------------------------------------
-- Directeur : gestion des comptes
-- ---------------------------------------------------------------------
create or replace function public.gerer_compte(
  p_id uuid, p_role text, p_classe text, p_actif boolean, p_motif text default null
) returns json language plpgsql security definer set search_path = public as $$
declare
  v public.profils;
begin
  if not public.est_directeur() then raise exception 'acces_refuse'; end if;
  if p_role not in ('etudiant', 'enseignant', 'directeur') then raise exception 'role_invalide'; end if;
  if p_id = auth.uid() and (p_role <> 'directeur' or not p_actif) then
    raise exception 'action_interdite';   -- le directeur ne se retire pas ses propres droits
  end if;
  perform set_config('app.motif', coalesce(nullif(trim(p_motif), ''), 'Gestion des comptes'), true);
  update public.profils set role = p_role, actif = p_actif,
    classe = case when p_role = 'etudiant' then nullif(trim(p_classe), '') else null end
  where id = p_id
  returning * into v;
  if not found then raise exception 'introuvable'; end if;
  return json_build_object('id', v.id, 'role', v.role, 'classe', v.classe, 'actif', v.actif);
end $$;

-- Création d'un compte par le directeur (mot de passe provisoire fourni).
create or replace function public.creer_compte(
  p_email text, p_nom text, p_role text, p_classe text, p_mot_de_passe text
) returns uuid language plpgsql security definer set search_path = public, extensions as $$
declare
  v_id uuid := gen_random_uuid();
  v_email text := lower(trim(p_email));
begin
  if not public.est_directeur() then raise exception 'acces_refuse'; end if;
  if p_role not in ('etudiant', 'enseignant', 'directeur') then raise exception 'role_invalide'; end if;
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'email_invalide'; end if;
  if length(coalesce(p_mot_de_passe, '')) < 8 then raise exception 'mot_de_passe_faible'; end if;
  if exists (select 1 from auth.users where email = v_email) then raise exception 'email_existe'; end if;

  insert into auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, email_change, email_change_token_new, recovery_token
  ) values (
    '00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated',
    v_email, extensions.crypt(p_mot_de_passe, extensions.gen_salt('bf')), now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    jsonb_strip_nulls(jsonb_build_object('nom', trim(p_nom), 'role', p_role,
                                         'classe', nullif(trim(p_classe), ''))),
    now(), now(), '', '', '', ''
  );
  insert into auth.identities (id, user_id, provider_id, identity_data, provider, created_at, updated_at)
  values (gen_random_uuid(), v_id, v_id::text,
          jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true),
          'email', now(), now());

  perform set_config('app.motif', 'Compte créé par le directeur', true);
  update public.profils set actif = true where id = v_id;
  insert into public.audit_log (acteur_id, action, table_cible, cible_id, details, motif)
  values (auth.uid(), 'compte_cree', 'profils', v_id::text,
          jsonb_build_object('email', v_email, 'role', p_role), 'Compte créé par le directeur');
  return v_id;
end $$;

-- ---------------------------------------------------------------------
-- Directeur : planification d'une séance hebdomadaire sur N semaines
-- ---------------------------------------------------------------------
create or replace function public.planifier_seances(
  p_cours_id uuid, p_premiere date, p_heure_debut time, p_heure_fin time,
  p_salle text default null, p_semaines int default 1
) returns int language plpgsql security definer set search_path = public as $$
declare
  v_nb int;
begin
  if not public.est_directeur() then raise exception 'acces_refuse'; end if;
  if p_heure_fin <= p_heure_debut then raise exception 'horaire_invalide'; end if;
  if p_semaines not between 1 and 30 then raise exception 'semaines_invalides'; end if;
  insert into public.seances (cours_id, date, heure_debut, heure_fin, salle)
  select p_cours_id, p_premiere + 7 * k, p_heure_debut, p_heure_fin,
         coalesce(nullif(trim(p_salle), ''), (select salle from public.cours where id = p_cours_id))
  from generate_series(0, p_semaines - 1) k
  where not exists (select 1 from public.seances s where s.cours_id = p_cours_id
                    and s.date = p_premiere + 7 * k and s.heure_debut = p_heure_debut);
  get diagnostics v_nb = row_count;
  return v_nb;
end $$;

-- ---------------------------------------------------------------------
-- Droits d'exécution
-- ---------------------------------------------------------------------
revoke execute on function
  public.corriger_presence(uuid, uuid, text, text),
  public.traiter_auto_declaration(uuid, boolean, text),
  public.traiter_reclamation(uuid, text, text),
  public.contester_reclamation(uuid, text),
  public.stats_presences(date, date, text, uuid),
  public.etudiants_a_risque(),
  public.gerer_compte(uuid, text, text, boolean, text),
  public.creer_compte(text, text, text, text, text),
  public.planifier_seances(uuid, date, time, time, text, int)
from public, anon;
grant execute on function
  public.corriger_presence(uuid, uuid, text, text),
  public.traiter_auto_declaration(uuid, boolean, text),
  public.traiter_reclamation(uuid, text, text),
  public.contester_reclamation(uuid, text),
  public.stats_presences(date, date, text, uuid),
  public.etudiants_a_risque(),
  public.gerer_compte(uuid, text, text, boolean, text),
  public.creer_compte(text, text, text, text, text),
  public.planifier_seances(uuid, date, time, time, text, int)
to authenticated;

-- #####################################################################
-- 008_seed_sprint2.sql
-- #####################################################################
-- =====================================================================
-- ClassCheck — 008 : clôture automatique + données de test Sprint 2
--   - cloturer_seances_passees() : les séances oubliées (date passée,
--     jamais clôturées) passent en « clôturée », non-pointés → absent.
--   - 2e enseignante (Mme Salma, Réseaux), emploi du temps sur 8 semaines,
--     une réclamation et une auto-déclaration de démonstration.
-- Réexécutable. ⚠ Données de test : ne pas exécuter en production.
-- =====================================================================

create or replace function public.cloturer_seances_passees()
returns int language plpgsql security definer set search_path = public as $$
declare
  v record;
  v_nb int := 0;
begin
  if auth.uid() is not null and public.mon_role() not in ('enseignant', 'directeur') then
    raise exception 'acces_refuse';
  end if;
  for v in
    select s.id, c.classe from public.seances s join public.cours c on c.id = s.cours_id
    where s.statut <> 'cloturee'
      and (s.date + s.heure_fin) < (now() at time zone 'Africa/Tunis')
      and (auth.uid() is null or public.est_directeur() or c.enseignant_id = auth.uid())
  loop
    insert into public.presences (seance_id, etudiant_id, statut, methode)
    select v.id, p.id, 'absent', 'auto_cloture'
    from public.profils p
    where p.role = 'etudiant' and p.actif and p.classe = v.classe
    on conflict (seance_id, etudiant_id) do nothing;
    update public.seances set statut = 'cloturee', cloturee_a = now() where id = v.id;
    delete from public.qr_tokens where seance_id = v.id;
    insert into public.audit_log (acteur_id, action, table_cible, cible_id, details)
    values (auth.uid(), 'seance_cloturee', 'seances', v.id::text, '{"automatique": true}');
    v_nb := v_nb + 1;
  end loop;
  return v_nb;
end $$;
revoke execute on function public.cloturer_seances_passees() from public, anon;
grant execute on function public.cloturer_seances_passees() to authenticated;

-- ---------------------------------------------------------------------
-- Données de test
-- ---------------------------------------------------------------------
delete from auth.users where email = 'salma@ecole.tn';
do $$
declare
  v_id constant uuid := '00000000-0000-4000-a000-000000000003';
begin
  insert into auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, email_change, email_change_token_new, recovery_token
  ) values (
    '00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated',
    'salma@ecole.tn', extensions.crypt('Test1234!', extensions.gen_salt('bf')), now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"nom":"Mme Salma","role":"enseignant"}'::jsonb, now(), now(), '', '', '', ''
  );
  insert into auth.identities (id, user_id, provider_id, identity_data, provider, created_at, updated_at)
  values (gen_random_uuid(), v_id, v_id::text,
          jsonb_build_object('sub', v_id::text, 'email', 'salma@ecole.tn', 'email_verified', true),
          'email', now(), now());
  perform set_config('app.motif', 'Données de test', true);
  update public.profils set actif = true where id = v_id;
end $$;

-- BD avancées : enseignée par Mme Salma (comme sur les maquettes) ; nouveau cours Réseaux.
update public.cours set enseignant_id = '00000000-0000-4000-a000-000000000003'
where code = 'BDA-DSI2';
insert into public.cours (id, code, nom, nom_court, classe, salle, enseignant_id) values
  ('00000000-0000-4000-b000-000000000003', 'RES-DSI2', 'Réseaux informatiques', 'Réseaux',
   'DSI 2', 'Salle C3', '00000000-0000-4000-a000-000000000003')
on conflict (id) do nothing;

-- Séances passées oubliées → clôturées.
select public.cloturer_seances_passees();

-- Emploi du temps : semaine en cours + 8 semaines.
--   Flutter du lundi au samedi 10:00–12:00 (une séance chaque jour ouvré : pratique pour tester)
--   BD mar/jeu 14:00–16:00, Réseaux lun/mer 08:30–10:00.
with jours as (
  select d::date as d, extract(isodow from d)::int as dow
  from generate_series(public.aujourdhui()::timestamp,
                       (public.aujourdhui() + 56)::timestamp, interval '1 day') d
),
plan as (
  select d, '00000000-0000-4000-b000-000000000001'::uuid c, time '10:00' hd, time '12:00' hf, 'Salle B2' salle
  from jours where dow between 1 and 6
  union all
  select d, '00000000-0000-4000-b000-000000000002'::uuid, time '14:00', time '16:00', 'Salle A1'
  from jours where dow in (2, 4)
  union all
  select d, '00000000-0000-4000-b000-000000000003'::uuid, time '08:30', time '10:00', 'Salle C3'
  from jours where dow in (1, 3)
)
insert into public.seances (cours_id, date, heure_debut, heure_fin, salle)
select p.c, p.d, p.hd, p.hf, p.salle from plan p
where not exists (select 1 from public.seances s
                  where s.cours_id = p.c and s.date = p.d and s.heure_debut = p.hd);

-- Historique Réseaux (3 semaines passées, clôturées) pour les statistiques.
with jours as (
  select d::date as d from generate_series((public.aujourdhui() - 21)::timestamp,
                                           (public.aujourdhui() - 1)::timestamp, interval '1 day') d
  where extract(isodow from d) in (1, 3)
)
insert into public.seances (cours_id, date, heure_debut, heure_fin, salle, statut,
                            ouverte_a, fenetre_minutes, cloturee_a)
select '00000000-0000-4000-b000-000000000003', j.d, '08:30', '10:00', 'Salle C3', 'cloturee',
       (j.d + time '08:30') at time zone 'Africa/Tunis', 15, (j.d + time '10:00') at time zone 'Africa/Tunis'
from jours j
where not exists (select 1 from public.seances s
                  where s.cours_id = '00000000-0000-4000-b000-000000000003' and s.date = j.d);

insert into public.presences (seance_id, etudiant_id, statut, methode, pointe_a)
select s.id, e.id,
       case when e.id = '00000000-0000-4000-a000-000000000013' and extract(isodow from s.date) = 1
            then 'absent' else 'present' end,
       case when e.id = '00000000-0000-4000-a000-000000000013' and extract(isodow from s.date) = 1
            then 'auto_cloture' else 'qr_visage' end,
       case when e.id = '00000000-0000-4000-a000-000000000013' and extract(isodow from s.date) = 1
            then null else ((s.date + time '08:33') at time zone 'Africa/Tunis') end
from public.seances s
cross join (values ('00000000-0000-4000-a000-000000000011'::uuid),
                   ('00000000-0000-4000-a000-000000000012'::uuid),
                   ('00000000-0000-4000-a000-000000000013'::uuid)) e(id)
where s.cours_id = '00000000-0000-4000-b000-000000000003' and s.statut = 'cloturee'
on conflict (seance_id, etudiant_id) do nothing;

-- Une réclamation en attente (Sara, sa dernière absence) et une auto-déclaration (Omar).
delete from public.reclamations where etudiant_id in
  ('00000000-0000-4000-a000-000000000012', '00000000-0000-4000-a000-000000000013');
delete from public.auto_declarations where etudiant_id = '00000000-0000-4000-a000-000000000013';

insert into public.reclamations (presence_id, etudiant_id, motif)
select p.id, p.etudiant_id, 'J''étais malade, voici mon certificat médical.'
from public.presences p join public.seances s on s.id = p.seance_id
where p.etudiant_id = '00000000-0000-4000-a000-000000000012' and p.statut = 'absent'
order by s.date desc limit 1;

insert into public.auto_declarations (seance_id, etudiant_id, type, motif)
select s.id, '00000000-0000-4000-a000-000000000013', 'retard', 'Problème de transport'
from public.seances s
where s.cours_id = '00000000-0000-4000-b000-000000000001' and s.date = public.aujourdhui()
limit 1;

select c.nom_court, count(*) filter (where s.date >= public.aujourdhui()) as a_venir,
       count(*) filter (where s.statut = 'cloturee') as cloturees
from public.cours c join public.seances s on s.cours_id = c.id group by c.nom_court;


-- =====================================================================
-- Vérification finale (doit afficher 11 tables, 6 comptes, des séances)
-- =====================================================================
select
  (select count(*) from information_schema.tables where table_schema = 'public') as tables_public,
  (select count(*) from public.profils) as comptes,
  (select count(*) from public.cours) as cours,
  (select count(*) from public.seances where date >= public.aujourdhui()) as seances_a_venir,
  (select count(*) from storage.buckets where id = 'justificatifs') as bucket_justificatifs;
