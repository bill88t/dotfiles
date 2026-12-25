Run `./dotinstall hermes` from the dotfiles root. Each `plugins/<name>/plugin.yaml` here registers its directory for symlinking into `$HERMES_HOME/plugins` (default `~/.hermes/plugins`). Existing directories are moved to `plugin-backups/` under the same Hermes home after confirmation (`-r` skips confirmation). Existing backups are never overwritten.

If `hermes` is missing from PATH, the installer skips the entire group. Otherwise it runs `hermes plugins enable <name>` for each linked plugin, including existing links. Add an empty `.allow-tool-override` file inside a plugin directory only when it needs `--allow-tool-override`, as `no-browser-vault` does.

After successful activation, the installer sends SIGTERM to your processes whose full command lines contain `hermes`, except the installer and its ancestors. This can close unrelated commands with `hermes` in their arguments. Save work first.

This plugin hides the browser vault and removes its input guidance. Credentials supplied in chat may appear in transcripts and tool calls. Other plugins do not need the override flag unless they replace built-in tools.

`noai-private` blocks a turn before inference when `NOAIPRIVATE` appears in the user message or conversation history, and replaces matching tool results before they enter model history. This does not prevent local tools from reading a file, or cover auxiliary model calls outside the main turn/tool-result path.
