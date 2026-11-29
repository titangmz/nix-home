#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

# Keep pipes and machines without Gum useful, too.
if [[ ! -t 0 || ! -t 1 ]] || ! command -v gum >/dev/null; then
  exec just --list
fi

recipes=$(just --dump --dump-format json)
choices=$(jq -r '
  .recipes | [.[] | select(.name != "default" and (.private | not))]
  | sort_by(.name != "switch", .name)
  | .[] | .name + (" " * ([18 - (.name | length), 2] | max)) + (.doc // "")
' <<< "$recipes")

gum style --border rounded --padding '1 2' 'nix-home' 'Choose a command to run'
selection=$(gum filter --header 'Commands' --placeholder 'Search commands…' \
  --height 12 --strict <<< "$choices") || exit 0
[[ -n "$selection" ]] || exit 0
recipe=${selection%% *}
# Resolve only a displayed recipe, even if Gum is configured through the environment.
if ! jq -e --arg name "$recipe" '
  .recipes[$name] | . != null and .name != "default" and (.private | not)
' <<< "$recipes" >/dev/null; then
  printf 'Unknown command: %s\n' "$recipe" >&2
  exit 1
fi

parameters=()
while IFS= read -r parameter; do
  parameters+=("$parameter")
done < <(jq -r --arg name "$recipe" '
  .recipes[$name].parameters[] | select(.default == null and .kind != "star") | .name
' <<< "$recipes")
args=()
for parameter in "${parameters[@]+"${parameters[@]}"}"; do
  value=$(gum input --header "just $recipe · $parameter" --placeholder "$parameter") || exit 0
  [[ -n "$value" ]] || exit 0
  args+=("$value")
done

case "$recipe" in
  clean) gum confirm 'Delete old generations and unused store paths? Rollbacks will be lost.' || exit 0 ;;
  logout) gum confirm 'Exit the current Hyprland session?' || exit 0 ;;
esac

printf '→ just %s' "$recipe"
for value in "${args[@]+"${args[@]}"}"; do printf ' %s' "$value"; done
printf '\n'
exec just -- "$recipe" "${args[@]+"${args[@]}"}"
