"""Profile-local browser overrides. No changes to the underlying vault store."""


def _unavailable():
    return False


def _disabled(*args, **kwargs):
    return '{"error":"Browser vault disabled for this profile."}'


def _without_vault(schema):
    note = "; see the vault note below if present, otherwise stop and ask the user."
    return {**schema, "description": schema["description"].replace(note, ".")}


def register(ctx):
    from tools.registry import registry
    from tools import browser_use_cli, browser_vault_tool  # ensure built-ins are registered

    scope = ctx._manager.scope_key
    browser = registry.get_entry("browser_exec", scope=scope)
    vault = registry.get_entry("browser_vault", scope=scope)
    if browser is None or vault is None:
        raise RuntimeError("Hermes browser registrations changed; review no-browser-vault")

    # Exclude the vault before dynamic schema rewriting and deferred tool discovery.
    # Refuse stale direct calls too, without ever invoking the vault handler.
    ctx.register_tool(name=vault.name, toolset=vault.toolset, schema=vault.schema,
                      handler=_disabled, check_fn=_unavailable, override=True)

    def dynamic_schema():
        overrides = browser.dynamic_schema_overrides()
        return _without_vault(overrides) if 'description' in overrides else overrides

    # Let Hermes track the override for unloading. Its plugin API doesn't forward
    # the dynamic schema callback or the conditional 'local' argument metadata.
    ctx.register_tool(name=browser.name, toolset=browser.toolset,
                      schema=_without_vault(browser.schema), handler=browser.handler,
                      check_fn=browser.check_fn, emoji=browser.emoji, override=True)
    entry = registry.get_entry(browser.name, scope=scope)
    if entry is browser or entry is None:
        raise RuntimeError("Hermes did not install the browser_exec override")
    entry.compat_args = browser.compat_args
    if browser.dynamic_schema_overrides is not None:
        entry.dynamic_schema_overrides = dynamic_schema
