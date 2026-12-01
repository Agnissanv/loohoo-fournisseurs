-- 0037 — Nouvelle liste de catégories (demande du client du 30 nov 2026, point 1)
--
-- Remplace les 17 catégories par les 21 du client. « Gadgets et nouveautés », la catégorie de lancement, passe en premier.
-- « Médecine traditionnelle » est créée mais MASQUÉE (active = false) : le client dira quand l'ouvrir. Une catégorie masquée
-- n'apparaît dans aucun formulaire ni filtre ; pour l'ouvrir : update public.categorie set active = true where nom = 'Médecine traditionnelle';
--
-- Les produits, les fournisseurs et les recherches sans résultat déjà en base sont reclassés (correspondance ci-dessous).
-- Une sous-catégorie qui n'existe plus dans la nouvelle liste est vidée (le produit garde sa catégorie).
-- Les catégories ne sont référencées que par leur nom (texte), aucune autre table ne dépend de leur identifiant.
--
-- À exécuter dans Supabase : SQL Editor > New query > coller > Run. Sans danger si relancé.

do $$
declare
  r record;
  v_id uuid;
begin
  create temp table _cat (ordre integer, nom text, active boolean, sous text[]) on commit drop;
  insert into _cat values
    (1,  'Gadgets et nouveautés', true, array['Gadgets maison', 'Gadgets cuisine', 'Gadgets beauté et soin', 'Gadgets auto', 'Gadgets électroniques', 'Gadgets sport et bien-être']),
    (2,  'Téléphonie et accessoires', true, array['Téléphones', 'Chargeurs et câbles', 'Écouteurs et enceintes', 'Coques et protections', 'Batteries externes']),
    (3,  'Électronique et informatique', true, array['TV et audio', 'Ordinateurs', 'Accessoires informatiques', 'Caméras et sécurité', 'Éclairage et solaire']),
    (4,  'Électroménager', true, array['Petit électroménager', 'Cuisson', 'Froid', 'Ventilation et climatisation']),
    (5,  'Maison et cuisine', true, array['Ustensiles de cuisine', 'Rangement', 'Linge de maison', 'Décoration', 'Entretien et nettoyage']),
    (6,  'Beauté et cosmétiques', true, array['Soins du visage et du corps', 'Cheveux, perruques et mèches', 'Maquillage', 'Parfums', 'Ongles']),
    (7,  'Santé et bien-être', true, array['Compléments alimentaires', 'Matériel médical', 'Hygiène', 'Massage et soin des pieds']),
    (8,  'Médecine traditionnelle', false, array['Plantes et tisanes', 'Préparations traditionnelles', 'Huiles et baumes']),
    (9,  'Mode et vêtements', true, array['Femme', 'Homme', 'Enfant', 'Sous-vêtements', 'Friperie']),
    (10, 'Pagnes et tissus', true, array['Wax', 'Bazin', 'Kita et tissus traditionnels', 'Tissus au mètre']),
    (11, 'Chaussures et sacs', true, array['Chaussures', 'Sacs', 'Maroquinerie']),
    (12, 'Bijoux, montres et accessoires', true, array['Bijoux', 'Montres', 'Lunettes', 'Accessoires de mode']),
    (13, 'Bébé et enfants', true, array['Jouets', 'Puériculture', 'Vêtements bébé']),
    (14, 'Sport et fitness', true, array['Matériel de musculation', 'Accessoires de fitness', 'Vêtements de sport', 'Ballons et sports collectifs']),
    (15, 'Alimentation et boissons', true, array['Épicerie', 'Boissons', 'Produits locaux transformés', 'Produits frais']),
    (16, 'Agriculture et élevage', true, array['Cacao et café', 'Céréales et tubercules', 'Intrants agricoles', 'Volaille et œufs', 'Pêche']),
    (17, 'Quincaillerie et bâtiment', true, array['Outillage', 'Matériaux', 'Plomberie', 'Électricité']),
    (18, 'Auto, moto et véhicules', true, array['Voitures neuves', 'Voitures d''occasion', 'Motos et tricycles', 'Camions et utilitaires', 'Pièces détachées', 'Accessoires', 'Pneus', 'Huiles et lubrifiants']),
    (19, 'Machines et équipements professionnels', true, array['Engins de BTP', 'Machines agricoles', 'Machines industrielles et de transformation', 'Groupes électrogènes', 'Équipements de restauration et de boulangerie']),
    (20, 'Emballage, papeterie et fournitures', true, array['Emballages et sachets', 'Fournitures scolaires', 'Fournitures de bureau']),
    (21, 'Autre', true, array[]::text[]);

  -- Correspondance ancienne catégorie -> nouvelle (les catégories qui gardent leur nom ne bougent pas)
  create temp table _map (ancien text, nouveau text) on commit drop;
  insert into _map values
    ('Textile et pagnes', 'Pagnes et tissus'),
    ('Mode et accessoires', 'Mode et vêtements'),
    ('Chaussures et maroquinerie', 'Chaussures et sacs'),
    ('Agriculture et agro-transformation', 'Agriculture et élevage'),
    ('Électronique et téléphonie', 'Électronique et informatique'),
    ('Informatique et bureau', 'Électronique et informatique'),
    ('Maison et décoration', 'Maison et cuisine'),
    ('Emballage et papeterie', 'Emballage, papeterie et fournitures'),
    ('Jouets et enfants', 'Bébé et enfants'),
    ('Auto et moto', 'Auto, moto et véhicules');

  update public.produit p set categorie = m.nouveau from _map m where p.categorie = m.ancien;
  update public.grossiste g set categorie = m.nouveau from _map m where g.categorie = m.ancien;
  update public.recherche_sans_resultat s set categorie = m.nouveau from _map m where s.categorie = m.ancien;

  -- Produits et fournisseurs de test qui étaient classés « Autre » ou dans une catégorie qui ne leur correspondait pas
  update public.produit set categorie = 'Gadgets et nouveautés', sous_categorie = 'Gadgets maison' where nom ilike 'MINI FER À REPASSER%';
  update public.produit set categorie = 'Sport et fitness', sous_categorie = 'Accessoires de fitness' where nom ilike 'ROUE ABDOMINALE%';
  update public.produit set categorie = 'Santé et bien-être', sous_categorie = 'Massage et soin des pieds' where nom ilike 'Patchs Kinoki%';
  update public.produit set categorie = 'Santé et bien-être', sous_categorie = null where nom = 'THE ULCERE';
  update public.grossiste set categorie = 'Gadgets et nouveautés' where nom = 'NOWOH' and categorie = 'Autre';
  update public.grossiste set categorie = 'Santé et bien-être' where nom = 'THE ULCERE';

  -- Remplacement de la liste
  delete from public.sous_categorie;
  delete from public.categorie;
  for r in select * from _cat order by ordre loop
    insert into public.categorie (nom, ordre, active) values (r.nom, r.ordre, r.active) returning id into v_id;
    insert into public.sous_categorie (categorie_id, nom, ordre, active)
      select v_id, s, row_number() over (), true from unnest(r.sous) as s;
  end loop;

  -- Une sous-catégorie qui n'existe plus dans la nouvelle liste est vidée
  update public.produit p set sous_categorie = null
  where p.sous_categorie is not null and not exists (
    select 1 from public.categorie c join public.sous_categorie s on s.categorie_id = c.id
    where c.nom = p.categorie and s.nom = p.sous_categorie
  );
end $$;

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------------
-- VÉRIFICATION :
--   select c.ordre, c.nom, c.active, (select count(*) from public.sous_categorie s where s.categorie_id = c.id) as sous
--   from public.categorie c order by c.ordre;
--   -> 21 lignes, « Gadgets et nouveautés » en premier, « Médecine traditionnelle » inactive, « Autre » dernière
--
--   select categorie, sous_categorie, count(*) from public.produit group by 1, 2 order by 1;
--   -> plus aucun produit dans une ancienne catégorie
