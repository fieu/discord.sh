#!/usr/bin/env bash
# Tests talk to a local stand-in for Discord: no webhook, network access or rate limit needed.

setup_file() {
    export MOCK_DIR="${BATS_FILE_TMPDIR:?}"
    python3 tests/mock_discord.py "${MOCK_DIR}" 3>&- &
    export MOCK_PID=$!

    local _i
    for _i in {1..100}; do [[ -s "${MOCK_DIR}/port" ]] && break; sleep 0.05; done
    MOCK_URL="http://127.0.0.1:$(<"${MOCK_DIR}/port")" || return 1
    export MOCK_URL
    export DISCORD_WEBHOOK="${MOCK_URL}/api/webhooks/1/token"
    export no_proxy="127.0.0.1${no_proxy:+,${no_proxy}}"
}

teardown_file() {
    kill "${MOCK_PID}"
}

setup() {
    rm -f "${MOCK_DIR:?}"/{method,path,payload,file,filename}
}

# run a jq filter on the last payload received
sent() { jq -r "$1" "${MOCK_DIR}/payload"; }
