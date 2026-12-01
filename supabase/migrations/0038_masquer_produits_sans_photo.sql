-- 0038 — Un produit sans photo ne reste pas publié (demande du client du 30 nov 2026, point 6)
--
-- Un acheteur en gros ne contacte pas un fournisseur pour un produit qu'il ne voit pas. Un produit sans photo est donc masqué
-- automatiquement (il passe à « inactif », ce qui le retire de la recherche, des fiches et des listes publiques) et il
-- redevient visible tout seul dès qu'une photo est ajoutée.
--   - `masque_sans_photo` distingue ce masquage automatique d'une désactivation voulue par le fournisseur : seul le premier est levé
--     automatiquement à l'ajout d'une photo.
--   - Retirer la dernière photo d'un produit le masque de nouveau.
--   - Tant qu'un produit n'a pas de photo, il ne peut pas être activé.
--
-- À exécuter dans Supabase : SQL Editor > New query > coller > Run. Sans danger si relancé. Après 0037.

alter table public.produit add column if not exists masque_sans_photo boolean not null default false;

create or replace function public.produit_masquer_sans_photo()
returns trigger
language plpgsql
as $$
begin
  if coalesce(new.photo_url, '') = '' then
    if new.actif then
      new.actif := false;
      new.masque_sans_photo := true;
    end if;
  elsif new.masque_sans_photo then
    new.actif := true;
    new.masque_sans_photo := false;
  end if;
  return new;
end;
$$;

drop trigger if exists produit_masquer_sans_photo on public.produit;
create trigger produit_masquer_sans_photo
  before insert or update on public.produit
  for each row execute function public.produit_masquer_sans_photo();

-- Produits déjà en ligne sans photo : masqués maintenant
update public.produit set actif = false, masque_sans_photo = true
where actif and coalesce(photo_url, '') = '';

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------------
-- VÉRIFICATION :
--   select nom, actif, masque_sans_photo, (coalesce(photo_url, '') <> '') as a_une_photo from public.produit order by nom;
--   -> aucun produit « actif » sans photo
--
-- Dans l'application : créer un produit avec photo (il reste visible) ; retirer toutes ses photos (il est masqué, avec la mention
-- « Masqué : ajoutez une photo ») ; en ajouter une (il redevient visible).
