#!/usr/bin/env bash
#
# Discord.sh - Discord on command-line
# Copyright (C) 2025 ChaoticWeg & fieu

# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.

# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.

# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <http://www.gnu.org/licenses/>.

set -uo pipefail

die() {
    local code="$1"; shift
    echo "fatal: $*" >&2
    exit "${code}"
}

command -v jq >/dev/null 2>&1 || die 2 "jq not installed"
command -v curl >/dev/null 2>&1 || die 2 "curl not installed"

thisdir="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
webhook_file="${thisdir}/.webhook"

help_text="Usage: discord.sh --webhook-url=<url> [OPTIONS]

General options:
  --help                         Display this help and exit
  --text <text>                  Body text of message to send
  --stdin                        Text of message will be piped in from stdin
  --tts                          Send message with text-to-speech enabled
  --webhook-url                  Specify the Discord webhook URL
  --dry-run                      Dry run, don't actually send message
  --version                      Print version information

File options:
  --file <file>                  Send file <file>

Identity options:
  --username <name>              Set username to <name>
  --avatar <url>                 Set avatar to image located at <url>
  --modify                       Modify webhook (pass with avatar/username permanently update webhook)

Embedded content options:
  Main:
    --title <title>              Display embed title as <title>
    --description <description>  Display embed description as <description>
    --url <url>                  URL of content
    --color <color>              Set color of bar on left border of embed
      Syntax of <color>:
        Option 1: 0x<hexadecimal number> (Example: --color 0xFFFFFF)
        Option 2: <decimal number> (Example: --color 16777215)
    --thumbnail <url>            Set thumbnail to image located at <url>

  Author:
    --author <name>                Display author name as <name>
    --author-icon <url>            Display author icon as image located at <url>
    --author-url <url>             Set author title to go to <url> when clicked

  Image:
    --image <url>                  Set image to image located at <url>
    --image-height <number>        Set image height to <number> pixels
    --image-width <number>         Set image width to <number> pixels

  Fields:
    --field <name;value;inline>  Add field to embed
        Example: --field \"CPU;95%;false\"
        Example: --field \"Hostname;localhost\"
        Types:
            name: string
            value: string
            inline: boolean (default: true) (optional)

  Footer:
    --footer <text>                Display <text> in footer
    --footer-icon <url>            Display image located at <url> in footer
    --timestamp                    Display timestamp"

# HELP TEXT PLEASE
[[ "$#" -eq 0 || "${1}" == "help" ]] && echo "$help_text" && exit 0

# Initialise every option, so that none can be inherited from the environment.
webhook_url='' text='' username='' avatar_url='' file_path=''
is_dry='' is_tts='' modify='' use_stdin='' embedding='' has_file=''
embed_title='' embed_description='' embed_url='' embed_color='' embed_timestamp=''
embed_authorname='' embed_authorurl='' embed_authoricon='' embed_thumbnail=''
embed_imageurl='' embed_imageheight='' embed_imagewidth=''
embed_footertext='' embed_footericon=''
fields=()   # flat list: name, value, inline, name, value, inline...

tmp_file=''
trap '[[ -z "${tmp_file}" ]] || rm -f -- "${tmp_file}"' EXIT

##
# add field to stack, from "name;value[;inline]"
##
add_field() {
    local _name _value _inline _rest

    [[ "${1}" == *';'* ]] || die 1 "illegal field '${1}' (expected name;value[;inline])"

    _name="${1%%;*}"
    _rest="${1#*;};;"
    _value="${_rest%%;*}"
    _rest="${_rest#*;}"
    _inline="${_rest%%;*}"
    _inline="${_inline:-true}"

    [[ "${_inline}" == "true" || "${_inline}" == "false" ]] || \
        die 1 "illegal inline value '${_inline}' in field (expected true or false)"

    fields+=("${_name}" "${_value}" "${_inline}")
}

# gather arguments
while (( "$#" )); do
    arg="${1}"; shift

    # options without a value
    case "${arg}" in
        --help|-h) echo "$help_text"; exit 0;;
        --version) echo "discord.sh version v2.1.0-dev"; exit 0;;
        --dry-run) is_dry=1; continue;;
        --tts) is_tts=1; continue;;
        --modify) modify=1; continue;;
        --stdin) use_stdin=1; continue;;
        --timestamp) embed_timestamp=1; continue;;
    esac

    # options with a value, given as either --name=value or --name value
    name="${arg%%=*}"
    case "${name}" in
        --webhook-url|--username|--avatar|--avatar-url|--text|--file) ;;
        --title|--description|--url|--color|--thumbnail|--field) embedding=1;;
        --author|--author-url|--author-icon) embedding=1;;
        --image|--image-height|--image-width) embedding=1;;
        --footer|--footer-icon) embedding=1;;
        *) die 1 "unknown argument '${arg}'";;
    esac

    if [[ "${arg}" == *=* ]]; then
        value="${arg#*=}"
    else
        (( "$#" )) || die 1 "missing value for '${name}'"
        value="${1}"; shift
    fi

    case "${name}" in
        --webhook-url) webhook_url="${value}";;
        --username) username="${value}";;
        --avatar|--avatar-url) avatar_url="${value}";;
        --text) text="${value}";;
        --file) file_path="${value}"; has_file=1;;
        --title) embed_title="${value}";;
        --description) embed_description="${value}";;
        --url) embed_url="${value}";;
        --color) embed_color="${value}";;
        --thumbnail) embed_thumbnail="${value}";;
        --field) add_field "${value}";;
        --author) embed_authorname="${value}";;
        --author-url) embed_authorurl="${value}";;
        --author-icon) embed_authoricon="${value}";;
        --image) embed_imageurl="${value}";;
        --image-height) embed_imageheight="${value}";;
        --image-width) embed_imagewidth="${value}";;
        --footer) embed_footertext="${value}";;
        --footer-icon) embed_footericon="${value}";;
    esac
done

# files must be standalone
[[ -n "${embedding}" && -n "${has_file}" ]] && \
    die 3 "files must be sent on their own without embeds (i.e. flags such as description, color, footer, etc.)"

# modifying the webhook does not send a message
[[ -n "${modify}" && -n "${text}${use_stdin}${is_tts}${embedding}${embed_timestamp}${has_file}" ]] && \
    die 1 "--modify only accepts --username and --avatar"

# stdin wins over --text
if [[ -n "${use_stdin}" ]]; then
    [[ "${file_path}" == "-" ]] && die 1 "--stdin and --file - cannot both read stdin"
    text="$(cat)" || die 1 "could not read stdin"
fi

# set webhook url (if none exists after argument handling)
[[ -z "${webhook_url}" ]] && webhook_url="${DISCORD_WEBHOOK:-}"
[[ -z "${webhook_url}" && -f "${webhook_file}" && -r "${webhook_file}" ]] && webhook_url="$(<"${webhook_file}")"

# tolerate stray whitespace around it, such as the CR of a file edited on Windows
webhook_url="${webhook_url#"${webhook_url%%[![:space:]]*}"}"
webhook_url="${webhook_url%"${webhook_url##*[![:space:]]}"}"

# no webhook could be found. bail out
[[ -z "${webhook_url}" ]] && die 1 "no --webhook-url passed or no .webhook file to read from"

# The URL holds the webhook's secret token: never send it in clear text, except to this machine.
# Do not print the URL either, as the output may end up in logs.
https_re='^https://[^"\\[:space:]]+$'
local_re='^http://(localhost|127\.0\.0\.1|\[::1\])(:[0-9]+)?/[^"\\[:space:]]*$'
[[ "${webhook_url}" =~ ${https_re} || "${webhook_url}" =~ ${local_re} ]] || \
    die 3 "malformed webhook URL (expected https://...)"

##
# download an image and print it as a data URI
##
convert_image_url_to_base64() {
    local _type

    command -v file >/dev/null 2>&1 || die 2 "file not installed"

    # only http(s): curl would otherwise happily read file:///etc/passwd
    curl -s --proto '=http,https' --connect-timeout 10 --max-time 60 \
        --max-filesize 5000000 --fail --output "${tmp_file}" --url "${1}" || \
        die 1 "could not download avatar (curl exited with code $?)"

    _type="$(file -b --mime-type "${tmp_file}")"
    [[ "${_type}" == image/* ]] || die 1 "avatar is not an image (${_type})"

    echo "data:${_type};base64,$(base64 <"${tmp_file}" | tr -d '\r\n')"
}

# Builds the payload from NUL-separated values, ended by a dot. Prints the payload on the first line,
# then warnings, if any.
# shellcheck disable=SC2016  # these are jq variables
build_program='
    # split, but keeping a last empty part, which jq 1.6 drops
    def parts($separator): . + "x" | split($separator) | .[:-1] + [.[-1][:-1]];

    # Values may hold JSON escape sequences (\n, \", \u00e9...), which are decoded. Anything that is
    # not a valid sequence is taken literally, so a value can never break out of its string.
    def is_escape:
        (.[0:1] as $c | ["/", "b", "f", "n", "r", "t"] | index([$c]) != null)
        or (.[0:1] == "u" and (.[1:5] | ascii_downcase | explode
            | length == 4 and all(.[]; (. >= 48 and . <= 57) or (. >= 97 and . <= 102))));
    def unescape:
        parts("\\\\")
        | map(parts("\\\"") | join("\"")
            | parts("\\")
            | (.[:1] | map(tojson[1:-1]))
                + (.[1:] | map((if is_escape then "\\" else "\\\\" end) + tojson[1:-1]))
            | "\"" + add + "\"" | fromjson)
        | join("\\");
    def opt($key; $value): if $value == "" then {} else {($key): $value} end;
    def num($key; $value): if $value == "" then {} else {($key): ($value | tonumber)} end;
    def obj($key; $value): if $value == {} then {} else {($key): $value} end;
    def warn($what; $value; $max):
        if ($value | length) > $max then "warning: embed \($what) limited to \($max) characters"
        else empty end;

    split("\u0000")[:-1]
    | .[0:5] as [$modify, $tts, $avatar_data, $embedding, $timestamp]
    | .[5:8] as [$color, $height, $width]
    | (.[8:] | map(unescape)) as $s
    | $s[0:3] as [$text, $username, $avatar]
    | $s[3:6] as [$title, $description, $url]
    | $s[6:9] as [$author, $author_url, $author_icon]
    | $s[9:13] as [$thumbnail, $image, $footer, $footer_icon]
    | $s[13:] as $f

    | ({}
        | if $tts != "" then .tts = true else . end
        | . + opt("content"; $text)
        | if $modify != ""
          then . + opt("name"; $username) + opt("avatar"; $avatar_data)
          else . + opt("username"; $username) + opt("avatar_url"; $avatar) end
      ) as $message

    | (if $embedding == "" then {} else
        opt("title"; $title[:256])
        + opt("description"; $description[:4096])
        + opt("url"; $url)
        + num("color"; $color)
        + (if $timestamp != "" then {timestamp: (now | todate)} else {} end)
        + obj("author"; opt("name"; $author[:256]) + opt("url"; $author_url)
            + opt("icon_url"; $author_icon))
        + obj("thumbnail"; opt("url"; $thumbnail))
        + obj("image"; opt("url"; $image) + num("height"; $height) + num("width"; $width))
        + (if ($f | length) == 0 then {} else
            {fields: [range(0; $f | length; 3) as $i
                | {name: $f[$i], value: $f[$i + 1], inline: ($f[$i + 2] == "true")}]} end)
        + obj("footer"; opt("text"; $footer[:2048]) + opt("icon_url"; $footer_icon))
      end) as $embed

    | ($message + (if $embed == {} then {} else {embeds: [$embed]} end) | tojson),
      warn("title"; $title; 256),
      warn("description"; $description; 4096),
      warn("footer text"; $footer; 2048),
      warn("author name"; $author; 256)
'

##
# build the JSON payload into $payload
##
build() {
    local _avatar_data='' _number _out

    # need to have SOMETHING to build
    [[ -z "${has_file}${text}${modify}${username}${avatar_url}" && \
        -z "${embed_title}${embed_description}${embed_imageurl}${embed_thumbnail}" && \
        -z "${embed_authorname}${embed_footertext}" && "${#fields[@]}" -eq 0 ]] && \
        die 1 "nothing to build"

    # if only specified modify but not username/avatar, exit with error
    [[ -n "${modify}" && -z "${username}${avatar_url}" ]] && \
        die 1 "must pass --username or --avatar with --modify"

    # convert hex to dec if necessary
    [[ "${embed_color}" =~ ^0x[0-9a-fA-F]{1,6}$ ]] && embed_color="$(( embed_color ))"
    [[ "${embed_color}" =~ ^[0-9]*$ ]] || die 1 "illegal color '${embed_color}'"

    for _number in "${embed_imageheight}" "${embed_imagewidth}"; do
        [[ "${_number}" =~ ^[0-9]*$ ]] || die 1 "illegal image size '${_number}'"
    done

    if [[ -n "${modify}" && -n "${avatar_url}" ]]; then
        tmp_file="$(mktemp)" || die 1 "could not create a temporary file"
        _avatar_data="$(convert_image_url_to_base64 "${avatar_url}")" || exit $?
    fi

    # Values go through stdin: it has no size limit and is not visible in the process list.
    # ${fields[@]+...} is for bash < 4.4, where an empty array counts as unset.
    _out="$({ printf '%s\0' \
        "${modify}" "${is_tts}" "${_avatar_data}" "${embedding}" "${embed_timestamp}" \
        "${embed_color}" "${embed_imageheight}" "${embed_imagewidth}" \
        "${text}" "${username}" "${avatar_url}" \
        "${embed_title}" "${embed_description}" "${embed_url}" \
        "${embed_authorname}" "${embed_authorurl}" "${embed_authoricon}" \
        "${embed_thumbnail}" "${embed_imageurl}" "${embed_footertext}" "${embed_footericon}" \
        ${fields[@]+"${fields[@]}"}; printf '.'; } | jq -Rrs "${build_program}")" || \
        die 1 "could not build the message"

    # not ${_out##*...}, which takes quadratic time in bash
    payload="${_out%%$'\n'*}"
    [[ "${#_out}" -gt "${#payload}" ]] && echo "${_out:$(( ${#payload} + 1 ))}" >&2
    return 0
}

##
# print a double-quoted string, with backslashes and quotes escaped
##
quote() {
    local _s="${1//\\/\\\\}"
    printf '"%s"' "${_s//\"/\\\"}"
}

##
# send a request, with any extra curl config lines given as arguments
#
# --no-location and --no-insecure override ~/.curlrc, which is otherwise honoured (proxy, CA...).
# The config goes through stdin, as arguments (here the webhook token) are visible to every user of
# the machine in the process list.
##
request() {
    local _response _status _code _body _proxy=''

    # a proxy would get a local URL, token included, in clear text
    [[ "${webhook_url}" == http://* ]] && _proxy='noproxy = "*"'

    _response="$(printf '%s\n' "url = $(quote "${webhook_url}")" "${_proxy}" "$@" | \
        curl -s --globoff --no-location --no-insecure --connect-timeout 10 \
            -H "Expect:" -w '\n%{http_code}' -K -)"
    _status=$?
    if [[ "${_status}" -ne 0 ]]; then
        [[ -n "${has_file}" ]] && \
            die "${_status}" "curl exited with code ${_status} when sending file \"${file_path}\""
        die "${_status}" "curl failed with code ${_status}"
    fi

    _code="${_response: -3}"
    _body="${_response%$'\n'*}"
    [[ "${_code}" == 2?? ]] && return 0

    echo "error! HTTP ${_code} ${_body}" >&2
    [[ -z "${modify}" ]] && echo "attempted to send: ${payload}" >&2
    exit 1
}

payload=''
build

if [[ -n "${is_dry}" ]]; then
    echo "${payload}"
    [[ -n "${has_file}" ]] && echo "file=${file_path}"
    exit 0
fi

json_options=$'header = "Content-Type: application/json"\nmax-time = 60'

if [[ -n "${has_file}" ]]; then
    # stdin is taken by curl's config, so keep "--file -" working through a temporary file
    upload_path="${file_path}"
    upload_name=''
    if [[ "${file_path}" == "-" ]]; then
        tmp_file="$(mktemp)" || die 1 "could not create a temporary file"
        cat >"${tmp_file}" || die 1 "could not read stdin"
        upload_path="${tmp_file}"
        upload_name=';filename="-"'
    fi
    [[ -r "${upload_path}" && ! -d "${upload_path}" ]] || die 26 "cannot read file \"${file_path}\""
    [[ "${upload_path}" == *$'\n'* ]] && die 26 "file names with line breaks are not supported"

    # The path is quoted for curl's form syntax, where ";" and "," are special, then for its config.
    # form-string takes the payload literally.
    request "form = $(quote "file=@$(quote "${upload_path}")${upload_name}")" \
        "form-string = $(quote "payload_json=${payload}")" \
        'speed-limit = 1' 'speed-time = 60'   # uploads may be long, but not stall
elif [[ -n "${modify}" ]]; then
    request 'request = "PATCH"' "${json_options}" "data-raw = $(quote "${payload}")"
else
    request "${json_options}" "data-raw = $(quote "${payload}")"
fi
