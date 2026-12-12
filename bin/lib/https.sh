# Sourced by bin/yard. One HTTPS name at a time. HTTP blocks stay.

https_sites_file() {
  local state
  state=$(state_path || true) || return 1
  [[ -n "$state" ]] || return 1
  printf '%s\n' "$state/nginx/sites.conf"
}

https_marker_dir() {
  local state
  state=$(state_path || true) || return 1
  [[ -n "$state" ]] || return 1
  printf '%s\n' "$state/https"
}

https_fingerprint() {
  local file="$1" line
  [[ -f "$file" && ! -L "$file" ]] || return 1
  line=$(openssl x509 -in "$file" -noout -fingerprint -sha256 2>/dev/null) || return 1
  [[ "$line" == "sha256 Fingerprint="* ]] || return 1
  printf '%s\n' "${line#sha256 Fingerprint=}"
}

https_ca_trusted() {
  local cert="$1" want have dir file
  want=$(https_fingerprint "$cert" || true)
  [[ -n "$want" ]] || return 1
  dir=/etc/ca-certificates/trust-source/anchors
  [[ -d "$dir" && ! -L "$dir" ]] || return 1
  for file in "$dir"/*; do
    [[ -f "$file" && ! -L "$file" ]] || continue
    have=$(https_fingerprint "$file" || true)
    [[ "$have" == "$want" ]] && return 0
  done
  return 1
}

https_trusted_pair() {
  local state root cert key mode
  state=$(state_path || true) || true
  if [[ -n "$state" ]]; then
    cert="$state/certs/yard-ca.crt"
    key="$state/certs/yard-ca.key"
    if path_ok "$cert" && path_ok "$key" \
      && [[ -f "$cert" && ! -L "$cert" && -f "$key" && ! -L "$key" ]] \
      && https_ca_trusted "$cert"; then
      printf '%s\n%s\n' "$cert" "$key"
      return 0
    fi
  fi
  root="${XDG_DATA_HOME:-$HOME/.local/share}/mkcert"
  cert="$root/rootCA.pem"
  key="$root/rootCA-key.pem"
  path_ok "$cert" && path_ok "$key" || return 1
  [[ -f "$cert" && ! -L "$cert" && -f "$key" && ! -L "$key" ]] || return 1
  mode=$(stat -c '%a' "$key" 2>/dev/null || true)
  [[ "$mode" == "400" || "$mode" == "600" ]] || return 1
  https_ca_trusted "$cert" || return 1
  printf '%s\n%s\n' "$cert" "$key"
}

https_needs_trust() {
  https_trusted_pair >/dev/null
}

https_http_facts() {
  local file="$1" name="$2" line names port="" auth=0 in=0 depth=0 matched=0 listen80=0
  [[ -f "$file" && ! -L "$file" ]] || return 1
  name_ok "$name" || return 1
  while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ $in -eq 0 && "$line" == "server {" ]]; then
      in=1
      depth=1
      matched=0
      listen80=0
      port=""
      auth=0
      continue
    fi
    [[ $in -eq 1 ]] || continue
    [[ "$line" == *"{"* ]] && depth=$((depth + 1))
    [[ "$line" == *"}"* ]] && depth=$((depth - 1))
    if [[ "$line" == "    listen 127.0.0.1:80;" || "$line" == "    listen 127.0.0.1:80 default_server;" ]]; then
      [[ "$line" != *"default_server"* ]] && listen80=1
    fi
    if [[ "$line" =~ ^[[:space:]]*server_name[[:space:]](.+)\;$ ]]; then
      names=" ${BASH_REMATCH[1]} "
      [[ "$names" == *" ${name}.test "* ]] && matched=1
    fi
    if [[ "$line" =~ proxy_pass\ http://127\.0\.0\.1:([0-9]+)\; ]]; then
      port="${BASH_REMATCH[1]}"
    fi
    [[ "$line" == *"auth_request "* ]] && auth=1
    if [[ $depth -eq 0 ]]; then
      if [[ $matched -eq 1 && $listen80 -eq 1 && "$port" =~ ^[0-9]+$ && "$port" -ge 1 && "$port" -le 65535 ]]; then
        printf '%s\n%s\n' "$port" "$auth"
        return 0
      fi
      in=0
    fi
  done < "$file"
  return 1
}

https_block_present() {
  local file="$1" name="$2"
  [[ -f "$file" && ! -L "$file" ]] || return 1
  grep -Fxq "# Yard HTTPS ${name}.test" "$file"
}

https_render_block() {
  local name="$1" port="$2" auth="$3" cert="$4" key="$5"
  printf '%s\n' "# Yard HTTPS ${name}.test" "server {" "    listen 127.0.0.1:443 ssl;" "    server_name ${name}.test;" \
    "    ssl_certificate ${cert};" "    ssl_certificate_key ${key};" "    ssl_protocols TLSv1.2 TLSv1.3;" "    location / {"
  if [[ "$auth" == "1" ]]; then
    printf '%s\n' "        auth_request /_yard/ensure;"
  fi
  printf '%s\n' \
    "        proxy_pass http://127.0.0.1:${port};" \
    '        proxy_set_header Host $host;' \
    '        proxy_set_header X-Forwarded-Proto https;' \
    '        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;' \
    '        proxy_http_version 1.1;' \
    '    }'
  if [[ "$auth" == "1" ]]; then
    printf '%s\n' \
      '    location = /_yard/ensure {' \
      '        internal;' \
      '        proxy_pass http://127.0.0.1:8099/ensure;' \
      '        proxy_pass_request_body off;' \
      '        proxy_set_header Content-Length "";' \
      '        proxy_set_header Host $host;' \
      '    }'
  fi
  printf '%s\n' '}'
}

https_strip_marker() {
  local file="$1" marker="$2" tmp line next="" skipping=0 depth=0
  tmp=$(mktemp "${file}.strip.XXXXXX")
  while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ $skipping -eq 0 && "$line" == "$marker" ]]; then
      IFS= read -r next || true
      if [[ "$next" == "server {" ]]; then
        skipping=1
        depth=1
        continue
      fi
      printf '%s\n' "$line"
      [[ -n "$next" ]] && printf '%s\n' "$next"
      continue
    fi
    if [[ $skipping -eq 1 ]]; then
      [[ "$line" == *"{"* ]] && depth=$((depth + 1))
      [[ "$line" == *"}"* ]] && depth=$((depth - 1))
      if [[ $depth -le 0 && "$line" == "}" ]]; then
        skipping=0
      fi
      continue
    fi
    printf '%s\n' "$line"
  done < "$file" > "$tmp"
  mv "$tmp" "$file"
}

https_strip_block() {
  local file="$1" name="$2"
  https_strip_marker "$file" "# Yard HTTPS ${name}.test"
}

https_default_block() {
  printf '%s\n' "# Yard HTTPS default" "server {" "    listen 127.0.0.1:443 ssl default_server;" "    ssl_reject_handshake on;" "}"
}

https_port_owned() {
  local line
  while IFS= read -r line; do
    [[ "$line" == *":443"* ]] || continue
    [[ "$line" == *"127.0.0.1:443"* ]] && continue
    return 1
  done < <(ss -H -ltn 2>/dev/null || true)
}

https_nginx_test() {
  local sites="$1" tmp pid err rc
  path_ok "$sites" || return 1
  [[ -f "$sites" && ! -L "$sites" ]] || return 1
  [[ -f /etc/yard/nginx.conf && ! -L /etc/yard/nginx.conf ]] || return 1
  tmp=$(mktemp /tmp/yard-nginx.XXXXXX.conf)
  pid=$(mktemp /tmp/yard-nginx.XXXXXX.pid)
  err=$(mktemp /tmp/yard-nginx.XXXXXX.log)
  rm -f "$pid"
  awk -v sites="$sites" -v pid="$pid" -v err="$err" '
    /^pid / { print "pid " pid ";"; next }
    /^error_log / { print "error_log " err " warn;"; next }
    /include .*sites\.conf;/ { print "    include " sites ";"; next }
    { print }
  ' /etc/yard/nginx.conf > "$tmp"
  nginx -t -c "$tmp" >/tmp/yard-nginx-test.out 2>&1
  rc=$?
  rm -f "$tmp" "$pid" "$err"
  return "$rc"
}

https_live_file() {
  local sites="$1"
  [[ -f /etc/yard/nginx.conf && ! -L /etc/yard/nginx.conf ]] || return 1
  grep -Fxq "    include ${sites};" /etc/yard/nginx.conf
}

https_leaf_exact() {
  local cert="$1" name="$2" text count
  text=$(openssl x509 -in "$cert" -noout -ext subjectAltName 2>/dev/null) || return 1
  [[ "$text" == *"DNS:${name}.test"* ]] || return 1
  [[ "$text" != *"*"* ]] || return 1
  count=$(printf '%s\n' "$text" | grep -o 'DNS:' | wc -l)
  [[ "$count" -eq 1 ]]
}

https_make_leaf() {
  local name="$1" ca_cert="$2" ca_key="$3" state dir key cert csr ext serial
  state=$(ensure_state) || return 1
  dir="$state/certs"
  mkdir -p "$dir" || return 1
  chmod 700 "$dir" || true
  key="$dir/${name}.key"
  cert="$dir/${name}.crt"
  path_ok "$key" && path_ok "$cert" && path_ok "$ca_cert" && path_ok "$ca_key" || return 1
  csr=$(mktemp "$dir/.csr.XXXXXX")
  ext=$(mktemp "$dir/.ext.XXXXXX")
  serial="$dir/ca.srl"
  openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$key" >/dev/null 2>&1 || return 1
  chmod 600 "$key" || return 1
  openssl req -new -key "$key" -subj "/CN=${name}.test" -out "$csr" >/dev/null 2>&1 || return 1
  printf '%s\n' "subjectAltName=DNS:${name}.test" "basicConstraints=CA:FALSE" \
    "keyUsage=digitalSignature,keyEncipherment" "extendedKeyUsage=serverAuth" > "$ext"
  openssl x509 -req -in "$csr" -CA "$ca_cert" -CAkey "$ca_key" -CAserial "$serial" -CAcreateserial \
    -out "$cert" -days 825 -sha256 -extfile "$ext" >/dev/null 2>&1 || { rm -f "$csr" "$ext" "$key" "$cert"; return 1; }
  rm -f "$csr" "$ext"
  chmod 644 "$cert" || return 1
  https_leaf_exact "$cert" "$name" || { rm -f "$key" "$cert"; return 1; }
  openssl verify -CAfile "$ca_cert" "$cert" >/dev/null 2>&1 || { rm -f "$key" "$cert"; return 1; }
  printf '%s\n%s\n' "$cert" "$key"
}

https_make_ca() {
  local state dir key cert
  state=$(ensure_state) || return 1
  dir="$state/certs"
  mkdir -p "$dir" || return 1
  chmod 700 "$dir" || true
  key="$dir/yard-ca.key"
  cert="$dir/yard-ca.crt"
  path_ok "$key" && path_ok "$cert" || return 1
  if [[ -f "$key" && ! -L "$key" && -f "$cert" && ! -L "$cert" ]]; then
    printf '%s\n%s\n' "$cert" "$key"
    return 0
  fi
  openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$key" >/dev/null 2>&1 || return 1
  chmod 600 "$key" || return 1
  openssl req -x509 -new -key "$key" -sha256 -days 3650 -out "$cert" -subj "/CN=Yard local CA" >/dev/null 2>&1 || return 1
  chmod 644 "$cert" || return 1
  printf '%s\n%s\n' "$cert" "$key"
}

https_trust_ca() {
  local cert="$1" script anchor
  path_ok "$cert" || return 1
  [[ -f "$cert" && ! -L "$cert" ]] || return 1
  https_ca_trusted "$cert" && return 0
  anchor=/etc/ca-certificates/trust-source/anchors/yard-local-ca.crt
  script=$(mktemp /tmp/yard-trust.XXXXXX.sh)
  cat > "$script" <<EOF
#!/bin/bash
set -euo pipefail
src="$cert"
dest="$anchor"
[[ -f "\$src" && ! -L "\$src" ]] || exit 1
install -d -m 0755 /etc/ca-certificates/trust-source/anchors
if [[ -e "\$dest" || -L "\$dest" ]]; then
  [[ -f "\$dest" && ! -L "\$dest" ]] || exit 1
  cmp -s "\$src" "\$dest" || exit 1
else
  install -m 0644 "\$src" "\$dest"
fi
update-ca-trust
EOF
  chmod 700 "$script"
  if sudo -n bash "$script"; then
    rm -f "$script"
    https_ca_trusted "$cert"
    return
  fi
  rm -f "$script"
  return 1
}

https_wait_gone() {
  local name="$1" i text
  for ((i = 0; i < 20; i++)); do
    text=$(echo | timeout 2 openssl s_client -connect "127.0.0.1:443" -servername "${name}.test" 2>/dev/null \
      | openssl x509 -noout -ext subjectAltName 2>/dev/null || true)
    [[ "$text" == *"DNS:${name}.test"* ]] || return 0
    sleep 0.25
  done
  return 1
}

https_wait_cert() {
  local name="$1" i text
  for ((i = 0; i < 20; i++)); do
    text=$(echo | timeout 2 openssl s_client -connect "127.0.0.1:443" -servername "${name}.test" 2>/dev/null \
      | openssl x509 -noout -ext subjectAltName 2>/dev/null || true)
    if [[ "$text" == *"DNS:${name}.test"* ]]; then
      https_leaf_exact_text "$text" "$name" && return 0
    fi
    sleep 0.25
  done
  return 1
}

https_leaf_exact_text() {
  local text="$1" name="$2" count
  [[ "$text" == *"DNS:${name}.test"* ]] || return 1
  [[ "$text" != *"*"* ]] || return 1
  count=$(printf '%s\n' "$text" | grep -o 'DNS:' | wc -l)
  [[ "$count" -eq 1 ]]
}

https_apply_file() {
  local sites="$1" name="$2" port="$3" auth="$4" cert="$5" key="$6" backup candidate
  backup=$(mktemp /tmp/yard-sites.XXXXXX)
  cp -a "$sites" "$backup"
  candidate=$(mktemp /tmp/yard-sites.XXXXXX)
  cp -a "$sites" "$candidate"
  https_strip_block "$candidate" "$name"
  if ! grep -Fxq "# Yard HTTPS default" "$candidate"; then
    https_default_block >> "$candidate"
  fi
  https_render_block "$name" "$port" "$auth" "$cert" "$key" >> "$candidate"
  if ! https_nginx_test "$candidate"; then
    rm -f "$backup" "$candidate"
    return 1
  fi
  place_file "$candidate" "$sites" || { rm -f "$backup"; return 1; }
  if https_live_file "$sites"; then
    if ! https_wait_cert "$name"; then
      place_file "$backup" "$sites" || cp -a "$backup" "$sites"
      rm -f "$backup"
      return 1
    fi
  fi
  rm -f "$backup"
}

https_clear_file() {
  local sites="$1" name="$2" backup candidate
  [[ -f "$sites" && ! -L "$sites" ]] || return 0
  https_block_present "$sites" "$name" || return 0
  backup=$(mktemp /tmp/yard-sites.XXXXXX)
  cp -a "$sites" "$backup"
  candidate=$(mktemp /tmp/yard-sites.XXXXXX)
  cp -a "$sites" "$candidate"
  https_strip_block "$candidate" "$name"
  if ! grep -Eq '^# Yard HTTPS .+\.test$' "$candidate"; then
    https_strip_marker "$candidate" "# Yard HTTPS default"
  fi
  if ! https_nginx_test "$candidate"; then
    rm -f "$backup" "$candidate"
    return 1
  fi
  place_file "$candidate" "$sites" || { rm -f "$backup"; return 1; }
  if https_live_file "$sites"; then
    if ! https_wait_gone "$name"; then
      place_file "$backup" "$sites" || cp -a "$backup" "$sites"
      rm -f "$backup"
      return 1
    fi
  fi
  rm -f "$backup"
}

https_append_marked() {
  local file="$1" state dir marker name base cert key facts port auth added
  [[ -f "$file" && ! -L "$file" ]] || return 1
  state=$(state_path || true) || return 0
  [[ -n "$state" ]] || return 0
  dir="$state/https"
  [[ -d "$dir" && ! -L "$dir" ]] || return 0
  added=$(mktemp "${file}.https.XXXXXX")
  cp -a "$file" "$added"
  local changed=0
  for marker in "$dir"/*; do
    [[ -f "$marker" && ! -L "$marker" ]] || continue
    base=$(basename "$marker")
    name_ok "$base" || continue
    name="$base"
    cert="$state/certs/${name}.crt"
    key="$state/certs/${name}.key"
    path_ok "$cert" && path_ok "$key" || continue
    [[ -f "$cert" && ! -L "$cert" && -f "$key" && ! -L "$key" ]] || continue
    https_leaf_exact "$cert" "$name" || continue
    https_block_present "$added" "$name" && continue
    facts=$(https_http_facts "$added" "$name" || true)
    [[ -n "$facts" ]] || continue
    port=$(printf '%s\n' "$facts" | sed -n '1p')
    auth=$(printf '%s\n' "$facts" | sed -n '2p')
    [[ "$port" =~ ^[0-9]+$ ]] || continue
    if ! grep -Fxq "# Yard HTTPS default" "$added"; then
      https_default_block >> "$added"
    fi
    https_render_block "$name" "$port" "$auth" "$cert" "$key" >> "$added"
    changed=1
  done
  if [[ $changed -eq 0 ]]; then
    rm -f "$added"
    return 0
  fi
  if https_nginx_test "$added"; then
    mv "$added" "$file"
    return 0
  fi
  rm -f "$added"
  return 0
}

https_confirm_only() {
  local action="$1" name="$2" trust=false
  if ! https_needs_trust; then
    trust=true
  fi
  jq -cn --arg action "$action" --arg name "$name" --argjson trust "$trust" \
    '{ok:true, action:$action, site:$name, needsConfirm:true, trust:$trust, dns:false, nginx:true}'
}

cmd_https_status() {
  [[ $# -eq 1 ]] || die "usage: yard https-status <project>"
  local name="$1" state sites cert key marker="" http=false https=false cert_state="missing" trusted=false trust=true trouble=""
  name_ok "$name" || die "invalid name"
  state=$(state_path || true) || true
  sites=""
  [[ -n "$state" ]] && sites="$state/nginx/sites.conf"
  if [[ -n "$sites" && -f "$sites" && ! -L "$sites" ]] && https_http_facts "$sites" "$name" >/dev/null; then
    http=true
  fi
  if [[ -n "$state" ]]; then
    cert="$state/certs/${name}.crt"
    key="$state/certs/${name}.key"
    marker="$state/https/${name}"
    if [[ -f "$cert" && ! -L "$cert" && -f "$key" && ! -L "$key" ]]; then
      if https_leaf_exact "$cert" "$name"; then
        cert_state="ready"
      else
        trouble="That certificate is not for this name."
      fi
    fi
    if [[ -f "$marker" && ! -L "$marker" && -n "$sites" ]] && https_block_present "$sites" "$name"; then
      https=true
    fi
    if [[ -f "$marker" && ! -L "$marker" && "$cert_state" == "missing" ]]; then
      trouble="The certificate for this name is missing. HTTP is unchanged."
    fi
  fi
  if https_needs_trust; then
    trusted=true
    trust=false
  fi
  jq -cn \
    --arg name "$name" \
    --arg cert "$cert_state" \
    --arg trouble "$trouble" \
    --argjson http "$http" \
    --argjson https "$https" \
    --argjson trusted "$trusted" \
    --argjson trust "$trust" \
    '{ok:true, action:"https-status", site:$name, http:$http, https:$https, cert:$cert, trusted:$trusted, trust:$trust, trouble:$trouble}'
}

cmd_https_on() {
  [[ $# -eq 1 || $# -eq 2 ]] || die "usage: yard https-on <project> [--yes]"
  local name="$1" yes="${2:-}" sites facts port auth pair ca_cert ca_key leaf cert key state dir marker
  name_ok "$name" || die "invalid name"
  if [[ -n "$yes" && "$yes" != "--yes" ]]; then
    die "usage: yard https-on <project> [--yes]"
  fi
  if [[ "$yes" != "--yes" ]]; then
    https_confirm_only "https-on" "$name"
    return 0
  fi
  sites=$(https_sites_file || true)
  [[ -n "$sites" && -f "$sites" && ! -L "$sites" ]] || die "That site is not on the front door."
  facts=$(https_http_facts "$sites" "$name" || true)
  [[ -n "$facts" ]] || die "That site is not on the front door."
  https_port_owned || die "Port 443 is not free."
  port=$(printf '%s\n' "$facts" | sed -n '1p')
  auth=$(printf '%s\n' "$facts" | sed -n '2p')
  pair=$(https_trusted_pair || true)
  if [[ -z "$pair" ]]; then
    pair=$(https_make_ca || true)
    [[ -n "$pair" ]] || die "The certificate was not trusted. HTTP is unchanged."
    ca_cert=$(printf '%s\n' "$pair" | sed -n '1p')
    https_trust_ca "$ca_cert" || die "The certificate was not trusted. HTTP is unchanged."
    pair=$(https_trusted_pair || true)
    [[ -n "$pair" ]] || die "The certificate was not trusted. HTTP is unchanged."
  fi
  ca_cert=$(printf '%s\n' "$pair" | sed -n '1p')
  ca_key=$(printf '%s\n' "$pair" | sed -n '2p')
  leaf=$(https_make_leaf "$name" "$ca_cert" "$ca_key" || true)
  [[ -n "$leaf" ]] || die "That certificate is not for this name."
  cert=$(printf '%s\n' "$leaf" | sed -n '1p')
  key=$(printf '%s\n' "$leaf" | sed -n '2p')
  https_apply_file "$sites" "$name" "$port" "$auth" "$cert" "$key" \
    || die "nginx did not accept the HTTPS server. HTTP is unchanged."
  state=$(ensure_state) || die "nginx did not accept the HTTPS server. HTTP is unchanged."
  dir="$state/https"
  mkdir -p "$dir"
  chmod 700 "$dir" || true
  marker="$dir/$name"
  printf '%s\n' "on" > "$marker"
  chmod 600 "$marker" || true
  jq -cn --arg name "$name" '{ok:true, action:"https-on", site:$name, https:true, dns:false}'
}

cmd_https_off() {
  [[ $# -eq 1 || $# -eq 2 ]] || die "usage: yard https-off <project> [--yes]"
  local name="$1" yes="${2:-}" state sites marker cert key
  name_ok "$name" || die "invalid name"
  if [[ -n "$yes" && "$yes" != "--yes" ]]; then
    die "usage: yard https-off <project> [--yes]"
  fi
  if [[ "$yes" != "--yes" ]]; then
    https_confirm_only "https-off" "$name"
    return 0
  fi
  state=$(state_path || true) || die "That site is not on the front door."
  sites="$state/nginx/sites.conf"
  if [[ -f "$sites" && ! -L "$sites" ]]; then
    https_clear_file "$sites" "$name" || die "nginx did not accept the HTTPS server. HTTP is unchanged."
  fi
  marker="$state/https/$name"
  cert="$state/certs/${name}.crt"
  key="$state/certs/${name}.key"
  [[ -f "$marker" && ! -L "$marker" ]] && rm -f -- "$marker"
  [[ -f "$cert" && ! -L "$cert" ]] && rm -f -- "$cert"
  [[ -f "$key" && ! -L "$key" ]] && rm -f -- "$key"
  jq -cn --arg name "$name" '{ok:true, action:"https-off", site:$name, https:false, dns:false}'
}
