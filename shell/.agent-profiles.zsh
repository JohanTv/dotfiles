# Perfiles de Agentes de IA (Claude Code y Antigravity CLI / agy).
#
# Tanto Claude Code como Antigravity CLI operan bajo el modelo de
# POOL DE CUOTAS / ROTACIÓN TRANSPARENTE:
#
# 1. Claude Code: `work` vive en ~/.claude; perfiles alternos en ~/.claude-<nombre>.
#    - AÍSLA: Únicamente las credenciales de login (.credentials.json) y estado de cuenta (.claude.json).
#    - COMPARTE: Todo el contexto de trabajo: sesiones activas por proyecto (projects/),
#                historial global (history.jsonl), snapshots de shell, memoria,
#                CLAUDE.md, settings.json, keybindings.json, skills y plugins.
#    - Permite saltar de cuenta con `claude-<nombre>` y reanudar exactamente la misma
#      conversación en cualquier repositorio cuando se agotan los límites de 5h.
#    - Cada perfil expone `claude-<nombre>`; `claude-new <nombre>` crea uno nuevo.
#
# 2. Antigravity CLI (agy): cada perfil es un HOME falso en ~/.agy-<nombre> enfocado en rotación/pool de cuotas:
#    - AÍSLA: Credenciales OAuth forzando almacenamiento local por archivo en disco
#             (neutralizando el acceso a GNOME Keyring vía D-Bus) y el ámbito XDG
#             ~/.config/antigravity (plugin-secrets, scopes).
#    - COMPARTE: Todo el historial (history.jsonl), conversaciones (conversations/),
#                base de datos SQLite (conversation_summaries.db) y artefactos (brain/)
#                para reanudar sesiones sin interrupciones entre cuentas.
#    - PUENTE: Dispone de un script puente en bin/xdg-open que restaura D-Bus y HOME
#              para que el navegador del sistema (Zen Browser, Chrome, Firefox o Windows
#              vía WSL) abra la pestaña de login en la sesión activa sin bloqueos.
#    - NOTA DE PLATAFORMA: Este aislamiento opera en Linux nativo (Ubuntu/Arch/Fedora)
#      y WSL. En macOS, Antigravity CLI usa Apple Keychain nativo directamente.
#    - Cada perfil expone `agy-<nombre>`; `agy-new <nombre>` crea uno nuevo.

# ==============================================================================
# 1. CLAUDE CODE (claude)
# ==============================================================================

_CLAUDE_SHARED=(
  CLAUDE.md
  settings.json
  keybindings.json
  skills
  plugins
  projects
  sessions
  session-env
  history.jsonl
  file-history
  paste-cache
  cache
  shell-snapshots
  jobs
)

_claude_profile_define() {
  local dir=~/.claude-$1
  [[ $1 == work ]] && dir=~/.claude
  eval "claude-$1() { CLAUDE_CONFIG_DIR=${(q)dir} claude \"\$@\" }"
}

claude-new() {
  [[ $1 =~ '^[a-z0-9-]+$' && $1 != (work|new) ]] || { echo "uso: claude-new <nombre> (a-z, 0-9, -; reservado: work, new)"; return 1 }
  local dir=~/.claude-$1 f
  [[ -e $dir ]] && { echo "ya existe: $dir"; return 1 }
  mkdir -p $dir

  # Asegurar existencia de recursos compartidos en ~/.claude antes de enlazar
  mkdir -p ~/.claude/projects ~/.claude/sessions ~/.claude/session-env ~/.claude/file-history ~/.claude/paste-cache ~/.claude/cache ~/.claude/shell-snapshots
  [[ -f ~/.claude/history.jsonl ]] || touch ~/.claude/history.jsonl

  for f in $_CLAUDE_SHARED; do
    [[ -e ~/.claude/$f ]] && ln -s ~/.claude/$f $dir/$f
  done
  _claude_profile_define $1
  echo "listo: claude-$1 (pool de cuotas activo: ejecuta 'claude-$1 /login' para autenticar la cuenta)"
}

_claude_profile_define work
for _d in ~/.claude-*(/N); do _claude_profile_define ${_d:t:s/.claude-/}; done

# ==============================================================================
# 2. ANTIGRAVITY CLI (agy)
# ==============================================================================

_AGY_SHARED_GEMINI=(GEMINI.md bin config)
_AGY_SHARED_CLI_DIRS=(conversations brain annotations mcp plugin_data)
_AGY_SHARED_CLI_FILES=(history.jsonl conversation_summaries.db)

_agy_profile_define() {
  local dir=~/.agy-$1
  local bus_fallback=""
  [[ -S "/run/user/$(id -u)/bus" ]] && bus_fallback="unix:path=/run/user/$(id -u)/bus"

  # Sincronizar o actualizar el puente xdg-open en el perfil
  if [[ -d $dir ]]; then
    mkdir -p $dir/bin
    cat << 'EOF' > $dir/bin/xdg-open
#!/usr/bin/env bash
# Restauración selectiva de D-Bus para evitar cuelgues de conexión
if [[ -n "$REAL_DBUS_SESSION_BUS_ADDRESS" ]]; then
  export DBUS_SESSION_BUS_ADDRESS="$REAL_DBUS_SESSION_BUS_ADDRESS"
elif [[ -S "/run/user/$(id -u)/bus" ]]; then
  export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus"
else
  unset DBUS_SESSION_BUS_ADDRESS
fi

export HOME="${REAL_HOME:-$HOME}"
[[ -n "$REAL_PATH" ]] && export PATH="$REAL_PATH"

# 1. Buscar handler nativo xdg-open en PATH (excluyendo perfiles ~/.agy-*)
TARGET="$(type -ap xdg-open 2>/dev/null | grep -v "/\.agy-" | head -n 1)"
if [[ -n "$TARGET" && -x "$TARGET" ]]; then
  exec "$TARGET" "$@"
fi

# 2. Soporte WSL (apertura en host Windows)
if command -v wslview >/dev/null 2>&1; then
  exec wslview "$@"
fi
if [[ -x /mnt/c/Windows/System32/cmd.exe ]]; then
  exec /mnt/c/Windows/System32/cmd.exe /c start "" "$@"
fi

# 3. Soporte macOS
if command -v open >/dev/null 2>&1; then
  exec open "$@"
fi

# 4. Fallbacks comunes en distribuciones Linux
for candidate in /usr/bin/xdg-open /usr/local/bin/xdg-open /bin/xdg-open; do
  if [[ -x "$candidate" ]]; then
    exec "$candidate" "$@"
  fi
done

echo "xdg-open puente: no se encontró ningún navegador o handler de URLs en el sistema" >&2
exit 127
EOF
    chmod +x $dir/bin/xdg-open
  fi

  # Envoltorio de ejecución con aislamiento de Keyring
  eval "agy-$1() {
    local real_bus=\"\${DBUS_SESSION_BUS_ADDRESS:-$bus_fallback}\"
    REAL_HOME=\"\${REAL_HOME:-\$HOME}\" \
    REAL_PATH=\"\${REAL_PATH:-\$PATH}\" \
    REAL_DBUS_SESSION_BUS_ADDRESS=\"\$real_bus\" \
    DBUS_SESSION_BUS_ADDRESS=\"unix:path=/dev/null\" \
    HOME=${(q)dir} \
    PATH=\"${(q)dir}/bin:\$PATH\" \
    agy \"\$@\"
  }"
}

agy-new() {
  [[ $1 =~ '^[a-z0-9-]+$' && $1 != (new|shared|default) ]] || { echo "uso: agy-new <nombre> (a-z, 0-9, -; reservado: new, shared, default)"; return 1 }
  local dir=~/.agy-$1 f c d
  [[ -e $dir ]] && { echo "ya existe: $dir"; return 1 }

  # 1. Asegurar existencia de recursos compartidos en HOME real antes de enlazar
  mkdir -p ~/.gemini/antigravity-cli ~/.gemini/config ~/.config
  for d in $_AGY_SHARED_CLI_DIRS; do
    mkdir -p ~/.gemini/antigravity-cli/$d
  done
  for f in $_AGY_SHARED_CLI_FILES; do
    [[ -e ~/.gemini/antigravity-cli/$f ]] || touch ~/.gemini/antigravity-cli/$f
  done

  # 2. Crear directorios base del perfil
  mkdir -p $dir/.gemini/antigravity-cli $dir/.config

  # 3. Enlazar archivos de ~ excepto configuraciones protegidas y otros perfiles
  for f in ~/*(DN); do
    [[ ${f:t} == (.gemini|.agy-*|.claude-*|.config) ]] && continue
    ln -s $f $dir/${f:t}
  done

  # 4. Aislar .config: enlazar apps generales pero aislar el scope de antigravity
  for c in ~/.config/*(DN); do
    [[ ${c:t} == (antigravity|Antigravity*) ]] && continue
    ln -s $c $dir/.config/${c:t}
  done

  # 5. Compartir contexto de reglas de .gemini
  for f in $_AGY_SHARED_GEMINI; do
    [[ -e ~/.gemini/$f ]] && ln -s ~/.gemini/$f $dir/.gemini/$f
  done

  # 6. Compartir directorios (conversaciones, brain, mcp) y archivos de estado (historial, sqlite)
  for d in $_AGY_SHARED_CLI_DIRS; do
    ln -s ~/.gemini/antigravity-cli/$d $dir/.gemini/antigravity-cli/$d
  done
  for f in $_AGY_SHARED_CLI_FILES; do
    ln -s ~/.gemini/antigravity-cli/$f $dir/.gemini/antigravity-cli/$f
  done

  # 7. Copiar settings.json como baseline inicial desacoplado (evita destrucción de symlink por rename atómico)
  [[ -f ~/.gemini/antigravity-cli/settings.json ]] && cp ~/.gemini/antigravity-cli/settings.json $dir/.gemini/antigravity-cli/settings.json

  _agy_profile_define $1
  echo "listo: agy-$1 (ejecuta 'agy-$1' para autenticar la cuenta)"
}

for _d in ~/.agy-*(/N); do _agy_profile_define ${_d:t:s/.agy-/}; done
unset _d
