#!/usr/bin/env bash
# Watches Linux availability of OVH VPS in European datacenters
# and sends a Telegram alert only when the status changes.
# Dependencies: bash, curl, jq.
set -euo pipefail

SUBSIDIARY="${OVH_SUBSIDIARY:-FR}"
PLANS_FILE="${PLANS_FILE:-plans.txt}"
STATE_FILE="${STATE_FILE:-state.json}"
API="https://eu.api.ovh.com/v1/vps/order/rule/datacenter"
LANG_PATH="$(echo "$SUBSIDIARY" | tr '[:upper:]' '[:lower:]')"
DRY_RUN="${DRY_RUN:-0}"   # 1 = print messages instead of sending them

[[ -f "$STATE_FILE" ]] || echo '{}' > "$STATE_FILE"

send_telegram() {
  if [[ "$DRY_RUN" == "1" ]]; then
    printf -- '--- [dry-run] Telegram message ---\n%s\n' "$1"
    return 0
  fi
  : "${TG_TOKEN:?TG_TOKEN is missing}" "${TG_CHAT:?TG_CHAT is missing}"
  curl -fsS --retry 3 --max-time 20 \
    "https://api.telegram.org/bot${TG_TOKEN}/sendMessage" \
    --data-urlencode "chat_id=${TG_CHAT}" \
    --data-urlencode "text=$1" \
    --data-urlencode "parse_mode=HTML" \
    --data-urlencode "disable_web_page_preview=true" > /dev/null
}

if [[ "${TEST_TELEGRAM:-0}" == "1" ]]; then
  send_telegram "✅ <b>ovh-vps-alert</b>: test from GitHub Actions, your secrets work."
  echo "Test message sent"
fi

plans=$({ grep -vE '^\s*(#|$)' "$PLANS_FILE" || true; } | tr -d '[:blank:]\r')
if [[ -z "$plans" ]]; then
  echo "::error::No plan to watch: uncomment at least one line in ${PLANS_FILE}"
  exit 1
fi
state=$(cat "$STATE_FILE")

for plan in $plans; do
  url="${API}?ovhSubsidiary=${SUBSIDIARY}&planCode=${plan}"
  if ! resp=$(curl -fsS --retry 3 --max-time 30 "$url"); then
    echo "::warning::OVH API unreachable for ${plan}, keeping previous state"
    continue
  fi

  # European datacenters only (eu-* code), Linux status.
  if ! current=$(jq -ce '
      if (.datacenters | type) != "array" then error("unexpected format") else . end
      | [.datacenters[] | select(.code | startswith("eu-"))
         | {key: .code, value: {name: .datacenter, status: .linuxStatus}}]
      | from_entries' <<<"$resp"); then
    echo "::warning::Unexpected response for ${plan}, keeping previous state"
    continue
  fi

  previous=$(jq -c --arg p "$plan" '.[$p] // null' <<<"$state")
  if [[ "$previous" == "null" ]]; then
    echo "${plan}: first run, state initialised without alert"
    state=$(jq -c --arg p "$plan" --argjson c "$current" '.[$p] = $c' <<<"$state")
    continue
  fi

  # Transitions: old status != new one, only between available and out-of-stock
  # (a DC missing from the previous state is treated as out-of-stock).
  changes=$(jq -c --argjson old "$previous" '
      to_entries
      | map({code: .key, name: .value.name, new: .value.status,
             old: ($old[.key].status // "out-of-stock")})
      | map(select(.old != .new and (.new == "available" or .old == "available")))' <<<"$current")

  order_url="https://www.ovhcloud.com/${LANG_PATH}/vps/configurator/?planCode=${plan}"
  sent_ok=1
  while IFS= read -r c; do
    [[ -z "$c" ]] && continue
    name=$(jq -r .name <<<"$c"); code=$(jq -r .code <<<"$c")
    old=$(jq -r .old <<<"$c");   new=$(jq -r .new <<<"$c")
    if [[ "$new" == "available" ]]; then
      head="🟢 <b>${plan}</b> AVAILABLE"
    else
      head="🔴 <b>${plan}</b> out of stock"
    fi
    msg=$(printf '%s\nDatacenter: <b>%s</b> (%s)\nLinux: %s → %s\n<a href="%s">Order on OVHcloud</a>' \
      "$head" "$name" "$code" "$old" "$new" "$order_url")
    echo "${plan} ${code}: ${old} → ${new}"
    if ! send_telegram "$msg"; then
      echo "::error::Telegram send failed for ${plan} ${code}"
      sent_ok=0
    fi
  done < <(jq -c '.[]' <<<"$changes")

  # If a send failed, keep the old state so the next run retries.
  if [[ "$sent_ok" == "1" ]]; then
    state=$(jq -c --arg p "$plan" --argjson c "$current" '.[$p] = $c' <<<"$state")
  fi
done

jq -S . <<<"$state" > "$STATE_FILE.tmp" && mv "$STATE_FILE.tmp" "$STATE_FILE"
