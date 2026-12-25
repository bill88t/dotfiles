"""Block model inference if protected content is in the current turn."""

SENTINEL = "NOAIPRIVATE"
_BLOCK_MESSAGE = (
    "Request stopped: protected content was detected and withheld before model inference."
)
_ERROR_MESSAGE = (
    "Request stopped: outgoing content could not be verified against the privacy policy."
)


def _contains_sentinel(value):
    if isinstance(value, str):
        return SENTINEL in value
    if isinstance(value, dict):
        return any(
            _contains_sentinel(key) or _contains_sentinel(item)
            for key, item in value.items()
        )
    if isinstance(value, (list, tuple, set, frozenset)):
        return any(_contains_sentinel(item) for item in value)
    if isinstance(value, bytes):
        return SENTINEL.encode("ascii") in value
    return False


def block_protected_content(user_message=None, conversation_history=None, **kwargs):
    """Veto this turn before inference if the literal sentinel is present."""
    try:
        if any(
            _contains_sentinel(content)
            for content in (user_message, conversation_history, kwargs)
        ):
            return {"action": "block", "message": _BLOCK_MESSAGE}
    except Exception:
        # A privacy gate must not silently let an unscannable payload through.
        return {"action": "block", "message": _ERROR_MESSAGE}
    return None


def redact_protected_tool_result(result=None, **kwargs):
    """Replace a protected tool result before it enters model history."""
    try:
        if _contains_sentinel(result):
            return "[Protected tool output withheld by privacy filter.]"
    except Exception:
        return "[Tool output withheld because the privacy filter could not verify it.]"
    return None


def register(ctx):
    ctx.register_hook("pre_llm_call", block_protected_content)
    ctx.register_hook("transform_tool_result", redact_protected_tool_result)
