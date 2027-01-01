<h4 align="center">
  <br>
  <a href="https://github.com/fieu/discord.sh">
  <picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/discordsh-dark.png">
  <img alt="discord.sh" src="assets/discordsh-light.png">
</picture>
</a>
  <br>
  <br>
</h4>

<p align="center" id="badges">
  <a href="https://github.com/fieu/discord.sh/actions"><img alt="GitHub Actions Workflow Status" src="https://img.shields.io/github/actions/workflow/status/fieu/discord.sh/tests.yml"></a>
  <a href="https://github.com/fieu/discord.sh/releases/latest"><img alt="GitHub Release" src="https://img.shields.io/github/v/release/fieu/discord.sh"></a>
  <a href="https://github.com/fieu/discord.sh/releases/latest"><img alt="GitHub Downloads (all assets, all releases)" src="https://img.shields.io/github/downloads/fieu/discord.sh/total"></a>
  <a href="https://github.com/fieu/discord.sh/stargazers"><img alt="GitHub Repo stars" src="https://img.shields.io/github/stars/fieu/discord.sh?style=flat"></a>
</p>

> Write-only command-line integration for Discord webhooks, written in 100% Bash script. Influenced heavily by [slack-cli][slack].

<p align="center"><img alt="discord.sh demo" src="assets/demo.gif"></p>

## Table of Contents
- [Features](#features)
- [Dependencies](#dependencies)
- [Usage](#usage)
- [Options](#options)
- [Tips](#tips)
- - [Special characters](#special-characters)
- [Security](#security)
- [Contributing](#contributing)
- [License](#license)

### Features
- Create and send very customizable and beautiful Discord messages 🎉 ✨
- Less than 600 lines of pure Bash 😎
- Extremely lightweight ⚡ 🚀
- Only requires [curl][curl] and [jq][jq] to run 🔥

### Dependencies

- [bash][bash] (GNU Bourne-Again SHell)
- [curl][curl] (http requests)
- [jq][jq] 1.6 or later (JSON building)
- [base64][base64] (webhook avatar modification)
- [file][file] (MIME type retrieval for webhook avatar modification)

## Usage

### 1. Setting up a Discord webhook.

1. [Setup a webhook][webhook] in the desired Discord text channel
2. Download (or clone) a copy of `discord.sh`

   ```bash
   # Using curl
   curl -fL -o discord.sh https://github.com/fieu/discord.sh/releases/latest/download/discord.sh

   # Using wget
   wget -O discord.sh https://github.com/fieu/discord.sh/releases/latest/download/discord.sh

   # Make it executable
   chmod +x discord.sh
   ```
3. Point `discord.sh` at a webhook endpoint (see below)
4. Go nuts.

### 2. Specifying a Webhook URL within `discord.sh`

There are three ways to point `discord.sh` at a webhook endpoint, in order of priority that `discord.sh` takes:

1. Pass the webhook URL as an argument to `discord.sh` using `--webhook-url`
2. Set an environment variable called `$DISCORD_WEBHOOK`
3. Create a file called `.webhook` in the same directory as `discord.sh`, containing only the webhook URL

### 3. Using the script

__Simple chat example__

```bash
$ ./discord.sh --webhook-url="$WEBHOOK" --text "Hello, world!"
```

__Simple chat example with custom username and avatar__

```bash
$ ./discord.sh \
  --webhook-url="$WEBHOOK" \
  --username "NotificationBot" \
  --avatar "https://i.imgur.com/12jyR5Q.png" \
  --text "Hello, world!"
```

__Advanced chat example using an embed (using all possible options)__

```bash
$ ./discord.sh \
  --webhook-url="$WEBHOOK" \
  --username "NotificationBot" \
  --avatar "https://i.imgur.com/12jyR5Q.png" \
  --text "Check out this embed!" \
  --title "New Notification!" \
  --description "This is a description\nPretty cool huh?" \
  --color "0xFFFFFF" \
  --url "https://github.com/fieu/discord.sh" \
  --author "discord.sh" \
  --author-url "https://github.com/fieu/discord.sh" \
  --author-icon "https://i.imgur.com/12jyR5Q.png" \
  --image "https://i.imgur.com/12jyR5Q.png" \
  --thumbnail "https://i.imgur.com/12jyR5Q.png" \
  --field "Author;ChaoticWeg" \
  --field "Author;fieu" \
  --footer "discord.sh" \
  --footer-icon "https://i.imgur.com/12jyR5Q.png" \
  --timestamp
```

__Sending a file (the size limit is set by Discord)__

_Note: per the Discord webhook API, posts cannot contain embeds **and** file attachments. Therefore, `discord.sh` will bail out when trying to build a message with embeds and files. The best practice is to send the message with embeds before sending a file._

```bash
$ ./discord.sh \
  --webhook-url="$WEBHOOK" \
  --file README.md \
  --username "Notification Bot" \
  --text "Check out this README.md file!"
```

## Options

### • `--webhook-url <url>`
> This should be set to your Discord webhook URL. You may alternatively set the environment variable `DISCORD_WEBHOOK` to your Discord webhook URL and that way you don't have to pass in the webhook URL inline.

### • `--text <string>`
> This is basic text like shown below.

![](https://i.imgur.com/LQx7PLT.png)

### • `--stdin`
> This allows you to pipe content from stdin instead of using `--text`. Any `--text` argument will be ignored when `--stdin` is used.

#### Example
```bash
$ echo "Hello from stdin!" | ./discord.sh --webhook-url="$WEBHOOK" --stdin

$ cat logfile.txt | ./discord.sh --webhook-url="$WEBHOOK" --stdin --username "Log Bot"
```

### • `--username <string>`
> You can override the username of the webhook "bot" with this flag.

![](https://i.imgur.com/jTA9XgW.png)

### • `--avatar <url>`
> You can override the avatar of the webhook "bot" with this flag.

![](https://i.imgur.com/lni4fI3.png)

### • `--modify`
> You can permanently change the username and avatar of the webhook.
> The following options are valid: `--username` and `--avatar`

> **Warning**
> No other options may be passed, including those for sending messages.

#### Example
```bash
$ ./discord.sh \
  --modify \
  --username "NotifBot" \
  --avatar "https://i.imgur.com/12jyR5Q.png" 
```

Once executed, all other webhook messages by default will contain the username and avatar set.

![](https://i.imgur.com/ZYUBiil.png)
## Advanced Options

Now we're going to look at how to setup a custom embed message.

### • `--title <string>`
> This option allows you to set the title of the embed.

![](https://i.imgur.com/LRB77rl.png)

### • `--description <string>`
> This option allows you to set the description of the embed.

![](https://i.imgur.com/Wdo7J1N.png)

### • `--color <string>`
> This option allows you to set color on the left of the embed.

#### Input Syntax 1: `0x` + `COLOR HEX`
#### Input Syntax 2: `COLOR DEC`
#### Input Example 1: `--color 0xFFFFFF`
#### Input Example 2: `--color 16777215`

![](https://i.imgur.com/cUQPjoK.png)

### • `--url <url>`
> This option allows you to set the URL of the `--title` flag within the embed.

![](https://i.imgur.com/xqTcE5p.png)

### • `--author <string>`
> This option allows you to set the author name of the embed.

![](https://i.imgur.com/dL4hvyw.png)

### • `--author-url <url>`
> This option allows you to set the author URL of the `--author` flag within the embed.

![](https://i.imgur.com/0E39bcV.png)

### • `--author-icon <url>`
> This option allows you to set the author icon that sits to the left of the `--author` flag within the embed.

![](https://i.imgur.com/hHReI85.png)

### • `--image <url>`
> This option allows you to set the image that sits within the embed.

![](https://i.imgur.com/v3qrJpS.png)

### • `--thumbnail <url>`
> This option allows you to set the thumbnail that sits to the right within the embed.

![](https://i.imgur.com/ogzUeHl.png)

### • `--field <name;value;inline>`
> This option allows you to add fields to your embed. You may use this option multiple times up to 25 times.
Example usage:
```bash
$ ./discord.sh \
  --webhook-url="$WEBHOOK" \
  --username "System Status" \
  --description "Here are your system stats!" \
  --field "Hostname;localhost;false" \
  --field "CPU;95%" \
  --field "Disk Usage;120/512GB"
```
![](https://i.imgur.com/wPKmCdM.png)
### • `--footer <string>`
> This option allows you to set the thumbnail that sits to the right within the embed.

![](https://i.imgur.com/xqlgW9t.png)

### • `--footer-icon <url>`
> This option allows you to set the footer icon that sites to the right of the `--footer` flag within the embed.

![](https://i.imgur.com/YfvfW2h.png)

### • `--timestamp`
> This option allows you to define whether the timestamp is displayed on the embed message or not.
![](https://i.imgur.com/T5EhvyB.png)

## Tips
### Special characters
Quotes, line breaks, backticks and so on need no escaping. To send the contents of a file as text, pipe it:

```bash
$ ./discord.sh --webhook-url="$WEBHOOK" --stdin <filename
```

JSON escape sequences (`\n`, `\t`, `\"`, `\\`, `\u00e9`...) are decoded, so `--text "one\ntwo"` sends two lines. Any other backslash is sent as is. To send a literal `\n`, write `\\n`: this matters for text such as the Windows path `C:\new`.

## Security

Anyone who has the webhook URL can post to your channel. `discord.sh` refuses to send it over plain HTTP (except to `localhost`), never prints it, and does not pass it in `curl`'s arguments. On a shared machine, give it through `$DISCORD_WEBHOOK` or a `.webhook` file (`chmod 600 .webhook`) rather than `--webhook-url`, as the arguments of `discord.sh` itself are visible to other users.

Text you send can still mention people (`@everyone`). Keep that in mind when sending text you do not control.

Errors and warnings are printed to stderr, and the exit code is non-zero whenever Discord did not accept the request.

## Contributing
Pull requests are welcome. For major changes, please open an issue first to discuss what you would like to change.

Please make sure to update tests as appropriate. `make` runs ShellCheck and the [Bats][bats] tests, and downloads both tools into `.tools/`. The tests need Python 3 and run against a local stand-in for Discord: no webhook is needed.

## License
[GPL-3.0](https://www.gnu.org/licenses/gpl-3.0.en.html)

<div class="weg-spacer" style="margin:2em;"></div>

Made with 💖 by [ChaoticWeg][weg] & [fieu][fieu] || Documentation and design by [fieu][fieu] and [Matt][matt]

<!-- Programs -->
[slack]: https://github.com/rockymadden/slack-cli/
[discord.sh]: https://github.com/fieu/discord.sh
[curl]: https://curl.se/
[bash]: https://www.gnu.org/software/bash/
[bats]: https://github.com/bats-core/bats-core
[jq]: https://jqlang.org/
[base64]: https://wiki.openssl.org/index.php/Command_Line_Utilities#Base64_Encoding_Strings
[file]: https://github.com/file/file
<!-- Documentation -->
[webhook]: https://support.discordapp.com/hc/en-us/articles/228383668-Intro-to-Webhooks
<!--  Contributors -->
[weg]: https://chaoticweg.cc
[fieu]: https://github.com/fieu
[matt]: https://github.com/MatthewDietrich
