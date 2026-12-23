<div align="center">

<a href="https://sysaru.com"><img src=".github/assets/banner.svg" width="100%" alt="Sysaru App: A Social App for Online Communities"></a>

<br>

<a href="https://github.com/dpnmw/sysaru-app/releases"><img alt="Version 1.0.0" src=".github/assets/badge-version.svg"></a>
<img alt="Discourse plugin" src=".github/assets/badge-discourse.svg">
<a href="LICENSE"><img alt="License: Sysaru Plugin License" src=".github/assets/badge-license.svg"></a>

<br>
<br>

<b>
<a href="#features">Features</a> &nbsp;&nbsp;•&nbsp;&nbsp;
<a href="#requirements">Requirements</a> &nbsp;&nbsp;•&nbsp;&nbsp;
<a href="#installation">Installation</a> &nbsp;&nbsp;•&nbsp;&nbsp;
<a href="#support">Support</a> &nbsp;&nbsp;•&nbsp;&nbsp;
<a href="#troubleshooting">Troubleshooting</a> &nbsp;&nbsp;•&nbsp;&nbsp;
<a href="#license">License</a>
</b>

</div>

<br>

## Overview

Sysaru App is the server-side component of the [Sysaru](https://sysaru.com) mobile app for
iPhone, iPad, Android and macOS. It connects your Discourse forum to the app:
native sign-in, push notifications, a directory listing, feature switches and
usage analytics, all managed from **Admin → Plugins → Sysaru App**.

## Features

<table>
<tr>
<td width="50%" valign="top">
<br>
<b>Analytics</b>
<p>Active users, sign-ins, push reach and posts made from the app.</p>
</td>
<td width="50%" valign="top">
<br>
<b>Authentication</b>
<p>Native sign-in inside the app, email-code login and the sign-in methods offered.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<br>
<b>Connect</b>
<p>List this community in the app's Explore directory.</p>
</td>
<td width="50%" valign="top">
<br>
<b>Features</b>
<p>Turn app features on or off, and set video thumbnails.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<br>
<b>Notifications</b>
<p>Set up push delivery and manage registered devices.</p>
</td>
<td width="50%" valign="top">
<br>
<b>Support</b>
<p>Updates, the diagnostic report and troubleshooting.</p>
</td>
</tr>
</table>

### Highlights

- **Push notifications** to iPhone, iPad, Android and macOS through the Sysaru
  push relay, with a daily allowance set by your push plan.
- **Safe by design.** A bad release disables the plugin, never the forum.
- **Admin pages in 48 languages** alongside English.

## Requirements

- A self-hosted Discourse forum, installed with the standard Docker setup in
  `/var/discourse`.
- The Sysaru app on your members' devices.
- A Sysaru push plan, for push notifications.

## Installation

Add the plugin to `containers/app.yml`, under `hooks` and `after_code`:

```yaml
hooks:
  after_code:
    - exec:
        cd: $home/plugins
        cmd:
          - git clone https://github.com/dpnmw/sysaru-app.git
```

Then rebuild the container:

```bash
cd /var/discourse && ./launcher rebuild app
```

It is on by default, so open **Admin → Plugins → Sysaru App**.

### Quick start

1. Open **Authentication** and choose the sign-in methods the app may offer.
2. Open **Connect** if you want to list the community in the Explore directory.
3. Open **Features** to choose which app capabilities members can use.
4. Open **Notifications** to activate and test push delivery when you have a
   Sysaru push plan.

### Updating

Rebuild the container to fetch the latest plugin code and apply any migrations:

```bash
cd /var/discourse && ./launcher rebuild app
```

### Private pushes

A push for a private message, a private chat message, mention, invitation or
watched thread, or a notification about a topic or post that signed out
visitors cannot see carries a fixed title, an empty body and the fields below.
The app uses them to open the right place. The push carries no message text,
topic title, channel title or username.

| Title | When |
|---|---|
| New Private Message, New Group Message | a private message |
| New Chat Message | a chat message, mention, invitation or watched thread in a channel that is not open to everyone |
| Private Reply | a post in a topic that signed out visitors cannot see |
| New Notification | a notification about such a topic that names no post |

| Field | Value | Sent with |
|---|---|---|
| `notification_type` | Discourse notification type number, as text | every private push |
| `base_url` | the forum's address | every private push |
| `topic_id` | topic number | private messages and restricted topics |
| `post_number` | post number in the topic | private messages and restricted posts |
| `is_pm` | `true` | private messages |
| `is_chat` | `true` | private chat |
| `chat_channel_id` | channel number | private chat |
| `chat_message_id` | message number | private chat |
| `chat_thread_id` | thread number | private chat in a thread |

A field with no value is left out. A forum sends `base_url`, `post_number`,
`is_chat`, `chat_message_id` and `chat_thread_id` only after a rebuild has
fetched this version of the plugin.

### Direct message pushes

A chat message in a personal or group direct message sends a push even when
nobody is mentioned, to each member who has the app registered and whom
Discourse itself would notify: not the sender, not a muted channel, not a
notification level of mentions only, not do not disturb, not an ignored or muted
sender, not a member with chat turned off, and not a member reading the channel
at that moment. The push has the title New Chat Message, an empty body and
`notification_type`, `base_url`, `is_chat`, `chat_channel_id`,
`chat_message_id` and, in a thread, `chat_thread_id`. A mention in a direct
message, and a watched thread, push once. A category channel sends nothing
unless a member is mentioned.

### Telemetry

Sysaru App sends a weekly install heartbeat to DPN Media Works containing the
site URL, plugin and Discourse versions, push-license status, total user count
and 30-day active-user count. It does not send user identities or forum
content. Telemetry is **on by default** and can be switched off from the
**Support** tab.

## Support

The **Support** tab under **Admin → Plugins → Sysaru App** shows the installed
version and current commit, whether an update is waiting, and lets you copy or
download a diagnostic report. Secrets in the report are masked.

Get support at the following links.

<a href="https://community.sysaru.com"><img alt="Sysaru Community Forum" src=".github/assets/badge-forum.svg"></a>
<a href="https://sysaru.com/support"><img alt="Support Guides" src=".github/assets/badge-support.svg"></a>

## Troubleshooting

### If the forum will not start

`./launcher rebuild app` stops the running container **before** it builds the
new one, so a build that fails leaves the site down rather than falling back.

> [!TIP]
> Bring the forum straight back up on the last working build:
>
> ```bash
> cd /var/discourse && ./launcher start app
> ```

If the previous image is still available, this starts the forum with the
version of Sysaru App it contained. You can then investigate the failed rebuild:

| Symptom | Where to look |
|---|---|
| The rebuild failed | Scroll up through the rebuild output, as there is often more than one error. `DEBUG=1 ./launcher rebuild app` keeps the failed build as the image `local_discourse/app-debug` so it can be inspected. |
| Site up, Sysaru App missing entirely | `./launcher logs app`, look for `[SysaruApp] load failed` |
| Site up, Sysaru App partly working | Admin, Logs (`/logs`), look for `[SysaruApp] initialization failed` |
| Admin pages broken after an update | Open `/safe-mode?no_unofficial_plugins=true`, which loads the forum without any third-party plugin JavaScript |

`./discourse-doctor` checks the common container problems.

> [!NOTE]
> Sysaru App includes a load guard designed to keep Discourse bootable if the
> plugin fails while loading or initialising. The failure is logged and the
> affected plugin functionality remains inactive.

<details>
<summary><b>Removing Sysaru App</b></summary>
<br>

Remove this line from `containers/app.yml`, remove any `exec` block left empty
by that change, and rebuild:

```yaml
- git clone https://github.com/dpnmw/sysaru-app.git
```

</details>

Send `./launcher logs app` output, or the failed rebuild output, with any
support request.

## License

Sysaru App is licensed under the **Sysaru Plugin License**. You may run and
modify it on forums you own or operate, including commercial ones. You may not
resell or redistribute it, offer it as a hosted service, or use it to build a
competing product. See [LICENSE](LICENSE) and [COPYRIGHT.md](COPYRIGHT.md).

Sysaru is a trademark of DPN Media Works. The license grants no right to use the
Sysaru name or logo.


<br>

<div align="center">
<a href="https://sysaru.com">© Sysaru.com 2026</a>
<br>
<sub>Developed by <b>DPN Media Works</b></sub>
</div>
