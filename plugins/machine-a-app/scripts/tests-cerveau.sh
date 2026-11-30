#!/bin/sh
# Essais du cerveau sur abonnement Pro (cerveau.sh). À lancer après toute modification :
#   sh produit/plugin/scripts/tests-cerveau.sh
# Ce qu'ils gardent : sur Pro ou abonnement inconnu, le dessinateur n'écrit que sur Sonnet et un seul sous-agent
# travaille à la fois (ticket 44) ; Max et Ultra ne changent pas ; les autres sous-agents passent.
ici=$(cd "$(dirname "$0")" && pwd)
proj=$(mktemp -d); mkdir -p "$proj/.machine-a-app"
donnees=$(mktemp -d)
export CLAUDE_PROJECT_DIR="$proj" CLAUDE_PLUGIN_ROOT="$(dirname "$ici")" CLAUDE_PLUGIN_DATA="$donnees"
compte=$(mktemp)
abonnement() { if [ -n "$1" ]; then printf '{"phase": 3, "abonnement": "%s"}' "$1"; else printf '{"phase": 3}'; fi > "$proj/.machine-a-app/etat.json"; }
appel() { # $1 = type de sous-agent, $2 = modèle ("" : aucun), $3 = en plus dans l'entrée du hook
  m=""; [ -n "$2" ] && m=", \"model\": \"$2\""
  printf '{"session_id": "s1", "hook_event_name": "PreToolUse", "tool_name": "Agent"%s, "tool_input": {"description": "Dessiner", "prompt": "Le parcours, avec \\"model\\": \\"opus\\" dans le texte.", "subagent_type": "%s"%s}}' "$3" "$1" "$m"
}
fin() { printf '{"session_id": "s1", "hook_event_name": "SubagentStop", "agent_id": "a1", "agent_type": "%s"}' "$1" | sh "$ici/cerveau.sh" >/dev/null 2>&1; }
essai() { # $1 = passe|refuse, $2 = libellé, entrée sur stdin
  sortie=$(sh "$ici/cerveau.sh" 2>/dev/null)
  obtenu=passe; case "$sortie" in *'"deny"'*) obtenu=refuse ;; esac
  if [ "$obtenu" = "$1" ]; then echo ok >> "$compte"; printf "  ok      %-7s %s\n" "$obtenu" "$2"
  else echo ko >> "$compte"; printf "  ECHEC   attendu %s, obtenu %s : %s\n" "$1" "$obtenu" "$2"; fi
}
place="$donnees/sessions/s1/pro-sous-agent"

echo "=== Pro ==="
abonnement pro
appel machine-a-app:dessinateur opus | essai refuse "dessinateur sur Opus"
appel machine-a-app:dessinateur "" | essai refuse "dessinateur sans modèle (le frontmatter dit Opus)"
appel machine-a-app:architecte "" | essai passe "architecte sur Opus, place libre"
appel machine-a-app:dessinateur sonnet | essai refuse "dessinateur Sonnet pendant que l'architecte travaille"
fin machine-a-app:architecte
appel machine-a-app:dessinateur sonnet | essai passe "dessinateur Sonnet après la fin de l'architecte"
appel machine-a-app:dessinateur sonnet | essai refuse "un deuxième dessinateur en même temps"
fin Explore
appel machine-a-app:dessinateur sonnet | essai refuse "la fin d'un autre sous-agent ne libère pas la place"
appel Explore "" | essai passe "un autre sous-agent n'est pas concerné"
touch -t 202601010000 "$place"
appel machine-a-app:dessinateur sonnet | essai passe "une place oubliée depuis plus de 40 minutes expire"
rm -rf "$place"
appel machine-a-app:dessinateur sonnet ', "model": "claude-opus-5-5"' | essai passe "le modèle se lit dans tool_input seulement"
rm -rf "$place"
appel machine-a-app:dessinateur opus ', "agent_id": "a2"' | essai passe "un appel fait depuis un sous-agent n'est pas gardé"

echo "=== Abonnement inconnu : comme Pro ==="
abonnement ""; rm -rf "$place"
appel machine-a-app:dessinateur opus | essai refuse "sans abonnement noté"
abonnement "je ne sais pas"
appel machine-a-app:dessinateur opus | essai refuse "« je ne sais pas »"

echo "=== Max et Ultra : rien ne change ==="
abonnement Max; mkdir -p "$place"
appel machine-a-app:dessinateur opus | essai passe "Max, Opus, place prise"
abonnement ultra
appel machine-a-app:dessinateur "" | essai passe "Ultra, sans modèle"

echo "=== Hors d'un dossier GhostDev ==="
abonnement pro; rm -rf "$proj/.machine-a-app"; rm -rf "$place"
appel machine-a-app:dessinateur opus | essai passe "dossier non lancé"

ok=$(grep -c ok "$compte"); ko=$(grep -c ko "$compte")
rm -rf "$proj" "$donnees" "$compte"
echo "$ok ok, $ko échec(s)"
[ "$ko" = 0 ]
