-- 0040 — Côté administration : fin de la commission, formules suivies, badge « Vérifié » encadré, doublons (rapport du 22 nov 2026)
--
-- 1) Commission de 2 % supprimée (point S1) : le taux passe à 0 et plus aucun montant n'est calculé. Les anciennes lignes restent
--    consultables. Le modèle est l'abonnement par formules (migration 0033).
-- 2) Suivi des formules pour l'administration : admin_formules() (formule, demandes utilisées ce mois, demande en attente) et
--    traiter_demande_formule() (accepter = active la formule demandée, refuser = classe la demande).
-- 3) B2 — Le badge « Vérifié » ne peut plus être accordé sans les trois documents requis VÉRIFIÉS (RCCM, pièce d'identité,
--    attestation de résidence) et au moins une photo (de l'entreprise ou de terrain). Appliqué à toute modification faite avec un compte
--    connecté (donc aussi via l'administration) ; l'éditeur SQL et les migrations restent libres. Les badges déjà accordés ne bougent pas.
-- 4) B3 / B4 — admin_doublons() : numéros de téléphone partagés entre comptes (fournisseurs et acheteurs) et produits en double chez un
--    même fournisseur.
--
-- À exécuter dans Supabase : SQL Editor > New query > coller > Run. Sans danger si relancé. Après 0039.

-- 1) Commission : taux à 0
insert into public.parametre (cle, valeur) values ('taux_commission', '{"pourcent": 0}'::jsonb)
on conflict (cle) do update set valeur = '{"pourcent": 0}'::jsonb, maj = now();

-- 2) Suivi des formules
create or replace function public.admin_formules()
returns table(id uuid, nom text, statut text, formule text, abonnement_actif boolean, date_debut_abonnement date,
              demandes_utilisees integer, demandes_max integer, demande_en_attente jsonb)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Réservé à l''administrateur' using errcode = '42501';
  end if;
  return query
  select g.id, g.nom, g.statut, g.formule, g.abonnement_actif, g.date_debut_abonnement,
    (select count(*)::int from public.conversation c where c.grossiste_id = g.id and c.date_creation >= date_trunc('month', now())),
    (select (f ->> 'demandes_mois')::int from public.parametre p, jsonb_array_elements(p.valeur) f
      where p.cle = 'formules_abonnement' and f ->> 'code' = g.formule),
    (select jsonb_build_object('id', d.id, 'formule', d.formule, 'periode', d.periode, 'date', d.date_demande)
       from public.demande_formule d where d.grossiste_id = g.id and d.statut = 'en_attente'
       order by d.date_demande desc limit 1)
  from public.grossiste g
  order by (exists (select 1 from public.demande_formule d where d.grossiste_id = g.id and d.statut = 'en_attente')) desc, g.nom;
end;
$$;
revoke all on function public.admin_formules() from public, anon;
grant execute on function public.admin_formules() to authenticated;

create or replace function public.traiter_demande_formule(p_id uuid, p_accepter boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  d record;
begin
  if not public.is_admin() then
    raise exception 'Réservé à l''administrateur' using errcode = '42501';
  end if;
  select * into d from public.demande_formule where id = p_id and statut = 'en_attente' for update;
  if not found then
    raise exception 'Demande introuvable ou déjà traitée.';
  end if;
  if p_accepter then
    perform public.definir_formule_fournisseur(d.grossiste_id, d.formule);
  end if;
  update public.demande_formule
    set statut = case when p_accepter then 'traitee' else 'annulee' end, traite_par = auth.uid(), traite_le = now()
    where id = p_id;
  perform public.journaliser('formule_demande', 'grossiste', d.grossiste_id::text,
    jsonb_build_object('formule', d.formule, 'periode', d.periode, 'acceptee', p_accepter));
end;
$$;
revoke all on function public.traiter_demande_formule(uuid, boolean) from public, anon;
grant execute on function public.traiter_demande_formule(uuid, boolean) to authenticated;

-- 3) Le badge « Vérifié » exige les documents vérifiés et une photo
create or replace function public.grossiste_badge_exige_controle()
returns trigger
language plpgsql
as $$
declare
  manquants text[] := '{}';
  t text;
begin
  -- Éditeur SQL et migrations (pas de compte connecté) : aucune restriction
  if auth.uid() is null then
    return new;
  end if;
  if new.badge_verifie is true and (tg_op = 'INSERT' or old.badge_verifie is distinct from true) then
    foreach t in array array['rccm', 'piece_identite', 'attestation_residence'] loop
      if not exists (select 1 from public.document_fournisseur d where d.grossiste_id = new.id and d.type = t and d.statut = 'verifie') then
        manquants := manquants || case t when 'rccm' then 'RCCM' when 'piece_identite' then 'pièce d''identité' else 'attestation de résidence' end;
      end if;
    end loop;
    if not exists (select 1 from public.grossiste_photo p where p.grossiste_id = new.id)
       and not exists (select 1 from public.photo_terrain f where f.grossiste_id = new.id) then
      manquants := manquants || 'photo de l''entreprise ou de terrain';
    end if;
    if coalesce(array_length(manquants, 1), 0) > 0 then
      raise exception 'Badge « Vérifié » impossible : il manque (documents à vérifier, photo) : %', array_to_string(manquants, ', ')
        using errcode = '23514';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists grossiste_badge_exige_controle on public.grossiste;
create trigger grossiste_badge_exige_controle
  before insert or update of badge_verifie on public.grossiste
  for each row execute function public.grossiste_badge_exige_controle();

-- 4) Doublons : téléphones partagés et produits en double
create or replace function public.admin_doublons()
returns table(genre text, valeur text, nb integer, comptes jsonb)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Réservé à l''administrateur' using errcode = '42501';
  end if;
  return query
  with tel as (
    select 'fournisseur'::text as type, g.id, g.nom, right(regexp_replace(c.telephone, '\D', '', 'g'), 8) as cle, c.telephone as brut
      from public.grossiste g join public.grossiste_contact c on c.grossiste_id = g.id where coalesce(c.telephone, '') <> ''
    union all
    select 'acheteur', v.id, v.nom, right(regexp_replace(v.telephone, '\D', '', 'g'), 8), v.telephone
      from public.vendeur v where coalesce(v.telephone, '') <> ''
  )
  select 'telephone'::text, max(tel.brut), count(*)::int, jsonb_agg(jsonb_build_object('type', tel.type, 'id', tel.id, 'nom', tel.nom))
    from tel where length(tel.cle) >= 8 group by tel.cle having count(*) > 1
  union all
  select 'produit'::text, max(p.nom), count(*)::int,
         jsonb_agg(jsonb_build_object('type', 'produit', 'id', p.id, 'nom', p.nom, 'actif', p.actif, 'fournisseur', g.nom))
    from public.produit p join public.grossiste g on g.id = p.grossiste_id
    group by p.grossiste_id, lower(btrim(p.nom)) having count(*) > 1;
end;
$$;
revoke all on function public.admin_doublons() from public, anon;
grant execute on function public.admin_doublons() to authenticated;

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------------
-- VÉRIFICATION :
--   select valeur::text from public.parametre where cle = 'taux_commission';   -> {"pourcent": 0}
--   Dans l'administration, connecté : accorder le badge à un fournisseur sans documents vérifiés -> message « Badge « Vérifié » impossible : il manque … »
