# LOOHOO Fournisseurs — À faire plus tard (priorités reportées)

Mis à jour le 3 décembre 2026. Ce fichier garde de côté ce qui n'est pas urgent pour le démarrage du terrain, pour ne rien perdre.

## 1. Brancher Brevo (priorité à fixer)

**Où on en est.** Aucun envoi d'e-mail n'existe dans le code (aucune référence à Brevo dans `src/` ni dans `api/`). Conséquences aujourd'hui :
- Supabase est en mode « inscription sans e-mail » (`mailer_autoconfirm`) : les comptes se créent sans confirmation, ça fonctionne.
- L'e-mail par défaut de Supabase n'écrit qu'aux membres de l'équipe (2 par heure) : **« Mot de passe oublié » est inutilisable pour un vrai fournisseur ou acheteur.**
- Aucune notification par e-mail : un fournisseur n'est pas prévenu quand un acheteur lui écrit (il voit seulement la cloche du site).

**Les étapes :**
1. Obtenir l'accès au registrar du nom de domaine **looh-oo.com** (côté client). Rien d'autre ne peut avancer sans lui.
2. Créer le compte Brevo, déclarer le domaine et l'expéditeur, ajouter les enregistrements DNS (SPF, DKIM, DMARC) et attendre la validation.
3. Supabase > Authentication > SMTP personnalisé : renseigner les identifiants SMTP de Brevo. « Mot de passe oublié » fonctionne alors pour tout le monde.
4. Décider si l'inscription exige la confirmation de l'e-mail. Le code sait déjà gérer ce cas (la modale de commande affiche « Confirmez votre e-mail ») : il suffit de désactiver `mailer_autoconfirm`. À ne faire qu'une fois l'envoi vérifié.
5. **Construire les notifications e-mail** (à écrire, rien n'existe) : nouvelle demande ou nouveau message vers le fournisseur, réponse vers l'acheteur. Contenu sans coordonnées, avec un lien vers la conversation, en moins d'une minute (spécification 7 du rapport du 22 nov). À faire dans une fonction serveur de `api/`, avec la clé `BREVO_API_KEY` en variable Vercel, **débrayable** : sans clé, aucun envoi et aucune erreur.
6. Tester avec un vrai fournisseur avant le lancement.

## 2. Avant le premier vrai fournisseur

- [ ] Exécuter `supabase/maintenance/reset_donnees_sauf_admin.sql` : il **supprime tous les comptes non admin** et les données de test. À faire avant que le premier vrai fournisseur s'inscrive, jamais après.
- [ ] Données de test à retirer (si on ne fait pas la remise à zéro) : le produit à 66 F CFA, le doublon « Mini fer à repasser », le second compte acheteur « RODRIGUE GUEDEU ».
- [ ] Hébergement : le site est sur une offre gratuite alors qu'il sert des vrais fournisseurs. Prévoir Vercel Pro (environ 20 $/mois, à confirmer) et une offre payante Supabase (l'offre gratuite se met en pause sans activité). Un garde anti-veille existe (`api/keep-alive.js`).
- [ ] Variables Vercel du projet : `CRON_SECRET` (sinon `nettoyer-conversations` échoue), `SUPABASE_SERVICE_ROLE_KEY`, `SITE_URL`.

## 3. Décisions du client (2 déc 2026)

- **E-mail gardé, pas de SMS ni de WhatsApp.** Le client ne veut pas de coûts supplémentaires. Les points 4 et 8 de sa liste (code de vérification par téléphone, connexion par SMS) sont **abandonnés**. L'inscription rapide actuelle (nom, téléphone, e-mail, mot de passe, dans la modale de la fiche produit) est jugée suffisante.
- Encore possible sans aucun coût, si le client le redemande : numéro WhatsApp (case « même numéro » cochée par défaut) et ville dans l'inscription de l'acheteur.
- Délai de commande : « délai maximum souhaité » (demain, 2 jours, ou un jour précis). **Fait.**

## 4. Chantiers à planifier

- **Commandes (point 5 du client)** : « Créer une commande » dans la discussion à la place de « Déclarer une affaire conclue ». C'est le module Commandes de la spécification 11 du rapport. Découpage proposé : phase A (environ 2 jours : créer depuis la discussion, confirmation de l'acheteur, vente comptée, stock diminué), phase B (statuts de suivi, onglet Commandes, confirmation automatique à 7 jours), phase C (écran admin, notifications, taux de refus). Non démarré, en attente de la validation du client.
- **Admin** : B5 (contrôle des promesses de santé sur les produits déjà en ligne), B10 (nom de l'administrateur dans le journal au lieu d'un identifiant). **La branche `yoann-dev` de Yoannta (refonte complète de l'admin) a divergé de `main`** : avant de la fusionner, il doit y reprendre les pages Formules et Doublons, le retrait de la commission et le correctif de rechargement des pages réservées.
- **Du rapport du 22 nov, pas encore faits** : notifications sur le téléphone, onglet « Mon compte » (changer mot de passe, téléphone, e-mail), collaborateurs, avis immédiats avec filtre, parrainage, import Excel, lien court au nom du fournisseur.
- **Site officiel (`loohoo`)** : le travail bilingue FR/EN est sur la branche `sauvegarde-site-officiel-fr-en`, **jamais fusionnée dans `main`**. L'apparence demandée le 30 nov (fond blanc, police Plus Jakarta Sans) n'est faite que sur la plateforme fournisseurs.
- **Formules** : le plafond de demandes est mesuré et affiché, mais pas appliqué (pas de mise en attente au-delà). Le paiement en ligne n'existe pas : « Choisir » enregistre une demande que l'équipe traite à la main depuis l'admin.
