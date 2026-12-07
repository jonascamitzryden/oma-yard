# Sourced by bin/yard. pick helpers.

pick_title() {
  local title="${1:-}"
  title=${title//$'\r'/}
  title=${title//$'\n'/ }
  title=$(printf '%s' "$title" | tr -d '\000-\037<>&' || true)
  title=$(printf '%.80s' "$title")
  [[ -n "$title" ]] || title="Choose a folder"
  printf '%s' "$title"
}


pick_from_env() {
  local path="${YARD_PICK_RESULT}" real=""
  if [[ -z "$path" ]]; then
    jq -cn '{ok:true, cancelled:true}'
    return 0
  fi
  path_ok "$path" || die "invalid path"
  [[ -d "$path" && ! -L "$path" ]] || die "invalid path"
  real=$(realpath -e "$path" 2>/dev/null || true)
  [[ "$real" == "$path" ]] || die "invalid path"
  jq -cn --arg path "$path" '{ok:true, path:$path}'
}


die_pick() {
  local err="${1:-}"
  if [[ -n "$err" ]]; then
    die "the folder chooser did not open." "$err"
  fi
  die "the folder chooser did not open."
}


pick_portal() {
  local py="" out="" status=0 real="" title="$1" errfile="" err=""
  if [[ -n "${YARD_PICK_FAULT:-}" ]]; then
    die_pick "$(flatten_notice "$YARD_PICK_FAULT" 2000)"
  fi
  [[ -z "${YARD_FAKE_LOG:-}" ]] || die_pick
  py=$(command -v python3 || true)
  [[ -n "$py" && -x "$py" ]] || die_pick
  errfile=$(mktemp)
  set +e
  out=$("$py" - "$title" 2>"$errfile" <<'PY'
import os
import subprocess
import sys
import time
import urllib.parse

try:
    import gi
    gi.require_version("Gio", "2.0")
    from gi.repository import Gio, GLib
except Exception:
    sys.exit(1)

def local_file(uri):
    if not isinstance(uri, str) or not uri.startswith("file:"):
        return ""
    parsed = urllib.parse.urlparse(uri)
    if parsed.scheme != "file" or parsed.netloc not in ("", "localhost"):
        return ""
    path = urllib.parse.unquote(parsed.path)
    if "\x00" in path or "\n" in path or "\r" in path or not path.startswith("/"):
        return ""
    while path.endswith("/") and path != "/":
        path = path[:-1]
    return path

def portal_title():
    title = sys.argv[1] if len(sys.argv) > 1 else ""
    title = "".join(ch for ch in title if ch >= " " and ch not in "<>&")
    title = title[:80].strip()
    return title or "Choose a folder"

def chooser_is_open():
    try:
        clients = subprocess.check_output(["hyprctl", "clients", "-j"], text=True, timeout=2)
    except Exception:
        return False
    return "folio-chooser" in clients

def close_request(bus, handle):
    try:
        bus.call_sync(
            "org.freedesktop.portal.Desktop",
            handle,
            "org.freedesktop.portal.Request",
            "Close",
            None,
            None,
            Gio.DBusCallFlags.NONE,
            2000,
            None,
        )
    except Exception:
        pass

def main():
    probe = os.environ.get("YARD_PICK_PROBE") == "1"
    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    token = "yard%d" % os.getpid()
    pending = {"handle": "", "code": None, "uris": [], "early": None, "timed_out": False}
    loop = GLib.MainLoop()

    def on_response(connection, sender_name, object_path, interface_name, signal_name, parameters, user_data):
        try:
            code = int(parameters.get_child_value(0).unpack())
            data = parameters.get_child_value(1).unpack()
        except Exception:
            return
        uris = []
        if isinstance(data, dict):
            raw = data.get("uris") or []
            if isinstance(raw, (list, tuple)):
                uris = [item for item in raw if isinstance(item, str)]
        if pending["handle"] and object_path != pending["handle"]:
            return
        if not pending["handle"]:
            pending["early"] = (object_path, code, uris)
            return
        pending["code"] = code
        pending["uris"] = uris
        loop.quit()

    bus.signal_subscribe(
        None,
        "org.freedesktop.portal.Request",
        "Response",
        None,
        None,
        Gio.DBusSignalFlags.NONE,
        on_response,
        None,
    )
    reply = bus.call_sync(
        "org.freedesktop.portal.Desktop",
        "/org/freedesktop/portal/desktop",
        "org.freedesktop.portal.FileChooser",
        "OpenFile",
        GLib.Variant("(ssa{sv})", ("", portal_title(), {
            "handle_token": GLib.Variant("s", token),
            "directory": GLib.Variant("b", True),
            "modal": GLib.Variant("b", True),
        })),
        GLib.VariantType.new("(o)"),
        Gio.DBusCallFlags.NONE,
        10000,
        None,
    )
    handle = reply.unpack()[0]
    if not isinstance(handle, str) or not handle.startswith("/"):
        sys.exit(1)
    pending["handle"] = handle
    if probe:
        seen = False
        for _ in range(25):
            if chooser_is_open():
                seen = True
                break
            time.sleep(0.2)
        close_request(bus, handle)
        for _ in range(15):
            if not chooser_is_open():
                break
            time.sleep(0.2)
        else:
            sys.exit(1)
        if not seen:
            sys.exit(1)
        print("opened")
        return
    early = pending["early"]
    if early and early[0] == handle:
        pending["code"] = early[1]
        pending["uris"] = early[2]
    else:
        def on_timeout():
            pending["timed_out"] = True
            close_request(bus, handle)
            loop.quit()
            return False

        GLib.timeout_add_seconds(120, on_timeout)
        loop.run()
    if pending["timed_out"] or pending["code"] != 0:
        if pending["code"] == 1 and not pending["timed_out"]:
            print("cancelled")
            return
        sys.exit(1)
    for uri in pending["uris"]:
        path = local_file(uri)
        if path:
            print(path)
            return
    sys.exit(1)

if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        text = str(exc).replace("\n", " ")
        sys.stderr.write("%.200s\n" % text)
        sys.exit(1)
PY
)
  status=$?
  set -e
  err=$(flatten_notice "$(cat "$errfile" 2>/dev/null || true)" 2000)
  rm -f "$errfile"
  if [[ "${YARD_PICK_PROBE:-}" == "1" ]]; then
    [[ $status -eq 0 && "$out" == "opened" ]] || die_pick "$err"
    jq -cn '{ok:true, opened:true}'
    return 0
  fi
  if [[ $status -eq 0 && "$out" == "cancelled" ]]; then
    jq -cn '{ok:true, cancelled:true}'
    return 0
  fi
  [[ $status -eq 0 && -n "$out" && "$out" != *$'\n'* ]] || die_pick "$err"
  path_ok "$out" || die "invalid path"
  [[ -d "$out" && ! -L "$out" ]] || die "invalid path"
  real=$(realpath -e "$out" 2>/dev/null || true)
  [[ "$real" == "$out" ]] || die "invalid path"
  jq -cn --arg path "$out" '{ok:true, path:$path}'
}


cmd_pick() {
  [[ $# -le 1 ]] || die "usage: yard pick [title]"
  local title
  title=$(pick_title "${1:-}")
  if [[ -n "${YARD_PICK_RESULT+x}" ]]; then
    pick_from_env
    return 0
  fi
  pick_portal "$title"
}
