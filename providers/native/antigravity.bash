# Sourced adapter; shared transport/normalization helpers live in get-provider-usage.

# Read one signed-in session: refresh its token, then add that account's quota
# or its error. $1 refresh token, $2 install label, $3 sign-in label, $4 likely
# OAuth client (legacy or unified), $5 the account email when the session
# already names it, $6 the label for an account whose email stays unknown.
# Works on the locals of fetch_antigravity_native, its only caller.
antigravity_collect_session() {
  local refresh="$1" install="$2" login="$3" flow="$4" email="$5" unnamed="$6"
  local refreshed access_token quota_out quota_body plan token_email
  local ANTIGRAVITY_ACCOUNT_TRACK=""
  case "$seen_tokens" in *" $refresh "*) return 0 ;; esac
  seen_tokens="$seen_tokens$refresh "
  if [ -n "$email" ]; then
    antigravity_email_wanted "$want_email" "$email" || return 0
    case "$seen_emails" in *" ${email,,} "*) return 0 ;; esac
  fi

  : > "$request_error_file"
  if ! refreshed="$(antigravity_refresh_access_token "$refresh" "$flow" 2>"$request_error_file")"; then
    # The running app may still answer for this account; it is added later.
    [ -z "$(antigravity_local_rpc_summary_for "$local_rpc_dir" "$email")" ] || return 0
    antigravity_append_account_error "$account_errors_file" "$install" "${email:-Account unavailable}" "oauth-refresh" \
      "$(cut -f1 "$request_error_file")" "$(cut -f2- "$request_error_file")"
    return 0
  fi
  access_token="$(printf '%s' "$refreshed" | cut -f1)"
  token_email="$(antigravity_email_from_idtoken "$(printf '%s' "$refreshed" | cut -f2)")"
  email="${token_email:-${email:-$unnamed}}"
  antigravity_email_wanted "$want_email" "$email" || return 0
  # Skip an account already collected from another session. One whose quota
  # could not be read is not marked, so another session may still answer.
  case "$seen_emails" in *" ${email,,} "*) return 0 ;; esac
  # The app names the account track for the unified sign-in only.
  # shellcheck disable=SC2034 # read by the Cloud Code requests (get-provider-usage)
  [ "$(printf '%s' "$refreshed" | cut -f3)" != unified ] || ANTIGRAVITY_ACCOUNT_TRACK=consumer

  : > "$tmp_body"
  : > "$request_error_file"
  if quota_out="$(antigravity_quota_request_body "$access_token" "$endpoint" "$user_agent" "$platform" 2>"$request_error_file")"; then
    quota_body="$(printf '%s\n' "$quota_out" | sed -n 1p)"
    plan="$(printf '%s\n' "$quota_out" | sed -n 2p)"
    if ANTIGRAVITY_ACCOUNT_PLAN="$plan" antigravity_fetch_account \
        "$accounts_file" "$account_errors_file" "$tmp_body" "$install" "$email" \
        "$login" "$access_token" "$endpoint" "$quota_body" "$user_agent" "$quota_method" "$alt_user_agent"; then
      seen_emails="$seen_emails${email,,} "
    fi
    return 0
  fi
  [ -z "$(antigravity_local_rpc_summary_for "$local_rpc_dir" "$email")" ] || return 0
  antigravity_append_account_error "$account_errors_file" "$install" "$email" "loadCodeAssist" \
    "$(cut -f1 "$request_error_file")" "$(cut -f2- "$request_error_file")"
}

# Read a stored oauth2.Token JSON payload (desktop keyring or token file).
antigravity_collect_payload() {
  local payload="$1" install="$2" flow="$3" refresh email
  refresh="$(printf '%s' "$payload" | extract_antigravity_keyring_refresh)"
  [ -n "$refresh" ] || return 0
  email="$(printf '%s' "$payload" | jq -r '.id_token_email // empty | strings' 2>/dev/null || true)"
  antigravity_collect_session "$refresh" "$install" "CLI OAuth (refreshed)" "$flow" "$email" "Antigravity CLI"
}

fetch_antigravity_native() {
  local cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
  # Match the quota path used by 9Router and the Cloud Code Assist client.
  # The `daily` host accepts the request too, but may return a generic quota
  # view. Keep the base URL override for future Antigravity builds.
  local endpoint="${ANTIGRAVITY_API_BASE_URL:-https://daily-cloudcode-pa.googleapis.com}"
  local quota_method="${ANTIGRAVITY_QUOTA_METHOD:-v1internal:retrieveUserQuotaSummary}"
  local response_file="${ANTIGRAVITY_RESPONSE_FILE:-}"
  # Gemini Models quota pool is gated on User-Agent version >= 2.6.0 (issue #133).
  local client_version="${ANTIGRAVITY_CLIENT_VERSION:-2.6.0}"
  local user_agent="${ANTIGRAVITY_USER_AGENT:-antigravity/ide/${client_version} darwin/arm64}"
  # Quota pools are rolled out per client identity and per account (issue
  # #144), so the default also asks as the CLI and merges both answers. An
  # explicit ANTIGRAVITY_USER_AGENT pins a single identity.
  local alt_user_agent=""
  [ -n "${ANTIGRAVITY_USER_AGENT:-}" ] || alt_user_agent="antigravity/cli/${client_version} darwin/arm64"
  local platform="${ANTIGRAVITY_PLATFORM:-3}"
  local accounts_file account_errors_file request_error_file tmp_body rt email install db
  # A tracked account card (antigravity-<id>) keeps only the session signed
  # in to this email; the dispatcher sets it from AIOC_ANTIGRAVITY_ACCOUNTS.
  local want_email
  want_email="$(printf '%s' "${ANTIGRAVITY_ACCOUNT_EMAIL_FILTER:-}" | tr '[:upper:]' '[:lower:]')"
  local -a dbs=()

  accounts_file="$(mktemp)"
  account_errors_file="$(mktemp)"
  request_error_file="$(mktemp)"
  tmp_body="$(mktemp)"

  # --- Fixture path: deterministic parsing tests, no live session. The fixture
  # is a retrieveUserQuotaSummary payload; it becomes a single synthetic account.
  if [ -n "$response_file" ]; then
    if [ ! -r "$response_file" ]; then
      rm -f "$tmp_body" "$accounts_file" "$account_errors_file" "$request_error_file"
      json_error antigravity antigravity-internal 2 runtime "Antigravity response fixture is not readable."
      return 0
    fi
    # ANTIGRAVITY_HTTP_STATUS lets tests exercise the transport error mapping
    # without a live session; the live path applies the same codes per account.
    local fixture_status="${ANTIGRAVITY_HTTP_STATUS:-200}"
    if [ "$fixture_status" != "200" ]; then
      rm -f "$tmp_body" "$accounts_file" "$account_errors_file" "$request_error_file"
      case "$fixture_status" in
        401|403) json_error antigravity antigravity-internal "$fixture_status" provider "Antigravity session expired. Open Antigravity and sign in again." ;;
        429) json_error antigravity antigravity-internal 429 provider "Antigravity quota endpoint is rate-limited. Retry after its reset time." ;;
        *) json_error antigravity antigravity-internal "$fixture_status" provider "Antigravity quota request returned HTTP ${fixture_status}." ;;
      esac
      return 0
    fi
    if jq -e '.groups | type == "array"' "$response_file" >/dev/null 2>&1; then
      # Legacy fixture support for retrieveUserQuotaSummary captures.
      if ! antigravity_append_group_account \
          "$accounts_file" "$response_file" \
          "${ANTIGRAVITY_INSTALL_LABEL:-Antigravity}" \
          "${ANTIGRAVITY_ACCOUNT_EMAIL:-Antigravity}" \
          "fixture"; then
        rm -f "$tmp_body" "$accounts_file" "$account_errors_file" "$request_error_file"
        json_error antigravity antigravity-internal 1 provider "Antigravity quota response has no readable quota windows."
        return 0
      fi
    elif jq -e '(.models | type) == "object"' "$response_file" >/dev/null 2>&1; then
      antigravity_models_account_json \
        "${ANTIGRAVITY_INSTALL_LABEL:-Antigravity}" \
        "${ANTIGRAVITY_ACCOUNT_EMAIL:-Antigravity}" \
        "fixture" < "$response_file" >> "$accounts_file"
    else
      rm -f "$tmp_body" "$accounts_file" "$account_errors_file" "$request_error_file"
      json_error antigravity antigravity-internal 1 provider "Antigravity quota response schema changed: groups or models object is missing."
      return 0
    fi
  else
    # --- Discover install sessions. Each Antigravity install keeps its own
    # state.vscdb under a distinct config dir, so two IDEs / two Google accounts
    # appear as two databases. An explicit override pins a single DB for tests.
    if [ -n "${ANTIGRAVITY_STATE_DB:-}" ]; then
      [ -r "$ANTIGRAVITY_STATE_DB" ] && dbs+=("$ANTIGRAVITY_STATE_DB")
    else
      for dir in "$cfg/Antigravity IDE" "$cfg/Antigravity" "$cfg"/*ntigravity*; do
        db="$dir/User/globalStorage/state.vscdb"
        [ -r "$db" ] || continue
        case " ${dbs[*]:-} " in *" $db "*) continue ;; esac
        dbs+=("$db")
      done
    fi

    # Ask the running app's language server once; its answer is used only for
    # the account whose email it reports.
    local local_rpc_dir
    local_rpc_dir="$(mktemp -d)"
    antigravity_local_rpc_collect "$local_rpc_dir" "$endpoint" 2>/dev/null || true
    # shellcheck disable=SC2034 # read by antigravity_fetch_account (get-provider-usage)
    ANTIGRAVITY_LOCAL_RPC_DIR_ACTIVE="$local_rpc_dir"

    local seen_emails=" " seen_tokens=" "
    if [ "${#dbs[@]}" -gt 0 ]; then
      for db in "${dbs[@]}"; do
        install="$(printf '%s' "$db" | sed -E 's#.*/\.config/([^/]+)/User/.*#\1#')"
        [ -n "$install" ] && [ "$install" != "$db" ] || install="Antigravity"
        rt="$(extract_antigravity_idedb_refresh "$db")"
        [ -n "$rt" ] || continue
        antigravity_collect_session "$rt" "$install" "IDE session OAuth (refreshed)" legacy "" "Antigravity account"
      done
    fi

    # Desktop keyring or CLI file storage (agy CLI) as an extra source.
    # When ANTIGRAVITY_STATE_DB is explicitly set, it pins discovery to that DB
    # for deterministic tests and targeted debugging, so do not fall through to
    # unrelated local keyring credentials.
    if [ -z "${ANTIGRAVITY_STATE_DB:-}" ]; then
      local unified_payload="" keyring_payload="" service="" token_file
      if command -v secret-tool >/dev/null 2>&1; then
        # The sign-in the app and the agy CLI share has an entry of its own
        # (issue #171). An older entry may still hold another account.
        unified_payload="$(timeout 3 secret-tool lookup service gemini username antigravity-unified 2>/dev/null || true)"
        for service in "gemini" "${ANTIGRAVITY_KEYRING_SERVICE:-Antigravity CLI}" "antigravity-cli" "Antigravity"; do
          if [ "$service" = "gemini" ]; then
            keyring_payload="$(timeout 3 secret-tool lookup service gemini username antigravity 2>/dev/null || true)"
          else
            keyring_payload="$(timeout 3 secret-tool lookup service "$service" 2>/dev/null || true)"
          fi
          [ -n "$keyring_payload" ] && break
        done
      fi
      if [ -n "$unified_payload$keyring_payload" ]; then
        antigravity_collect_payload "$unified_payload" "CLI keyring" unified
        antigravity_collect_payload "$keyring_payload" "CLI keyring" legacy
      else
        # Without a desktop keyring the unified sign-in is kept in a file.
        for token_file in "${HOME}/.gemini/antigravity-cli/antigravity-oauth-token-unified" \
                          "${HOME}/.gemini/jetski-standalone-oauth-token-unified"; do
          [ -s "$token_file" ] && [ -r "$token_file" ] || continue
          antigravity_collect_payload "$(cat "$token_file" 2>/dev/null || true)" "CLI file" unified
          break
        done
        for token_file in "${HOME}/.gemini/antigravity-cli/antigravity-oauth-token" \
                          "${XDG_CONFIG_HOME:-$HOME/.config}/antigravity-cli/antigravity-oauth-token" \
                          "${HOME}/.gemini/antigravity-acp/acp_token.json"; do
          [ -s "$token_file" ] && [ -r "$token_file" ] || continue
          antigravity_collect_payload "$(cat "$token_file" 2>/dev/null || true)" "CLI file" legacy
          break
        done
      fi
    fi

    # Accounts the running app answered for that no stored session covered: a
    # sign-in this adapter cannot read, refresh or look up is still shown while
    # the app is open.
    local email_file
    for email_file in "$local_rpc_dir"/*.email; do
      [ -r "$email_file" ] || continue
      email="$(cat "$email_file")"
      antigravity_email_wanted "$want_email" "$email" || continue
      if jq -se --arg email "$email" 'any(.[]; (.email | ascii_downcase) == $email)' "$accounts_file" >/dev/null 2>&1; then
        continue
      fi
      antigravity_append_group_account "$accounts_file" "${email_file%.email}.json" \
        "Antigravity" "$email" "Antigravity app (local language server)" || true
    done
    unset ANTIGRAVITY_LOCAL_RPC_DIR_ACTIVE
    rm -rf "$local_rpc_dir"

    # An account that one session answered for is not in error because another
    # session of the same account failed.
    if [ -s "$accounts_file" ] && [ -s "$account_errors_file" ]; then
      jq -c --slurpfile accounts "$accounts_file" '
        (.email | ascii_downcase) as $email
        | select(($email | contains("@") | not) or (any($accounts[]; (.email | ascii_downcase) == $email) | not))
      ' "$account_errors_file" > "$account_errors_file.open" 2>/dev/null \
        && mv "$account_errors_file.open" "$account_errors_file"
    fi
  fi

  # A tracked account card shows only its own errors: a failed refresh of an
  # unknown session or another account belongs to the aggregate card.
  # A session whose token refresh failed may have no known email, so it may
  # be this account: say so instead of claiming it is not signed in.
  local unrefreshed=0
  if [ -n "$want_email" ] && [ -s "$account_errors_file" ]; then
    unrefreshed="$(jq -s '[.[] | select(.stage == "oauth-refresh" and (.email | contains("@") | not))] | length' "$account_errors_file" 2>/dev/null || echo 0)"
    jq -c --arg email "$want_email" 'select((.email | ascii_downcase) == $email)' \
      "$account_errors_file" > "$account_errors_file.mine" 2>/dev/null || : > "$account_errors_file.mine"
    mv "$account_errors_file.mine" "$account_errors_file"
  fi

  # --- No account collected: emit an isolated, honest error. ---
  if [ ! -s "$accounts_file" ] && [ -n "$want_email" ] && [ ! -s "$account_errors_file" ]; then
    rm -f "$tmp_body" "$accounts_file" "$account_errors_file" "$request_error_file"
    if [ "${unrefreshed:-0}" -gt 0 ]; then
      json_error antigravity antigravity-local 2 authentication "${want_email} was not found: an Antigravity session could not be refreshed. The combined Antigravity card shows the error."
    else
      json_error antigravity antigravity-local 2 authentication "${want_email} is not signed in to Antigravity on this machine. Sign in to it in Antigravity or the agy CLI."
    fi
    return 0
  fi
  if [ ! -s "$accounts_file" ]; then
    if [ -s "$account_errors_file" ]; then
      jq -cs '
        . as $errors | $errors[0] as $first
        | {provider:"antigravity",source:"antigravity-internal",
           error:{code:($first.code // 1),kind:($first.kind // "provider"),message:$first.message},
           accountErrors:$errors}
      ' "$account_errors_file"
      rm -f "$tmp_body" "$accounts_file" "$account_errors_file" "$request_error_file"
      return 0
    fi
    rm -f "$tmp_body" "$accounts_file" "$account_errors_file" "$request_error_file"
    json_error antigravity antigravity-local 2 provider "No usable Antigravity session was found. Open Antigravity and sign in, or install the agy CLI."
    return 0
  fi

  # --- Assemble. The compact card mirrors the most-constrained account so the
  # single-line render still works; the accounts[] array drives the expanded,
  # per-account panel. ---
  jq -cs --slurpfile errors "$account_errors_file" '
    map(select(. != null and (.windows | length) > 0)) as $accts
    | if ($accts | length) == 0 then
        {provider:"antigravity", source:"antigravity-internal",
         error:{code:1, kind:"provider", message:"Antigravity returned no quota pools for any account."}}
      else
        ($accts
          | sort_by( - ( [.windows[].usedPercent] | max // 0 ) )
          | .[0]) as $lead
        | ($accts | length) as $n
        | {
            provider:"antigravity",
            source:"antigravity-internal",
            usage:{
              identity:({providerID:"antigravity", accountEmail:$lead.email, loginMethod:$lead.loginMethod}
                + (if ($lead.plan // "") != "" then {plan:$lead.plan} else {} end)),
              accountEmail:$lead.email,
              loginMethod:$lead.loginMethod,
              primary:(($lead.windows | sort_by(-.usedPercent))[0] // null),
              secondary:(($lead.windows | sort_by(-.usedPercent))[1] // null),
              tertiary:(($lead.windows | sort_by(-.usedPercent))[2] // null),
              updatedAt:(now | todateiso8601)
            },
            accounts:$accts,
            accountErrors:$errors,
            credits:{remaining: (($n | tostring) + " account" + (if $n == 1 then "" else "s" end))}
          }
      end
  ' "$accounts_file"

  rm -f "$tmp_body" "$accounts_file" "$account_errors_file" "$request_error_file"
}
