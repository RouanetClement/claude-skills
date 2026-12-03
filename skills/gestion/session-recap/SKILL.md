---
name: session-recap
description: Maintient un bilan structuré par session Claude Code (un fichier par session, mis à jour à chaque déclenchement) depuis le transcript JSONL. Deux modes — automatique (hook Stop, silencieux) et manuel (invocation directe /session-recap, "fais un bilan de session", "recap de session", avec suivi d'exécution visible). Extrait tâches, outils, skills, corrections utilisateur, profil d'usage et suggestions. Écrit ou réécrit `<date>_<heure>_<sid8>_session-recap.md` dans $SECONDBRAIN_PATH/wiki/sessions/.
---

# session-recap — Point d'entrée

Génère un bilan de session, en **deux modes d'invocation**. Ce SKILL.md est un routeur : exécuter la routine dans l'ordre en chargeant la référence indiquée à chaque étape.

## Étape 0 — Détecter le mode

| Mode | Déclencheur | Transcript | Sortie chat |
|---|---|---|---|
| **auto** | message du hook Stop contenant `Transcript path: <path>` (et `Session id: <uuid>`) | fourni dans le message | **silencieux** — aucun texte, sauf erreur d'écriture |
| **manuel** | invocation directe (`/session-recap`, « fais un bilan de session ») **sans** `Transcript path:` | à localiser | **suivi visible** — étapes + chemin du fichier produit |

**Règle** : message contient `Transcript path:` → `auto`. Sinon → `manuel`.

**Identifiant de session** : `session_id` = valeur `Session id:` du message du hook (si différente de `unknown`), sinon nom du fichier transcript sans `.jsonl` (c'est l'UUID de session). `sid8` = ses 8 premiers caractères. **Un seul bilan par session** : chaque invocation régénère le bilan complet et réécrit le fichier existant (cf. `references/output.md` §3).

## Étape 1 — Pré-conditions

1. **Mode auto — tâche de fond en cours** : si une tâche de fond lancée par la session tourne encore (Agent ou Bash en `run_in_background`, Monitor, sous-session dont on attend le retour), stopper silencieusement : la session n'est pas à un point d'arrêt, le palier suivant la couvrira.
2. `$SECONDBRAIN_PATH` défini. Absent → auto : stopper silencieusement ; manuel : afficher `[session-recap] $SECONDBRAIN_PATH non défini` et stopper.
3. **Normaliser le chemin pour la plateforme courante.** `$SECONDBRAIN_PATH` peut être renseigné sous une forme non résoluble par l'outil `Write` :
   - forme WSL `/mnt/<lettre>/reste` → sur Windows natif, convertir en `<LETTRE>:/reste` (ex. `/mnt/c/Users/x` → `C:/Users/x`) ;
   - forme git-bash `/<lettre>/reste` → idem (`/c/Users/x` → `C:/Users/x`) ;
   - sur Linux/WSL, laisser le chemin tel quel.

   Vérifier que le chemin normalisé existe avant d'aller plus loin. Inexistant → auto : stopper silencieusement ; manuel : afficher `[session-recap] Vault introuvable : <chemin normalisé>` et stopper. Toutes les étapes suivantes utilisent **le chemin normalisé**.
4. Créer `<vault>/wiki/sessions/` si absent.
5. Transcript introuvable/illisible → auto : stopper silencieusement ; manuel : signaler l'erreur et stopper.

## Étape 2 — Router par phase

Exécuter les phases dans l'ordre ; charger chaque référence au moment de la phase.

| Phase | Action | Référence |
|---|---|---|
| A | Obtenir le transcript (localisation en mode manuel) + extraction **ciblée** (jamais un `Read` intégral) + repérage des sous-agents. Mode auto, session courte entièrement dans le contexte → extraction sautée | `references/extraction.md` |
| B | Identifier le type de session, puis extraire les 7 dimensions d'analyse | `references/dimensions.md` |
| C | Chercher le bilan existant de la session, construire le frontmatter YAML + le corps Markdown, puis créer ou réécrire le fichier | `references/output.md` |

## Règle universelle

- **Mode auto** : silence total dans le chat pendant toutes les phases ; seule exception, l'erreur d'écriture (`[session-recap] Erreur d'écriture : <message>`).
- **Mode manuel** : restituer un suivi lisible de chaque phase et, en fin de course, le chemin du bilan produit.
