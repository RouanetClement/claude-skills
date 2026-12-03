# Construction & écriture du bilan

## 1. Frontmatter YAML

```
---
session_id: <uuid de la session>
date: YYYY-MM-DD          # création du bilan, conservée aux mises à jour
heure: "HH:MM"            # idem
maj: "YYYY-MM-DD HH:MM"   # dernière réécriture ; absent à la création
nb_maj: N                 # nombre de réécritures ; absent (ou 0) à la création
projet: <basename du dépôt git de la session>
repo: <owner/repo de origin, omis si absent>
repos: [owner/a, owner/b] # uniquement si plusieurs dépôts touchés
type_session: <dev|cv|content|gestion|multi|exploration>
mode_invocation: <auto|manuel>
skills_utilises:
  - <skill-name>
outils_principaux:
  - <outil>
technos:          # présent uniquement si type_session=dev
  - <techno>
methodologie:     # présent uniquement si type_session=dev
  - <TDD|BDD>
nb_echanges: N           # total de la session depuis son début
sous_agents_invoques: N
---
```

Règles de calcul :
- **`projet`** = basename de `git rev-parse --show-toplevel` exécuté depuis le **cwd de la session** (premier champ `cwd` du transcript). Cwd hors dépôt mais travail dans un seul dépôt en dessous → ce dépôt ; sinon fallback : basename du cwd. Jamais un dossier parent quand un dépôt est identifiable (ex. `uc-suivi-prod`, pas `suivi-prod-grist`).
- **`repo`** = `owner/repo` extrait de `git remote get-url origin` du même dépôt.
- **`repos`** = liste des `owner/repo` si la session a modifié ou commité dans plusieurs dépôts (dont `repo`) ; omis sinon.
- **`nb_echanges`** = nombre total de prompts utilisateur de la session (pas un delta depuis le bilan précédent, pas le compteur du hook).

## 2. Corps Markdown

```
## Résumé exécutif
<1-2 phrases : objectif principal + résultat global>

## Tâches demandées
- [x] ...
- [ ] ...

## Skills & outils utilisés
| Skill / Outil | Usages | Contexte |
|---|---|---|

## Contexte technique
<présent uniquement si type_session=dev>

## Instructions, corrections & précisions de l'utilisateur
- "..."

## Profil d'usage observé
<patterns détectés>

## Sous-agents
<présent uniquement si sous_agents_invoques > 0>

## Suggestions
### Nouveaux skills candidats
- `<nom>` — <raison>

### Améliorations de skills existants
- `<skill>` : <amélioration>
```

## 3. Écrire le fichier — un bilan par session

`<vault>` est le `$SECONDBRAIN_PATH` **normalisé à l'étape 1 du SKILL.md** (jamais la valeur brute : une forme `/mnt/c/...` échoue sous Windows natif). `session_id` et `sid8` : cf. SKILL.md étape 0.

**a. Chercher le bilan existant** dans `<vault>/wiki/sessions/` : un fichier dont le nom contient `_<sid8>` **ou** dont le frontmatter contient `session_id: <uuid>` (ex. `Grep` sur `session_id: <uuid>` en mode `files_with_matches`).

**b. Trouvé → mise à jour** : régénérer le bilan **complet** de la session (toutes les dimensions, depuis le début, pas un ajout incrémental) et réécrire **ce même fichier** :
- conserver `date` et `heure` d'origine (et donc le nom du fichier) ;
- renseigner `maj: "YYYY-MM-DD HH:MM"` (maintenant) et incrémenter `nb_maj` (absent → 1).

Plusieurs fichiers trouvés (doublons hérités) → réécrire le plus ancien, laisser les autres en l'état.

**c. Absent → création** : `<vault>/wiki/sessions/YYYY-MM-DD_HH-MM_<sid8>_session-recap.md` (date/heure de création). Suffixe thème optionnel toléré : `YYYY-MM-DD_HH-MM_<sid8>-<theme>_session-recap.md`. Le `sid8` évite les collisions entre sessions parallèles dont les bilans tombent à la même minute.

Écrire via l'outil `Write` (lire le fichier existant au préalable en cas de mise à jour).
- **Mode auto** : aucun texte visible dans le chat. Si Write échoue : afficher uniquement `[session-recap] Erreur d'écriture : <message>`.
- **Mode manuel** : après écriture, restituer le suivi d'exécution (étapes franchies, mode détecté, chemin du fichier produit). Si Write échoue : signaler l'erreur.

## 4. Versionnement du bilan

Le bilan est écrit (ou réécrit) **sans commit**. Il ne doit pas rester orphelin (cas observé : recap du 16/10 resté hors Git une semaine). Les recaps nouveaux ou modifiés sont commités par le briefing quotidien (`secondbrain-morning-briefing` §4.5) ou par `secondbrain-publish`, qui inclut par défaut les `wiki/sessions/*.md` non suivis.

- **Mode auto** : ne **jamais** committer ni pousser (action sortante, et le mode est silencieux).
- **Mode manuel** : terminer la restitution par une ligne *« Bilan non commité — je le publie (`secondbrain-publish`) ? »*.
