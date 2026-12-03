// Aides de la messagerie : mise en forme, demande de devis, réponses rapides.
// Les messages envoyés aux fournisseurs (demande de devis, messages prêts) restent en français : les fournisseurs sont
// francophones et la demande de devis est relue par analyserDemande(). Seuls les libellés affichés sont traduits.
import { langueActive } from '../i18n/langueActive.js';

const locale = () => (langueActive() === 'en' ? 'en-GB' : 'fr-FR');

export const trierMessages = (messages = []) =>
  [...messages].sort((a, b) => new Date(a.date_envoi) - new Date(b.date_envoi));

export const formatHeure = (iso) => new Date(iso).toLocaleTimeString(locale(), { hour: '2-digit', minute: '2-digit' });
export const formatJour = (iso) => new Date(iso).toLocaleDateString(locale(), { weekday: 'long', day: 'numeric', month: 'long' });

// « Il y a 5 min », « Hier », « 12 sept. » pour la liste
export function formatRelatif(iso) {
  const date = new Date(iso);
  const minutes = Math.round((Date.now() - date) / 60000);
  const en = langueActive() === 'en';
  if (minutes < 1) return en ? 'Just now' : "À l'instant";
  if (minutes < 60) return `${minutes} min`;
  if (date.toDateString() === new Date().toDateString()) return formatHeure(iso);
  const hier = new Date(Date.now() - 86400000);
  if (date.toDateString() === hier.toDateString()) return en ? 'Yesterday' : 'Hier';
  return date.toLocaleDateString(locale(), { day: 'numeric', month: 'short' });
}

export const initiales = (nom = '') =>
  nom.split(/\s+/).filter(Boolean).slice(0, 2).map((m) => m[0]).join('').toUpperCase() || '?';

// ---- Demande de devis ----
// Le premier message d'un acheteur est une demande structurée, écrite sous forme de texte lisible :
//   Demande de devis
//   Produit : Pagne wax
//   Quantité souhaitée : 500 pièces
//   Livraison à : Bouaké
//   Délai maximum : Demain au plus tard
//
//   (message libre)
export const TITRE_DEVIS = 'Demande de devis';
// Demande de commande (bouton « Commander ») : même forme que le devis, mais le fournisseur la confirme dans la messagerie
export const TITRE_COMMANDE = 'Demande de commande';

export function composerDemande({ produit, quantite, unite, ville, delai, message, titre = TITRE_DEVIS }) {
  const lignes = [titre];
  if (produit) lignes.push(`Produit : ${produit}`);
  if (quantite) {
    const uniteAccordee = unite && Number(quantite) > 1 && unite !== 'kg' ? `${unite}s` : unite; // 500 pièces, 1 carton, 20 kg
    lignes.push(`Quantité souhaitée : ${quantite}${uniteAccordee ? ` ${uniteAccordee}` : ''}`);
  }
  if (ville) lignes.push(`Livraison à : ${ville}`);
  if (delai) lignes.push(`Délai maximum : ${delai}`);
  const libre = (message || '').trim();
  return libre ? `${lignes.join('\n')}\n\n${libre}` : lignes.join('\n');
}

export function analyserDemande(contenu = '') {
  const commande = contenu.startsWith(TITRE_COMMANDE);
  if (!commande && !contenu.startsWith(TITRE_DEVIS)) return null;
  const champs = [];
  const libre = [];
  let fin = false;
  contenu.split('\n').slice(1).forEach((ligne) => {
    if (fin) { libre.push(ligne); return; }
    const i = ligne.indexOf(' : ');
    if (i > 0 && i < 40) champs.push([ligne.slice(0, i), ligne.slice(i + 3)]);
    else fin = true;
  });
  return { champs, libre: libre.join('\n').trim(), type: commande ? 'commande' : 'devis' };
}

// Délai maximum souhaité par l'acheteur (demande du client du 2 déc 2026) : des délais courts et tenables, ou un jour précis.
// Des délais de plusieurs semaines n'ont pas de sens ici : l'acheteur ne reviendrait pas.
export const DELAIS_MAX = [['demain', 'Demain au plus tard'], ['2j', 'Dans 2 jours maximum'], ['date', 'Choisir un jour précis']];

// Texte écrit dans la demande à partir du choix (et de la date si l'acheteur choisit un jour précis)
export function texteDelaiMax(choix, date) {
  if (choix === 'demain') return 'Demain au plus tard';
  if (choix === '2j') return 'Dans 2 jours maximum';
  if (choix === 'date' && date) {
    const [a, m, j] = date.split('-').map(Number);
    return `Au plus tard le ${new Date(a, m - 1, j).toLocaleDateString('fr-FR', { weekday: 'long', day: 'numeric', month: 'long' })}`;
  }
  return '';
}

// « 2026-12-04 » pour demain, après-demain… (heure locale), pour borner le choix d'un jour précis
export function jourIso(decalage = 0) {
    const d = new Date();
    d.setDate(d.getDate() + decalage);
    return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

// ---- Réponses rapides (insérées dans le champ, jamais envoyées automatiquement) ----
export const REPONSES_FOURNISSEUR = [
  'Bonjour, merci pour votre demande.',
  'Oui, ce produit est disponible en stock.',
  'Pour cette quantité, le prix est de … F CFA l\'unité.',
  'Le délai de livraison est de … jours.',
  'Dans quelle ville souhaitez-vous être livré ?',
  'Pouvez-vous préciser la quantité souhaitée ?',
];
export const REPONSES_ACHETEUR = [
  'Quel est votre meilleur prix pour cette quantité ?',
  'Ce produit est-il disponible en stock ?',
  'Quel est le délai de livraison ?',
  'Pouvez-vous envoyer plus de photos ?',
  'Proposez-vous des échantillons ?',
  'Livrez-vous à … ?',
];

// Numéro, e-mail ou lien écrit dans un message : on prévient avant l'envoi (le masquage définitif est fait par la base)
export function contientCoordonnees(texte = '') {
  // Téléphone ivoirien (10 chiffres, souvent par paires, éventuellement précédé de +225) ou adresse e-mail.
  // Les montants (« 1 000 000 », groupes de 3 chiffres) ne déclenchent pas l'avertissement.
  return /(?:\+?225[\s.-]?)?\b\d{2}(?:[\s.-]?\d{2}){4}\b/.test(texte)
    || /[\w.+-]+@[\w-]+\.[\w.]+/.test(texte)
    || /(https?:\/\/|www\.)\S+/i.test(texte);
}

// Promesses interdites dans une fiche produit (même liste que la base, migration 0027) : renvoie ce qui a été trouvé
const PROMESSES = [
  ['une promesse de santé', /(guerit|guerir|guerison|soigne |soigner|remede|miracle|maigrir|minceur|perdre du poids|perte de poids|ventre plat|diminuer le ventre|reduire le ventre|bruler les graisses|brule[- ]graisse|anti[- ]?cancer|contre le cancer|contre le diabete|traite l.hypertension)/],
  ['une promesse de résultat', /(resultats? garantis?|efficacite garantie|100 ?% garanti|satisfait ou rembourse|resultat en [0-9]+ (jours|semaines|heures)|en [0-9]+ jours seulement)/],
  ['une promesse de livraison', /(livraison (gratuite|offerte|garantie|express|rapide garantie|partout)|livre(e|es|s)? en [0-9]+ ?h|livre(e|es|s)? partout)/],
];
export function promessesInterdites(texte = '') {
  const t = String(texte).normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();
  return PROMESSES.filter(([, motif]) => motif.test(t)).map(([nom]) => nom);
}

// ---- Premiers messages prêts à envoyer (fenêtre de contact) ----
// Pour l'acheteur qui ne sait pas quoi écrire : un clic envoie le message. Aucun n'a de partie à compléter.
export const PREMIERS_MESSAGES_PRODUIT = [
  { libelle: 'Quel est votre meilleur prix ?', texte: "Bonjour, ce produit m'intéresse. Quel est votre meilleur prix pour une commande en gros ?" },
  { libelle: 'Est-il disponible en stock ?', texte: 'Bonjour, ce produit est-il actuellement disponible en stock ?' },
  { libelle: 'Quel est le délai de livraison ?', texte: 'Bonjour, quel est votre délai de livraison pour ce produit ?' },
  { libelle: 'Quelles variantes proposez-vous ?', texte: 'Bonjour, quelles tailles, couleurs ou variantes sont disponibles pour ce produit ?' },
  { libelle: 'Proposez-vous des échantillons ?', texte: 'Bonjour, proposez-vous des échantillons avant une commande en gros ?' },
  { libelle: 'Je veux devenir revendeur régulier', texte: 'Bonjour, je souhaite revendre vos produits régulièrement. Quelles sont vos conditions pour un partenariat ?' },
];

export const PREMIERS_MESSAGES_FOURNISSEUR = [
  { libelle: 'Quels produits proposez-vous ?', texte: 'Bonjour, quels produits proposez-vous actuellement en gros ?' },
  { libelle: 'Envoyez-moi vos prix de gros', texte: "Bonjour, pouvez-vous m'indiquer vos prix de gros et vos quantités minimales de commande ?" },
  { libelle: 'Quelles sont vos conditions de livraison ?', texte: 'Bonjour, quelles sont vos conditions et vos délais de livraison ?' },
  { libelle: 'Je veux devenir revendeur régulier', texte: 'Bonjour, je souhaite revendre vos produits régulièrement. Quelles sont vos conditions pour un partenariat ?' },
];
