#!/usr/bin/env bats
# shellcheck disable=SC2016

load pre

# Escaping
@test "payload: quotes cannot inject JSON" {
    evil='x", "username": "evil", "embeds": [{"title": "injected"}], "a": "'
    run bash discord.sh --text "$evil" --field "$evil;$evil" --title "$evil"
    [ "$status" -eq 0 ]
    [ "$(sent .content)" = "$evil" ]
    [ "$(sent .username)" = "null" ]
    [ "$(sent '.embeds[0].title')" = "$evil" ]
    [ "$(sent '.embeds | length')" = "1" ]
}

@test "payload: JSON escape sequences are still decoded" {
    run bash discord.sh --text 'say \"hi\"\n\u00e9 C:\\new'
    [ "$status" -eq 0 ]
    [ "$(sent .content)" = $'say "hi"\né C:\\new' ]
}

@test "payload: raw quotes and escape sequences can be mixed" {
    run bash discord.sh --text 'say "hi"\nbye'
    [ "$(sent .content)" = $'say "hi"\nbye' ]
}

@test "payload: invalid escape sequences are literal" {
    run bash discord.sh --text '\d+ \' --title '\u12'
    [ "$status" -eq 0 ]
    [ "$(sent .content)" = '\d+ \' ]
    [ "$(sent '.embeds[0].title')" = '\u12' ]
}

@test "payload: valid and invalid escape sequences can be mixed" {
    run bash discord.sh --text '\d+\n\u12 \ud83d\ude00 \"\x\"\\n'
    [ "$status" -eq 0 ]
    [ "$(sent .content)" = $'\\d+\n\\u12 \xf0\x9f\x98\x80 "\\x"\\n' ]
}

@test "payload: escape sequences are decoded next to raw line breaks" {
    run bash discord.sh --text $'a\n\tb\\n\\"c\\"'
    [ "$status" -eq 0 ]
    [ "$(sent .content)" = $'a\n\tb\n"c"' ]
}

@test "payload: multi-line stdin with special characters" {
    printf 'a "quoted"\n\ttabbed & `ticked` $x ;type=text/html\n' >"$BATS_TEST_TMPDIR/in"
    run bash discord.sh --stdin --text ignored <"$BATS_TEST_TMPDIR/in"
    [ "$status" -eq 0 ]
    [ "$(sent .content)" = "$(<"$BATS_TEST_TMPDIR/in")" ]
}

@test "payload: text larger than the argument size limit" {
    head -c 300000 /dev/zero | tr '\0' 'a' >"$BATS_TEST_TMPDIR/in"
    run bash discord.sh --stdin <"$BATS_TEST_TMPDIR/in"
    [ "$status" -eq 0 ]
    [ "$(sent '.content | length')" = "300000" ]
}

@test "payload: trailing quotes, backslashes and empty values" {
    run bash discord.sh --text 'say "hi"' --title 'C:\\' --description '\"' --footer '\\\' --field ';'
    [ "$status" -eq 0 ]
    [ "$(sent .content)" = 'say "hi"' ]
    [ "$(sent '.embeds[0].title')" = 'C:\' ]
    [ "$(sent '.embeds[0].description')" = '"' ]
    [ "$(sent '.embeds[0].footer.text')" = '\\' ]
    [ "$(sent '.embeds[0].fields[0].value')" = "" ]
}

# Structure
@test "payload: full embed" {
    run bash discord.sh --tts --username u --avatar https://a/a --title t --description d --url https://u \
        --color 0xFF0000 --author a --author-url https://au --author-icon https://ai --image https://i \
        --image-height 10 --image-width 20 --thumbnail https://t --field 'n;v' --field 'n2;v2;false' \
        --footer f --footer-icon https://fi
    [ "$status" -eq 0 ]
    jq -e '. == {tts: true, username: "u", avatar_url: "https://a/a", embeds: [{
        title: "t", description: "d", url: "https://u", color: 16711680,
        author: {name: "a", url: "https://au", icon_url: "https://ai"},
        image: {url: "https://i", height: 10, width: 20}, thumbnail: {url: "https://t"},
        fields: [{name: "n", value: "v", inline: true}, {name: "n2", value: "v2", inline: false}],
        footer: {text: "f", icon_url: "https://fi"}}]}' "$MOCK_DIR/payload"
}

@test "payload: --field as first option" {
    run bash discord.sh --field 'a;b'
    [ "$status" -eq 0 ]
    [ "$(sent '.embeds[0].fields[0].name')" = "a" ]
}

@test "payload: illegal field, color and image size (should fail)" {
    for args in '--field=a' '--field=a;b;1,"x":2' '--color=red' '--image-height=1,"x":2'; do
        run bash discord.sh --title t "$args"
        [ "$status" -eq 1 ]
        [[ "${lines[0]}" == "fatal: illegal "* ]]
    done
    [ ! -e "$MOCK_DIR/payload" ]
}

@test "payload: --avatar-url=<url> does not swallow the next option" {
    run bash discord.sh --avatar-url=https://a/a --text t
    [ "$(sent .avatar_url)" = "https://a/a" ]
    [ "$(sent .content)" = "t" ]
}

@test "payload: timestamp" {
    run bash discord.sh --title t --timestamp
    [[ "$(sent '.embeds[0].timestamp')" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$ ]]
}

@test "payload: long title is truncated, with the warning kept off stdout" {
    long="$(printf '%0300d' 0)"
    [ "$(bash discord.sh --dry-run --title "$long" 2>/dev/null | jq '.embeds[0].title | length')" = "256" ]
    run bash discord.sh --title "$long"
    [ "${lines[0]}" = "warning: embed title limited to 256 characters" ]
    [ "$status" -eq 0 ]
}

@test "payload: options are not inherited from the environment" {
    text=leak modify=1 run bash discord.sh --username u
    [ "$(<"$MOCK_DIR/method")" = "POST" ]
    [ "$(sent .content)" = "null" ]
}

# Webhook
@test "webhook: token and text are not in curl's or jq's arguments" {
    mkdir "$BATS_TEST_TMPDIR/bin"
    for tool in curl jq; do
        printf '#!/bin/sh\nprintf "%%s\\n" "$@" >>"%s/args"\nexec "%s" "$@"\n' \
            "$BATS_TEST_TMPDIR" "$(command -v $tool)" >"$BATS_TEST_TMPDIR/bin/$tool"
        chmod +x "$BATS_TEST_TMPDIR/bin/$tool"
    done
    PATH="$BATS_TEST_TMPDIR/bin:$PATH" run bash discord.sh --text s3cret
    [ "$status" -eq 0 ]
    [ "$(sent .content)" = "s3cret" ]
    grep -q http_code "$BATS_TEST_TMPDIR/args"
    if grep -E 'api/webhooks|s3cret' "$BATS_TEST_TMPDIR/args"; then false; fi
}

@test "webhook: clear text and non-HTTP URLs are refused, without printing them" {
    for url in http://discord.com/api/s3cret http://localhost:1@evil.example/s3cret file:///etc/s3cret 'https://a/"s3cret'; do
        run bash discord.sh --text t --webhook-url "$url"
        [ "$status" -eq 3 ]
        [[ "$output" != *s3cret* ]]
    done
}

@test "webhook: surrounding whitespace is ignored" {
    run bash discord.sh --text t --webhook-url " $DISCORD_WEBHOOK"$'\r\n'
    [ "$status" -eq 0 ]
}

@test "webhook: ?wait=true is a success" {
    run bash discord.sh --text t --webhook-url "$DISCORD_WEBHOOK?wait=true"
    [ "$status" -eq 0 ]
}

@test "webhook: a local URL is not sent through a proxy" {
    no_proxy='' NO_PROXY='' http_proxy="$MOCK_URL" run bash discord.sh --text t
    [ "$status" -eq 0 ]
    [ "$(<"$MOCK_DIR/path")" = "/api/webhooks/1/token" ]
}

@test "webhook: redirects are not followed, even if .curlrc asks to (should fail)" {
    echo location >"$BATS_TEST_TMPDIR/.curlrc"
    CURL_HOME="$BATS_TEST_TMPDIR" run bash discord.sh --text t --webhook-url "$MOCK_URL/redirect"
    [ "$status" -eq 1 ]
    [ "$(<"$MOCK_DIR/path")" = "/redirect" ]
}

# Files
@test "file: content, name with special characters and message" {
    path="$BATS_TEST_TMPDIR/a;type=b,c d.txt"
    echo hello >"$path"
    run bash discord.sh --file "$path" --text 'see ;type=text/html "this"'
    [ "$status" -eq 0 ]
    [ "$(<"$MOCK_DIR/file")" = "hello" ]
    [ "$(<"$MOCK_DIR/filename")" = "a;type=b,c d.txt" ]
    [ "$(sent .content)" = 'see ;type=text/html "this"' ]
}

@test "file: from stdin" {
    run bash discord.sh --file - <<<"piped"
    [ "$status" -eq 0 ]
    [ "$(<"$MOCK_DIR/file")" = "piped" ]
    [ "$(<"$MOCK_DIR/filename")" = "-" ]
}

@test "file: unreadable stdin, or stdin used twice (should fail)" {
    run bash discord.sh --file - <"$BATS_TEST_TMPDIR"
    [ "$status" -eq 1 ]
    run bash discord.sh --stdin <"$BATS_TEST_TMPDIR"
    [ "$status" -eq 1 ]
    run bash discord.sh --file - --stdin <<<"piped"
    [ "$status" -eq 1 ]
    [ ! -e "$MOCK_DIR/payload" ]
}

@test "file: HTTP error (should fail)" {
    run bash discord.sh --file README.md --webhook-url "$MOCK_URL/invalid/x"
    [ "$status" -eq 1 ]
    [[ "${lines[0]}" == "error! HTTP 401 "* ]]
}

# Modify
@test "modify: sends name and image" {
    run bash discord.sh --modify --username n --avatar "$MOCK_URL/avatar.png"
    [ "$status" -eq 0 ]
    [ "$(<"$MOCK_DIR/method")" = "PATCH" ]
    [ "$(sent .name)" = "n" ]
    [[ "$(sent .avatar)" == "data:image/png;base64,iVBOR"* ]]
}

@test "modify: HTTP error (should fail)" {
    run bash discord.sh --modify --username n --webhook-url "$MOCK_URL/invalid/x"
    [ "$status" -eq 1 ]
}

@test "modify: local file, missing or non-image avatar (should fail)" {
    for url in "file://$PWD/assets/discordsh-dark.png" "$MOCK_URL/none.png" "$MOCK_URL/page.html"; do
        run bash discord.sh --modify --avatar "$url"
        [ "$status" -eq 1 ]
        [[ "${lines[0]}" == *avatar* ]]
    done
    [ ! -e "$MOCK_DIR/payload" ]
}

@test "modify: with message options (should fail)" {
    run bash discord.sh --modify --username n --text t
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "fatal: --modify only accepts --username and --avatar" ]
}
