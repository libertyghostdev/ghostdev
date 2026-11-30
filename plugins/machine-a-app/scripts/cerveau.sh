#!/bin/sh
# Le cerveau sur un abonnement Claude Pro (ticket 44, 2026-11-30 : quatre dessinateurs Opus en même temps ont vidé
# la jauge d'un acheteur Pro en pleine phase 3). Sur Pro, ou abonnement inconnu : l'architecte (Opus) pense le
# parcours, le dessinateur l'écrit sur Sonnet, et un seul des deux travaille à la fois. Max et Ultra : rien ne change.
# PreToolUse sur Agent : refuse un dessinateur sans model "sonnet", ou un deuxième sous-agent pendant que le premier
# travaille. SubagentStop : libère la place. Une place oubliée (sous-agent coupé par la limite) expire en 40 minutes.
sh "$(dirname "$0")/actif.sh" || exit 0
. "$(dirname "$0")/chemins.sh"; . "$(dirname "$0")/donnees.sh"
proj=$(ghostdev_chemin "${CLAUDE_PROJECT_DIR:-$PWD}")
[ -f "$proj/.demo/scenario" ] && exit 0
plat=$(cat 2>/dev/null | tr -d '\n\r')
sess=$(ghostdev_session "$(ghostdev_champ "$plat" session_id)")
place="$sess/pro-sous-agent"
case "$(ghostdev_champ "$plat" hook_event_name)" in
  SubagentStop)
    case "$(ghostdev_champ "$plat" agent_type)" in *dessinateur*|*architecte*) rm -rf "$place" ;; esac
    exit 0 ;;
esac
case "$plat" in *'"agent_id"'*) exit 0 ;; esac
case "$(ghostdev_champ "$plat" tool_name)" in Agent|Task) ;; *) exit 0 ;; esac
entree=${plat#*\"tool_input\"}
type=$(ghostdev_champ "$entree" subagent_type)
case "$type" in *dessinateur*|*architecte*) ;; *) exit 0 ;; esac
abo=$(tr -d '\n\r' 2>/dev/null < "$proj/.machine-a-app/etat.json")
abo=$(ghostdev_champ "$abo" abonnement | tr 'A-Z' 'a-z')
case "$abo" in *max*|*ultra*) exit 0 ;; esac
refuser() {
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$(ghostdev_json "$1")"
  exit 0
}
case "$type" in *dessinateur*)
  case "$(ghostdev_champ "$entree" model)" in sonnet|haiku) ;; *)
    refuser "GhostDev : abonnement Claude Pro. Le dessinateur écrit sur Sonnet : relance ce même appel avec model: \"sonnet\". La réflexion va d'abord à l'architecte (Opus), qui écrit prototype/plans/<parcours>.md." ;;
  esac ;;
esac
find "$place" -maxdepth 0 -mmin +40 -exec rm -rf {} \; 2>/dev/null
mkdir "$place" 2>/dev/null || refuser "GhostDev : abonnement Claude Pro, un seul sous-agent à la fois pour ménager sa jauge. Un autre travaille encore : attends sa fin pour lancer celui-ci, et avance entre-temps sur ce qui ne demande pas de sous-agent."
exit 0
