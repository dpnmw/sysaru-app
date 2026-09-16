# Sysaru App

## If the forum will not start

`./launcher rebuild app` stops the running container **before** it builds the
new one, so a build that fails leaves the site down rather than falling back.
Bring it straight back up on the last working build:

```bash
cd /var/discourse && ./launcher start app
```

The forum is online again in seconds, on the image it was running before, with
Sysaru App at its previous version. Nothing is lost and there is no rush to fix
anything. Work out the cause afterwards:

| Symptom | Where to look |
|---|---|
| The rebuild failed | Scroll up through the rebuild output, there is often more than one error. `DEBUG=1 ./launcher rebuild app` keeps the failed build as the image `local_discourse/app-debug` so it can be inspected. |
| Site up, Sysaru App missing entirely | `./launcher logs app`, look for `[SysaruApp] load failed` |
| Site up, Sysaru App partly working | Admin, Logs (`/logs`), look for `[SysaruApp] initialization failed` |
| Admin pages broken after an update | Open `/safe-mode?no_unofficial_plugins=true`, which loads the forum without any third party plugin JavaScript |

`./discourse-doctor` checks the common container problems.

Sysaru App will not take the forum down by itself. `plugin.rb` traps anything
raised while it loads or initialises, records it and leaves the plugin
inactive, so a bad release costs you the plugin rather than the site.

To remove it completely, delete this line from `containers/app.yml` and
rebuild:

```
- git clone https://github.com/dpnmw/sysaru-app.git
```

Send `./launcher logs app` output, or the failed rebuild output, with any
support request.
