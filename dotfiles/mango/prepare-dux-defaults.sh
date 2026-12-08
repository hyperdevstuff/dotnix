export HOME="$TMPDIR/home" TERMINAL=kitty
mkdir -p "$HOME" "$out"
dms setup headless --compositor mango --no-systemd
cp "$HOME/.config/mango/dms/"{binds,colors}.conf "$out/"

substituteInPlace "$out/binds.conf" \
  --replace-fail 'bind=ALT,Tab,toggleoverview' 'bind=ALT,Tab,switcher,all_tag_next' \
  --replace-fail 'bind=SUPER,Tab,focusstack,next' 'bind=SUPER,Tab,toggleworkspaceoverview,all' \
  --replace-fail 'bind=SUPER+SHIFT,Tab,focusstack,prev' 'bind=SUPER+SHIFT,Tab,toggleworkspaceoverview,occupied' \
  --replace-fail 'bind=SUPER,i,minimized,' 'bind=SUPER,i,viewtoleft_have_client,0' \
  --replace-fail 'bind=SUPER,f,togglemaximizescreen,' 'bind=SUPER,f,togglefullscreen' \
  --replace-fail 'bind=SUPER+SHIFT,f,togglefullscreen,' 'bind=SUPER+SHIFT,f,togglemaximizescreen'

cat >> "$out/binds.conf" <<'EOF'

# LOQ shortcuts
bind=ALT+SHIFT,Tab,switcher,all_tag_prev
bind=SUPER,u,viewtoright_have_client,0
bind=SUPER+CTRL,r,reload_config
bind=SUPER+SHIFT,q,quit
EOF
