import React, { useEffect, useState } from 'react';
import { Check } from 'lucide-react';
import { recupererFormulesAbonnement, demanderFormule, recupererMaDemandeFormule } from '../api/fournisseurs.js';

const f = (n) => Number(n).toLocaleString('fr-FR');

// Formule du fournisseur, demandes reçues ce mois-ci, et les quatre formules visibles d'emblée avec leurs avantages (demande du client du 30 nov 2026).
// Les formules sont plafonnées par nouvelles demandes par mois ; les ventes ne déclenchent plus rien (migration 0033).
// Le plafond est mesuré et affiché, pas encore appliqué : à 100 %, l'équipe prend contact. « Choisir » enregistre une demande de
// changement de formule (migration 0039) : pas de paiement en ligne pour l'instant, l'équipe contacte le fournisseur.
export default function BlocAbonnement({ abonnement }) {
  const [formules, setFormules] = useState(null);
  const [demande, setDemande] = useState(null); // demande de formule en attente
  const [choix, setChoix] = useState(null); // code de la formule dont on choisit la période
  const [envoi, setEnvoi] = useState(false);
  const [erreur, setErreur] = useState('');
  const [confirmation, setConfirmation] = useState('');

  useEffect(() => {
    recupererFormulesAbonnement().then(setFormules);
    recupererMaDemandeFormule().then(setDemande);
  }, []);
  if (!abonnement || abonnement.formule === undefined) return null; // migration 0033 pas encore exécutée

  const { formule, demandes_utilisees: utilisees, demandes_max: max } = abonnement;
  const niveaux = (formules?.niveaux || []).filter((n) => n.code);
  const courante = niveaux.find((n) => n.code === formule);
  const illimite = max == null;
  const pourcent = illimite ? 0 : Math.min(100, Math.round((utilisees / Math.max(1, max)) * 100));
  const atteint = !illimite && utilisees >= max;
  const proche = !illimite && !atteint && pourcent >= 80;
  const couleur = atteint ? 'var(--loo-rouge)' : proche ? 'var(--loo-orange)' : undefined;

  async function envoyer(code, periode) {
    setEnvoi(true);
    setErreur('');
    try {
      await demanderFormule(code, periode);
      setDemande({ formule: code, periode });
      setChoix(null);
      const n = niveaux.find((x) => x.code === code);
      setConfirmation(`Demande enregistrée : formule ${n?.nom || code}, paiement ${periode === 'annuel' ? 'annuel' : 'mensuel'}. Notre équipe vous contacte pour activer la formule et convenir du paiement.`);
    } catch (err) {
      setErreur(err.message || "La demande n'a pas pu être enregistrée. Réessayez dans un instant.");
    } finally {
      setEnvoi(false);
    }
  }

  return (
    <div className="esp-carte">
      <h2 className="esp-carte-titre">
        <span>Votre formule : {courante?.nom || 'Départ'}</span>
        <span className="esp-aide" style={{ margin: 0 }}>{illimite ? `${f(utilisees)} demandes ce mois-ci` : `${f(utilisees)} / ${f(max)} demandes`}</span>
      </h2>

      {!illimite && (
        <div className="esp-progression" role="progressbar" aria-valuenow={Math.min(utilisees, max)} aria-valuemin={0} aria-valuemax={max} aria-label="Nouvelles demandes reçues ce mois-ci">
          <div style={{ width: `${pourcent}%`, background: couleur }} />
        </div>
      )}

      <p style={{ margin: '0.7rem 0 0', fontSize: '0.9rem', lineHeight: 1.55, color: couleur, fontWeight: atteint || proche ? 600 : 400 }}>
        {illimite
          ? 'Vous recevez toutes les demandes des acheteurs, sans plafond.'
          : atteint
            ? `Vous avez atteint les ${f(max)} demandes de votre formule ce mois-ci. Choisissez une formule supérieure ci-dessous : notre équipe vous contacte pour l'activer.`
            : proche
              ? `Vous avez utilisé ${pourcent} % de vos demandes du mois. Il en reste ${f(max - utilisees)}.`
              : `Votre formule comprend jusqu'à ${f(max)} nouvelles demandes par mois. Il vous en reste ${f(max - utilisees)}.`}
      </p>
      <p className="esp-aide" style={{ margin: '0.4rem 0 0' }}>
        Une demande, c'est un acheteur qui vous écrit pour la première fois. Les échanges déjà ouverts ne comptent pas. Le compteur repart de zéro le 1er de chaque mois.
      </p>

      {confirmation && <p className="formule-confirmation" role="status"><Check size={16} aria-hidden="true" /> {confirmation}</p>}
      {erreur && <p role="alert" style={{ color: 'var(--loo-rouge)', fontWeight: 600, fontSize: '0.86rem', margin: '0.6rem 0 0' }}>{erreur}</p>}

      {niveaux.length > 0 && (
        <div className="formules-grille" aria-label="Les formules LOOHOO">
          {niveaux.map((n) => {
            const estCourante = n.code === formule;
            const gratuite = !n.mensuel;
            const enAttente = demande?.formule === n.code;
            const economie = n.mensuel * 12 - n.annuel;
            return (
              <div key={n.code} className={`formule-carte${estCourante ? ' formule-courante' : ''}`}>
                <div className="formule-entete">
                  <strong>{n.nom}</strong>
                  {estCourante && <span className="esp-puce esp-puce-vert">Votre formule</span>}
                </div>
                <div className="formule-prix">
                  {gratuite ? 'Gratuit' : <>{f(n.mensuel)} F CFA<span> / mois</span></>}
                </div>
                {!gratuite && <div className="esp-aide" style={{ margin: 0 }}>ou {f(n.annuel)} F CFA par an{economie > 0 ? ` (${f(economie)} F d'économie)` : ''}</div>}
                <ul className="formule-avantages">
                  <li><Check size={14} aria-hidden="true" /> <span>{n.demandes_mois == null ? 'Demandes illimitées' : `${f(n.demandes_mois)} demandes par mois`}</span></li>
                  {(n.avantages || []).slice(1).map((a) => (
                    <li key={a}><Check size={14} aria-hidden="true" /> <span>{a}</span></li>
                  ))}
                </ul>
                {estCourante || gratuite ? null : enAttente ? (
                  <button type="button" className="btn btn-outline" disabled>Demande envoyée</button>
                ) : choix === n.code ? (
                  <div className="formule-periodes">
                    <button type="button" className="btn btn-primary" disabled={envoi} onClick={() => envoyer(n.code, 'mensuel')}>Mensuel : {f(n.mensuel)} F</button>
                    <button type="button" className="btn btn-primary" disabled={envoi} onClick={() => envoyer(n.code, 'annuel')}>Annuel : {f(n.annuel)} F</button>
                    <button type="button" className="btn btn-outline" disabled={envoi} onClick={() => setChoix(null)}>Annuler</button>
                  </div>
                ) : (
                  <button type="button" className="btn btn-primary" onClick={() => { setChoix(n.code); setErreur(''); setConfirmation(''); }}>Choisir</button>
                )}
              </div>
            );
          })}
        </div>
      )}
      <p className="esp-aide" style={{ margin: '0.8rem 0 0' }}>Rien n'est prélevé sur vos ventes. Le badge « Vérifié » ne s'achète pas : il est accordé par l'équipe après contrôle, quelle que soit la formule.</p>
    </div>
  );
}
