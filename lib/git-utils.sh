#!/bin/bash

REALGIT=/usr/bin/git

GIT=${GIT:="git_retry"}

if [ -n "${SSH_KEY_PATH}" ] && [ -f "${SSH_KEY_PATH}" ]; then
  export GIT_SSH_COMMAND="/usr/bin/ssh -i ${SSH_KEY_PATH} -o ConnectTimeout=5 -o ConnectionAttempts=1 -o IdentitiesOnly=yes -F /dev/null"
fi

# Use GitHub Personal Access Token authentication
GITHUB_PAT="${LIBDIR}/../github_pat"
if [ -f "${GITHUB_PAT}" ]; then
  GIT_ASKPASS_TOKEN=$(cat "${GITHUB_PAT}" | tr -d '[:space:]')
  export GIT_ASKPASS_TOKEN
  export GIT_ASKPASS="${LIBDIR}/git-askpass.sh"
fi

git_once() {
  local log_file="${LOGDIR}/git-$(hostname)-log.txt"
  local exit_status=0

  # Ensure the target directory for the logfile exists cleanly
  mkdir -p "$(dirname "${log_file}")"

  if command -v script >/dev/null 2>&1; then
        # Using an exported environment function completely avoids string/quoting issues
        export -f $REALGIT 2>/dev/null || true

        # PRINT TO CONSOLE: Formats the command with safe shell quoting so you see exactly what executes
        echo -e "[\e[0;33m exec \e[0m] $REALGIT $(printf '%q ' "$@")"

        # FIX: Added the '-e' parameter flag to the script command!
        # This explicitly commands 'script' to return the true exit code of the child process binary.
        script -e -q -c "$(printf '%q ' "$REALGIT" "$@")" /dev/null 2>&1 | tee -a "${log_file}"

        # Capture PIPESTATUS[0] to grab script's forwarded process exit code, not tee's success status
        exit_status=${PIPESTATUS[0]}
  else
        # Low-overhead line-buffered fallback loop if running inside a stripped-down rootfs environment
        set -o pipefail

        # PRINT TO CONSOLE: Fallback raw command printing
        echo "[exec] $REALGIT $*"

        stdbuf -oL -eL "$REALGIT" "$@" 2>&1 | tee -a "${log_file}"
        exit_status=$?
        set +o pipefail
  fi

  return ${exit_status}
}

git_retry() {
    local sub_cmd="$1"

    # Bypass retry delays for internal local operations that should fail immediately
    case "${sub_cmd}" in
        config|checkout|clean|diff|reset|init|submodule)
            $REALGIT "$@"
            return $?
            ;;
    esac

    local retries=3
    local delay=10
    local count=1
    local status=0

    while [ ${count} -le ${retries} ]; do
        git_once "$@"
        status=$?

        if [ ${status} -eq 0 ]; then
            return 0
        fi

        echo "[!] Git operation failed (Attempt ${count}/${retries}). Retrying in ${delay}s..." >&2
        count=$((count + 1))
        [ ${count} -le ${retries} ] && sleep ${delay}
    done

    # Bubble the failure up to the framework loop instead of hard-crashing via 'exit'
    return ${status}
}

git_repo_exists() {
    local repo_url="$1"
    if [ -z "${repo_url}" ]; then
        return 1
    fi
    $REALGIT ls-remote "${repo_url}" >/dev/null 2>&1
    return $?
}
