# chatterino-streamlink

Open video links posted in [Chatterino](https://chatterino.com/) chat with
[Streamlink](https://streamlink.github.io/) in VLC — YouTube, Kick, Twitch, or
anything else Streamlink has a plugin for.

Select a URL in chat → right-click → **Execute command ▸ /sl**.

Windows only.

## Why this isn't a Chatterino plugin

It can't be. Two independent blockers in Chatterino's Lua plugin API:

1. **No context-menu API.** The link right-click menu is built by
   `addLinkContextMenuItems()` and offers exactly *Open link*, *Open link
   incognito*, and *Copy link*. Streamlink appears only in
   `addTwitchLinkContextMenuItems()`, gated behind a regex matching Twitch
   channel URLs. Nothing in the Lua API can add menu entries.
2. **The sandbox can't spawn processes.** `os` is removed entirely, and
   `io.popen` / `io.tmpfile` are stubbed to return errors. Even with a trigger,
   a plugin couldn't launch Streamlink.

Chatterino's built-in `/streamlink` command doesn't help either — it hardcodes
`"twitch.tv/" + channel`, so it can't take a YouTube URL.

So this works around both: it registers a `streamlink:` URI scheme that Windows
resolves to a launcher script, and points a Chatterino custom command at it
through `/openurl`. Custom commands can opt into the message context menu, which
is where the right-click entry comes from.

Upstream feature request:
[Chatterino/chatterino2#7156](https://github.com/Chatterino/chatterino2/discussions/7156).

## Requirements

- [Streamlink](https://streamlink.github.io/install.html) (tested on 8.5.0)
- [VLC](https://www.videolan.org/vlc/) — or any player, via `-Player`
- Chatterino 2.4.0 or newer (needs `showInMsgContextMenu`; tested on 2.5.5)

## Install

Close Chatterino first — it rewrites its config on exit and will clobber the
command otherwise.

```powershell
git clone https://github.com/ContinualDissapointment/chatterino-streamlink
cd chatterino-streamlink
.\install.ps1
```

Per-user only: no admin rights, nothing machine-wide.

Options:

```powershell
.\install.ps1 -Quality "720p,best"       # quality, with fallbacks
.\install.ps1 -Player "C:\...\mpv.exe"   # different player
.\install.ps1 -CommandName "/vlc"        # also the right-click menu label
```

## Usage

**Right-click** — select the URL text in a message, right-click, then
**Execute command ▸ /sl**. If the message is nothing but a link you can skip
selecting; with nothing selected Chatterino passes the whole message text, so
`{1}` is the first word.

**Typed** — `/sl https://youtu.be/dQw4w9WgXcQ`

## Configuration

Quality and player path live at the top of
`%LOCALAPPDATA%\StreamlinkURI\sl-open.cmd`; edit them directly, no reinstall
needed.

The launcher runs hidden. To watch it, change the `0` in the final `sh.Run` of
`sl-open.vbs` to `1`.

## Troubleshooting

`%LOCALAPPDATA%\StreamlinkURI\last-run.log` holds Streamlink's output from the
most recent run (overwritten each time). Failures also raise a dialog with the
log contents.

**Command comes back "Unrecognized command: /sl"** — Chatterino didn't load it.
Commands live in `commands.json`, *not* `settings.json`; if you edited the
latter by hand, the key is preserved but never read. Close Chatterino, re-run
`install.ps1`, reopen.

**The URL opens in a browser instead of VLC** — your `/openurl` went to
incognito. Chatterino's `openLinksIncognito` setting routes through
`openLinkIncognito()`, which hands the string to your browser rather than
letting Windows resolve the scheme. The installed command passes `--no-private`
to prevent this; if you hand-wrote the command, add that flag.

**No "Execute command" entry in the right-click menu** —
`addCommandExecutionContextMenuItems()` returns early when no commands are
loaded, so this is the same problem as "Unrecognized command". Fix that and the
menu entry appears. It sorts *below* `Moderate`, so it can also be clipped off a
small window near the bottom of the screen.

**VLC opens then closes after a second** — should not happen now, but this is
what `--player-passthrough http` prevents. Streamlink otherwise pipes the file
through a non-seekable pipe; a small VOD (a static-image music track can be a
couple of MB for six minutes) arrives faster than real time, the pipe closes,
and VLC hits EOF before playing anything. Passthrough hands VLC the URL so it
does its own range requests. Live HLS is deliberately *not* passed through, so
Streamlink keeps handling reconnects and ad filtering for Twitch.

## Uninstall

```powershell
.\uninstall.ps1
```

Removes the install directory, the registry key, and the command.

## License

MIT
