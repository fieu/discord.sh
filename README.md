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
- - [Proper character escaping](#proper-character-escaping)
- [Contributing](#contributing)
- [License](#license)

### Features
- Create and send very customizable and beautiful Discord messages 🎉 ✨
- Less than 600 lines of pure Bash 😎
- Extremely lightweight ⚡ 🚀
- Only requires [curl][curl] and [jq][jq] to run 🔥

### Dependencies

- [bash][bash] (GNU Bourne-Again SHell)
- [bats][bats] (tests)
- [curl][curl] (http requests)
- [jq][jq] (JSON parsing)
- [base64][base64] (webhook avatar modification)
- [file][file] (MIME type retrieval for webhook avatar modification)

## Usage

### 1. Setting up a Discord webhook.

1. [Setup a webhook][webhook] in the desired Discord text channel
2. Download (or clone) a copy of `discord.sh`

   ```bash
   # Using curl
   curl -o discord.sh https://github.com/fieu/discord.sh/releases/download/latest/discord.sh

   # Using wget
   wget -O discord.sh https://github.com/fieu/discord.sh/releases/download/latest/discord.sh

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

__Sending a file (up to 8MB, per Discord limitations)__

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
> The following options are valid: `--username` and `--modify`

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

### • `--replace <key>`
> This option keeps only the **latest** message of a given kind in the channel. Before sending, `discord.sh` deletes the message it posted the previous time you used the same `<key>`, then posts the new message and remembers its ID for next time.

This is useful for status/heartbeat style notifications where you want a single, always-up-to-date message rather than a growing wall of duplicates (e.g. a "server status", "deploy progress", or "current build" message).

How it works:
1. The ID of the message sent with a given `<key>` is stored in a file named `.discord_msg_<key>` next to `discord.sh`.
2. On the next run with the same `<key>`, that stored message is deleted from Discord and the ID file is removed.
3. The new message is sent (with `?wait=true` so Discord returns the message object), and its ID is written back to `.discord_msg_<key>`.

> **Note**
> The first run with a new `<key>` has nothing to delete, so it simply sends the message and saves its ID. Deletion of the previous message is best-effort — if it was already removed in Discord, sending still proceeds.

#### Example
```bash
# First run: posts the message and saves its ID to .discord_msg_status
$ ./discord.sh \
  --webhook-url="$WEBHOOK" \
  --replace status \
  --username "Status Bot" \
  --text "🟢 Server is online"

# Later run: deletes the previous "status" message, then posts the updated one
$ ./discord.sh \
  --webhook-url="$WEBHOOK" \
  --replace status \
  --username "Status Bot" \
  --text "🔴 Server is offline"
```

You can keep several independent replaceable messages by using different keys:
```bash
$ ./discord.sh --webhook-url="$WEBHOOK" --replace deploy --text "Deploying v1.2.3…"
$ ./discord.sh --webhook-url="$WEBHOOK" --replace build  --text "Build #42 passed ✅"
```

The `--replace=<key>` syntax (with an equals sign) is also supported.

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
### Proper character escaping
If you want to show the output of a file or `stdin` via [discord.sh][discord.sh], and your file includes special characters such as ``backticks (`)`` and `"`, then you can't simply `cat filename`. You will need to properly escape special characters.

One of the easiest methods to output properly escaped text from a file is to use `jq`, `cut`, and `rev`

#### Prerequisites
* [jq][jq] - Character escaping
* [cut][cut] - Cut characters from string (part of [coreutils][coreutils], included by default on most systems)
* [rev][rev] - Reversing of characters (part of [util-linux][util-linux], included by default on most systems)


#### Usage (contents of file)
1. Simply pass `filename` to the following command to escape the file contents to `stdout`:
```bash
jq -Rs . <filename | cut -c 2- | rev | cut -c 2- | rev
```
---
#### Usage (contents of `stdin`)
1. Simply pipe `stdin` to the beginning of the following command to escape the contents to `stdout`:
```bash
cat `filename` | jq -Rs . | cut -c 2- | rev | cut -c 2- | rev
```
---
2. Assuming `filename` or `stdin` contains the following contents when viewed in an editor such as `vim` or `nano`:
```
    ```php
    <?php echo "Hello, world!" ?>
    ```

    :smile:

    Bobs your uncle. !@#$%^&*()_}{":?><,./;'[]-=
```
3. If you ran the command, the output would be:
```
```php\n<?php echo \"Hello, world!\" ?>\n```\n\n:smile:\n\nBobs your uncle. !@#$%^&*()_}{\":?><,./;'[]-=\n
```
4. In order to use it in [discord.sh][discord.sh], all we have to do is pass that command within a [subshell](https://en.wikipedia.org/wiki/Child_process).
---
5. Usage (contents of file)
```bash
./discord.sh --webhook-url "$WEBHOOK_URL" --text "$(jq -Rs . <filename | cut -c 2- | rev | cut -c 2- | rev)"
```
---
5. Usage (contents of `stdin`)
```bash
./discord.sh --webhook-url "$WEBHOOK_URL" --text "$(cat filename | jq -Rs . | cut -c 2- | rev | cut -c 2- | rev)"
```
5. Result:

![Screenshot](https://i.imgur.com/VZH5Xsj.png)

#### Usage (contents of stdin)
Simply pass `filename` to the following command to escape the file to `stdout`:
```bash
jq -Rs . <filename | cut -c 2- | rev | cut -c 2- | rev
```


#### Explanation
`jq` takes the file in as `stdin` then escapes it. We then pipe it to cut to remove the first 2 "indexes" meaning the first character which is a `"` that `jq` adds. We then pip that into `rev` to reverse the text as a whole, then pipe that into `cut` to remove the first 2 "indexes" or first (last) character which is once again a `"` that `jq` adds. Finally we re-reverse the text back to the standard order. The command will output to `stdout`


## Contributing
Pull requests are welcome. For major changes, please open an issue first to discuss what you would like to change.

Please make sure to update tests as appropriate.

## License
[GPL-3.0](https://www.gnu.org/licenses/gpl-3.0.en.html)

<div class="weg-spacer" style="margin:2em;"></div>

Made with 💖 by [ChaoticWeg][weg] & [fieu][fieu] || Documentation and design by [fieu][fieu] and [Matt][matt]

<!-- Programs -->
[slack]: https://github.com/rockymadden/slack-cli/
[discord.sh]: https://github.com/fieu/discord.sh
[curl]: https://curl.haxx.se/
[bash]: https://www.gnu.org/software/bash/
[bats]: https://github.com/bats-core/bats-core
[jq]: https://stedolan.github.io/jq/
[rev]: https://linux.die.net/man/1/rev
[cut]: https://linux.die.net/man/1/cut
[coreutils]: https://www.gnu.org/software/coreutils/coreutils.html
[util-linux]: https://en.wikipedia.org/wiki/Util-linux
[base64]: https://wiki.openssl.org/index.php/Command_Line_Utilities#Base64_Encoding_Strings
[file]: https://github.com/file/file
<!-- Documentation -->
[webhook]: https://support.discordapp.com/hc/en-us/articles/228383668-Intro-to-Webhooks
<!--  Contributors -->
[weg]: https://chaoticweg.cc
[fieu]: https://github.com/fieu
[matt]: https://github.com/MatthewDietrich
