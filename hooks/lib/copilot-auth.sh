# shellcheck shell=bash
# Shared GitHub Copilot auth + chat helper for the git hooks.
# Sourced by prepare-commit-msg (and available to pre-push for PR bodies).
#
# Uses your GitHub Copilot subscription via the (unofficial, reverse-engineered)
# Copilot chat API — the same flow VS Code's Copilot Chat uses. Values below are
# mirrored from the community `copilot-api` project and may need bumping if
# GitHub changes the client. Fail-open by design: any failure returns non-zero
# and the caller proceeds without a generated message.
#
# One-time setup: run `copilot-login` in this dir to authorize the device.
# Debug: HOOK_DEBUG=1.

# --- Constants (mirror VS Code Copilot Chat; bump if GitHub starts rejecting) ---
COPILOT_CLIENT_ID="Iv1.b507a08c87ecfe98"
COPILOT_SCOPE="read:user"
COPILOT_VERSION="0.26.7"
COPILOT_EDITOR_PLUGIN_VERSION="copilot-chat/${COPILOT_VERSION}"
COPILOT_USER_AGENT="GitHubCopilotChat/${COPILOT_VERSION}"
COPILOT_API_VERSION="2025-04-01"
COPILOT_VSCODE_VERSION="${COPILOT_VSCODE_VERSION:-1.99.0}"
# Individual (free/Pro) plans use the bare host; business/enterprise prefix it.
COPILOT_BASE_URL="${COPILOT_BASE_URL:-https://api.githubcopilot.com}"

_copilot_debug() { [[ "${HOOK_DEBUG:-0}" == "1" ]] && printf "ℹ️  copilot: %s\n" "$*" >&2; return 0; }

_copilot_config_dir() {
  local dir="${GIT_COPILOT_HOOK_HOME:-$HOME/.config/git-copilot-hook}"
  mkdir -p "$dir" 2>/dev/null || return 1
  chmod 700 "$dir" 2>/dev/null || true
  printf "%s" "$dir"
}

_copilot_oauth_file()   { printf "%s/oauth-token" "$(_copilot_config_dir)"; }
_copilot_session_file() { printf "%s/session.json" "$(_copilot_config_dir)"; }

_copilot_uuid() {
  if command -v uuidgen >/dev/null 2>&1; then uuidgen | tr '[:upper:]' '[:lower:]'
  else python3 -c 'import uuid; print(uuid.uuid4())'; fi
}

# One-time interactive device-flow login → stores the long-lived OAuth token.
copilot_login() {
  command -v curl >/dev/null 2>&1 || { echo "copilot-login: curl not found" >&2; return 1; }
  command -v python3 >/dev/null 2>&1 || { echo "copilot-login: python3 not found" >&2; return 1; }

  local resp device_code user_code verify_uri interval
  resp=$(curl -sS --max-time 20 \
    -H "content-type: application/json" -H "accept: application/json" \
    "https://github.com/login/device/code" \
    -d "{\"client_id\":\"${COPILOT_CLIENT_ID}\",\"scope\":\"${COPILOT_SCOPE}\"}" 2>/dev/null || true)

  device_code=$(printf "%s" "$resp" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("device_code",""))' 2>/dev/null)
  user_code=$(printf  "%s" "$resp" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("user_code",""))'   2>/dev/null)
  verify_uri=$(printf "%s" "$resp" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("verification_uri",""))' 2>/dev/null)
  interval=$(printf  "%s" "$resp" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("interval",5))' 2>/dev/null)

  if [[ -z "$device_code" || -z "$user_code" ]]; then
    echo "copilot-login: failed to start device flow: $resp" >&2
    return 1
  fi

  printf "\n  1. Open: %s\n  2. Enter code: \033[1m%s\033[0m\n\n" "$verify_uri" "$user_code"
  command -v open >/dev/null 2>&1 && open "$verify_uri" 2>/dev/null || true
  printf "Waiting for authorization"

  local token="" poll grant="urn:ietf:params:oauth:grant-type:device_code"
  while true; do
    sleep "$(( interval + 1 ))"
    printf "."
    poll=$(curl -sS --max-time 20 \
      -H "content-type: application/json" -H "accept: application/json" \
      "https://github.com/login/oauth/access_token" \
      -d "{\"client_id\":\"${COPILOT_CLIENT_ID}\",\"device_code\":\"${device_code}\",\"grant_type\":\"${grant}\"}" 2>/dev/null || true)
    token=$(printf "%s" "$poll" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("access_token",""))' 2>/dev/null)
    if [[ -n "$token" ]]; then break; fi
    local err
    err=$(printf "%s" "$poll" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("error",""))' 2>/dev/null)
    case "$err" in
      authorization_pending) ;;                       # keep polling
      slow_down) interval=$(( interval + 5 )) ;;        # back off
      "" ) ;;                                           # transient/empty — retry
      * ) printf "\n"; echo "copilot-login: $err" >&2; return 1 ;;
    esac
  done

  local f; f=$(_copilot_oauth_file)
  printf "%s" "$token" > "$f" && chmod 600 "$f"
  rm -f "$(_copilot_session_file)" 2>/dev/null || true
  printf "\n✅ Authorized. OAuth token stored at %s\n" "$f"
}

# Echo a valid short-lived Copilot session token (cached until ~1 min before expiry).
_copilot_session_token() {
  local oauth_file; oauth_file=$(_copilot_oauth_file)
  [[ -f "$oauth_file" ]] || { _copilot_debug "no oauth token — run copilot-login"; return 1; }
  local oauth; oauth=$(cat "$oauth_file" 2>/dev/null)
  [[ -n "$oauth" ]] || return 1

  local sfile; sfile=$(_copilot_session_file)
  local now; now=$(date +%s)
  if [[ -f "$sfile" ]]; then
    local cached
    cached=$(python3 -c "
import sys,json
try:
    d=json.load(open('$sfile'))
    if int(d.get('expires_at',0)) > $now + 60: print(d.get('token',''))
except Exception: pass
" 2>/dev/null)
    if [[ -n "$cached" ]]; then printf "%s" "$cached"; return 0; fi
  fi

  local resp
  resp=$(curl -sS --max-time 20 \
    -H "authorization: token ${oauth}" \
    -H "accept: application/json" \
    -H "editor-version: vscode/${COPILOT_VSCODE_VERSION}" \
    -H "editor-plugin-version: ${COPILOT_EDITOR_PLUGIN_VERSION}" \
    -H "user-agent: ${COPILOT_USER_AGENT}" \
    -H "x-github-api-version: ${COPILOT_API_VERSION}" \
    "https://api.github.com/copilot_internal/v2/token" 2>/dev/null || true)

  local parsed
  parsed=$(printf "%s" "$resp" | python3 -c '
import sys, json
try:
    d = json.load(sys.stdin)
    print(d["token"] + "\t" + str(int(d.get("expires_at", 0))))
except Exception:
    pass
' 2>/dev/null)

  local tok exp
  tok="${parsed%%$'\t'*}"
  exp="${parsed##*$'\t'}"

  if [[ -z "$tok" || "$tok" == "$parsed" ]]; then
    _copilot_debug "token exchange failed: $resp"
    return 1
  fi
  TOK="$tok" EXP="${exp:-0}" SFILE="$sfile" python3 -c '
import os, json
json.dump({"token": os.environ["TOK"], "expires_at": int(os.environ["EXP"] or 0)}, open(os.environ["SFILE"], "w"))
' 2>/dev/null && chmod 600 "$sfile"
  printf "%s" "$tok"
}

# copilot_chat SYSTEM_PROMPT USER_PROMPT [MODEL]  → echoes completion text; non-zero on failure.
# MODEL (3rd arg) overrides; else $COMMIT_HOOK_MODEL; else gpt-4o-mini.
copilot_chat() {
  local system="$1" user="$2"
  local model="${3:-${COMMIT_HOOK_MODEL:-gpt-4o-mini}}"

  local session; session=$(_copilot_session_token) || return 1

  local payload
  payload=$(SYS="$system" USR="$user" MODEL="$model" python3 -c '
import os, json
print(json.dumps({
    "model": os.environ["MODEL"],
    "messages": [
        {"role": "system", "content": os.environ["SYS"]},
        {"role": "user",   "content": os.environ["USR"]},
    ],
    "temperature": 0.2,
}))') || return 1

  local response http_code body
  response=$(curl -sS --max-time 30 -w $'\n%{http_code}' \
    -H "authorization: Bearer ${session}" \
    -H "content-type: application/json" \
    -H "copilot-integration-id: vscode-chat" \
    -H "editor-version: vscode/${COPILOT_VSCODE_VERSION}" \
    -H "editor-plugin-version: ${COPILOT_EDITOR_PLUGIN_VERSION}" \
    -H "user-agent: ${COPILOT_USER_AGENT}" \
    -H "openai-intent: conversation-panel" \
    -H "x-github-api-version: ${COPILOT_API_VERSION}" \
    -H "x-request-id: $(_copilot_uuid)" \
    -H "x-vscode-user-agent-library-version: electron-fetch" \
    "${COPILOT_BASE_URL}/chat/completions" \
    -d "$payload" 2>/dev/null || true)

  http_code="${response##*$'\n'}"
  body="${response%$'\n'*}"

  if [[ -z "$response" ]]; then _copilot_debug "no response (network/timeout)"; return 1; fi
  if [[ "$http_code" != 2* ]]; then
    _copilot_debug "HTTP $http_code: $(printf '%s' "$body" | head -c 400)"
    return 1
  fi

  local message
  message=$(printf "%s" "$body" | python3 -c '
import sys, json
try:
    print(json.load(sys.stdin)["choices"][0]["message"]["content"].strip())
except Exception as e:
    print(f"parse error: {e}", file=sys.stderr)
')
  [[ -n "$message" ]] || return 1
  printf "%s" "$message"
}
