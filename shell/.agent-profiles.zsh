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
#    - AÍSLA: Únicamente el token OAuth de Google (antigravity-oauth-token).
#    - COMPARTE: Todo el historial, conversaciones, SQLite DB y artefactos brain/ para
#                poder reanudar sesiones sin interrupciones entre cuentas.
#    - Cada perfil expone `agy-<nombre>`; `agy-new <nombre>` crea uno nuevo.

# Se comparte desde ~/.claude (enlaces); solo se aíslan credenciales y telemetría de usuario.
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
)

_claude_profile_define() {
  local dir=~/.claude-$1
  [[ $1 == work ]] && dir=~/.claude
  eval "claude-$1() { CLAUDE_CONFIG_DIR=${(q)dir} claude \"\$@\" }"
}

claude-new() {
  [[ $1 =~ '^[a-z0-9-]+$' && $1 != work ]] || { echo "uso: claude-new <nombre> (a-z, 0-9, -)"; return 1 }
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

# Perfiles de agy (Antigravity CLI). agy no tiene variable de config propia, así que
# cada perfil es un HOME falso en ~/.agy-<nombre> enfocado en rotación/pool de cuotas:
# - AÍSLA: Únicamente el token OAuth de Google (antigravity-oauth-token).
# - COMPARTE: Todo el historial, conversaciones, SQLite DB y artefactos brain/ para
#             poder reanudar sesiones sin interrupciones entre cuentas.
# `agy-new <nombre>` crea uno; el perfil por defecto sigue siendo `agy`.
# Se comparte desde el HOME real (enlaces) todo salvo .gemini, y de .gemini solo la config.
_AGY_SHARED_GEMINI=(GEMINI.md bin config)
_AGY_SHARED_CLI=(settings.json mcp plugin_data conversations brain annotations history.jsonl conversation_summaries.db jetbox_summaries_proto.pb)

_agy_profile_define() {
  local dir=~/.agy-$1
  eval "agy-$1() { HOME=${(q)dir} agy \"\$@\" }"
}

agy-new() {
  [[ $1 =~ '^[a-z0-9-]+$' ]] || { echo "uso: agy-new <nombre> (a-z, 0-9, -)"; return 1 }
  local dir=~/.agy-$1 f
  [[ -e $dir ]] && { echo "ya existe: $dir"; return 1 }
  mkdir -p $dir/.gemini/antigravity-cli
  # ponytail: snapshot al crear; entradas nuevas en ~ no aparecen, re-enlazar a mano si hace falta
  for f in ~/*(DN); do
    [[ ${f:t} == (.gemini|.agy-*) ]] && continue
    ln -s $f $dir/${f:t}
  done
  for f in $_AGY_SHARED_GEMINI; do
    [[ -e ~/.gemini/$f ]] && ln -s ~/.gemini/$f $dir/.gemini/$f
  done
  for f in $_AGY_SHARED_CLI; do
    [[ -e ~/.gemini/antigravity-cli/$f ]] && ln -s ~/.gemini/antigravity-cli/$f $dir/.gemini/antigravity-cli/$f
  done
  _agy_profile_define $1
  echo "listo: agy-$1 (primera vez: iniciar sesión dentro de agy)"
}

for _d in ~/.agy-*(/N); do _agy_profile_define ${_d:t:s/.agy-/}; done
unset _d
