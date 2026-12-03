#!/usr/bin/env bash
# CLAUDE_HOOK_EVENT: Stop
#
# Hook Stop : génère un bilan de session dans SecondBrain.
# Tous les SESSION_RECAP_THRESHOLD échanges, renvoie `decision: block` avec
# des instructions demandant à Claude d'invoquer le skill session-recap.
#
# Variables d'environnement :
#   SESSION_RECAP_DISABLED   — "true" pour désactiver (par projet)
#   SESSION_RECAP_THRESHOLD  — cadence de déclenchement (défaut: 5)
#   SESSION_RECAP_COOLDOWN_MIN — délai minimal entre deux bilans d'une même
#                              session, en minutes (défaut: 15 ; 0 = aucun)
#   SECONDBRAIN_PATH         — chemin du vault SecondBrain (requis pour le skill)
#   _TEST_COUNTER_FILE       — override du fichier compteur (tests uniquement)
#   _TEST_NOW                — override de l'horloge, en secondes epoch (tests)
#
# Le skill tient UN bilan par session (fichier suffixé par le session_id),
# mis à jour à chaque palier : le hook transmet donc le session_id.
#
# Note : le compteur est indexé sur `session_id` du payload (stable et unique
#        par session). `$PPID` n'est pas utilisable : il vaut 1 sous git-bash,
#        ce qui faisait partager un unique compteur à toutes les sessions.

set -euo pipefail

INPUT=$(cat)

# ── 1. Extraire les champs du payload (une seule passe) ─────────────────────
# Échec de node (absent, etc.) → sortie silencieuse : on préfère ne pas
# déclencher un bilan sur un payload qu'on n'a pas pu lire.
PAYLOAD_FIELDS=$(node -e "
try {
  const j = JSON.parse(require('fs').readFileSync(0,'utf8'));
  process.stdout.write([
    String(j.stop_hook_active || false),
    j.session_id || '',
    j.transcript_path || ''
  ].join('\t'));
} catch(e) { process.stdout.write('false\t\t'); }
" <<< "$INPUT") || exit 0

IFS=$'\t' read -r STOP_HOOK_ACTIVE SESSION_ID TRANSCRIPT_PATH <<< "$PAYLOAD_FIELDS"

# ── 2. Prévenir les boucles infinies ────────────────────────────────────────
# Le tour déclenché par `decision: block` repasse ici avec stop_hook_active=true.
[ "$STOP_HOOK_ACTIVE" = "true" ] && exit 0

# ── 3. Vérifier la désactivation par projet ─────────────────────────────────
[ "${SESSION_RECAP_DISABLED:-}" = "true" ] && exit 0

# ── 4. Gérer le compteur de session ─────────────────────────────────────────
THRESHOLD="${SESSION_RECAP_THRESHOLD:-5}"
[[ "$THRESHOLD" =~ ^[1-9][0-9]*$ ]] || THRESHOLD=5

SESSION_KEY="${SESSION_ID//[^A-Za-z0-9_-]/_}"
[ -z "$SESSION_KEY" ] && SESSION_KEY="fallback_$$"

COUNTER_FILE="${_TEST_COUNTER_FILE:-${TMPDIR:-/tmp}/.claude_session_${SESSION_KEY}.counter}"

if [ -f "$COUNTER_FILE" ]; then
  COUNT=$(cat "$COUNTER_FILE")
else
  COUNT=0
fi
[[ "$COUNT" =~ ^[0-9]+$ ]] || COUNT=0

COUNT=$((COUNT + 1))
echo "$COUNT" > "$COUNTER_FILE"

# Déclenchement à chaque multiple du seuil (5, 10, 15…) : le dernier bilan
# d'une session longue couvre ainsi toute la session, et non ses 5 premiers
# échanges. Sans le modulo, un bilan serait écrit à *chaque* tour passé le seuil.
[ "$((COUNT % THRESHOLD))" -ne 0 ] && exit 0

# ── 4 bis. Délai minimal entre deux bilans ──────────────────────────────────
# Une session très active (orchestrateur, échanges d'un mot depuis le
# téléphone) franchit un palier toutes les quelques minutes : sans ce délai,
# le bilan serait régénéré en boucle. Le palier sauté est simplement perdu ;
# le suivant couvrira toute la session.
COOLDOWN_MIN="${SESSION_RECAP_COOLDOWN_MIN:-15}"
[[ "$COOLDOWN_MIN" =~ ^[0-9]+$ ]] || COOLDOWN_MIN=15

STAMP_FILE="${COUNTER_FILE%.counter}.last"
NOW="${_TEST_NOW:-$(date +%s)}"

if [ "$COOLDOWN_MIN" -gt 0 ] && [ -f "$STAMP_FILE" ]; then
  LAST=$(cat "$STAMP_FILE")
  [[ "$LAST" =~ ^[0-9]+$ ]] || LAST=0
  [ $((NOW - LAST)) -lt $((COOLDOWN_MIN * 60)) ] && exit 0
fi

# ── 5. Trouver le transcript JSONL ───────────────────────────────────────────
if [ -z "$TRANSCRIPT_PATH" ]; then
  TRANSCRIPT_PATH=$(find "$HOME/.claude/projects" -name "*.jsonl" 2>/dev/null \
    -exec ls -t {} + 2>/dev/null | head -1 || true)
fi

[ -z "$TRANSCRIPT_PATH" ] && exit 0

echo "$NOW" > "$STAMP_FILE"

# ── 6. Rendre la main à Claude ───────────────────────────────────────────────
# `decision: block` est le seul mécanisme qui réinjecte des instructions dans
# le contexte du modèle sur un hook Stop. `systemMessage` ne fait qu'afficher
# un avertissement à l'utilisateur — le modèle ne le voit jamais.
REASON="Session recap threshold reached (${COUNT} exchanges). Invoke the session-recap skill in auto mode: stay silent in the chat and produce no user-facing text apart from a write error. Update this session's existing recap if there is one. Session id: ${SESSION_ID:-unknown}. Transcript path: ${TRANSCRIPT_PATH}"

node -e "process.stdout.write(JSON.stringify({decision: 'block', reason: process.argv[1]}) + '\n')" -- "$REASON"

exit 0
