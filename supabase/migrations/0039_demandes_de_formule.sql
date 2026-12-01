-- 0039 — Formules visibles avec avantages et bouton « Choisir » (demande du client du 30 nov 2026, point 9)
--
-- Le paiement en ligne (Mobile Money) n'existe pas encore : « Choisir » enregistre une DEMANDE DE CHANGEMENT DE FORMULE que
-- l'équipe voit et traite (elle contacte le fournisseur, convient du paiement, puis active la formule avec
-- definir_formule_fournisseur, migration 0033). Rien n'est promis automatiquement.
--
-- 1) Les avantages de chaque formule sont dans le paramètre `formules_abonnement` (champ `avantages`), donc modifiables sans
--    redéployer le site. On n'y met que ce que la plateforme tient aujourd'hui ; les avantages prévus (position dans les
--    résultats, demandes reçues en avance, etc.) s'ajouteront quand ils seront construits.
-- 2) Table `demande_formule` : une demande en attente par fournisseur (la dernière remplace la précédente). Le fournisseur
--    voit les siennes ; l'administration voit toutes et les marque « traitée ».
--
-- À exécuter dans Supabase : SQL Editor > New query > coller > Run. Sans danger si relancé. Après 0038.

-- 1) Avantages dans les formules (ajoutés seulement s'ils n'existent pas déjà)
update public.parametre
set valeur = (
  select jsonb_agg(
    case f ->> 'code'
      when 'depart' then f || '{"avantages": ["20 nouvelles demandes d''acheteurs par mois", "Messagerie directe avec les acheteurs", "Statistiques de votre profil et de vos produits", "Badge « Vérifié » après contrôle de vos documents"]}'::jsonb
      when 'plus'   then f || '{"avantages": ["60 nouvelles demandes d''acheteurs par mois", "Tout ce qui est inclus dans Départ"]}'::jsonb
      when 'pro'    then f || '{"avantages": ["200 nouvelles demandes d''acheteurs par mois", "Tout ce qui est inclus dans Plus"]}'::jsonb
      when 'elite'  then f || '{"avantages": ["Demandes d''acheteurs illimitées", "Tout ce qui est inclus dans Pro"]}'::jsonb
      else f end
    order by (f ->> 'niveau')::int)
  from jsonb_array_elements(valeur) f
), maj = now()
where cle = 'formules_abonnement' and valeur::text not like '%avantages%';

-- 2) Demandes de changement de formule
create table if not exists public.demande_formule (
  id uuid primary key default gen_random_uuid(),
  grossiste_id uuid not null references public.grossiste(id) on delete cascade,
  formule text not null check (formule in ('plus', 'pro', 'elite')),
  periode text not null default 'mensuel' check (periode in ('mensuel', 'annuel')),
  statut text not null default 'en_attente' check (statut in ('en_attente', 'traitee', 'annulee')),
  date_demande timestamptz not null default now(),
  traite_par uuid,
  traite_le timestamptz
);
create index if not exists demande_formule_statut on public.demande_formule (statut, date_demande desc);

alter table public.demande_formule enable row level security;

drop policy if exists demande_formule_lecture on public.demande_formule;
create policy demande_formule_lecture on public.demande_formule for select to authenticated
  using (public.is_admin() or exists (select 1 from public.grossiste g where g.id = grossiste_id and g.user_id = auth.uid()));

drop policy if exists demande_formule_admin on public.demande_formule;
create policy demande_formule_admin on public.demande_formule for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

revoke all on public.demande_formule from public, anon;
grant select on public.demande_formule to authenticated;
grant update on public.demande_formule to authenticated; -- limité aux admins par la règle ci-dessus
grant all on public.demande_formule to service_role;

-- Le fournisseur demande une formule (une seule demande en attente à la fois : la dernière remplace la précédente)
create or replace function public.demander_formule(p_formule text, p_periode text default 'mensuel')
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_grossiste uuid;
  v_actuelle text;
begin
  select id, formule into v_grossiste, v_actuelle from public.grossiste where user_id = auth.uid();
  if v_grossiste is null then
    raise exception 'Aucun profil fournisseur pour ce compte.' using errcode = '42501';
  end if;
  if p_formule not in ('plus', 'pro', 'elite') then
    raise exception 'Formule inconnue.';
  end if;
  if p_periode not in ('mensuel', 'annuel') then
    raise exception 'Période inconnue.';
  end if;
  if p_formule = v_actuelle then
    raise exception 'C''est déjà votre formule.';
  end if;
  update public.demande_formule set statut = 'annulee'
    where grossiste_id = v_grossiste and statut = 'en_attente';
  insert into public.demande_formule (grossiste_id, formule, periode) values (v_grossiste, p_formule, p_periode);
end;
$$;
revoke all on function public.demander_formule(text, text) from public, anon;
grant execute on function public.demander_formule(text, text) to authenticated;

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------------
-- POUR L'ADMINISTRATION (à transmettre) : demandes à traiter
--   select d.date_demande, g.nom, d.formule, d.periode from public.demande_formule d
--   join public.grossiste g on g.id = d.grossiste_id where d.statut = 'en_attente' order by d.date_demande;
-- Après avoir contacté le fournisseur : select public.definir_formule_fournisseur('<id>', 'pro');
-- puis : update public.demande_formule set statut = 'traitee', traite_le = now() where id = '<id de la demande>';
