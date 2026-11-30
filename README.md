# 🛠️ Johan's Workstation (Dotfiles)

> **Reproducible Linux (Ubuntu Native), WSL & AI Agents Setup.**  
> Configuración integral como código (*Infrastructure-as-Code*) para terminal, multiplexores, scripts de productividad y orquestación unificada de agentes de IA.

---

## 📌 Aspectos Destacados

* **🤖 Orquestación de Agentes de IA:** Reglas operativas optimizadas en tokens (~250 tokens), catálogo de skills bajo demanda y servidores MCP globales compartidos entre **Gemini CLI (`agy`)**, **Claude Code** y **OpenCode**.
* **⚡ Ecosistema de Terminal Moderno:** **Alacritty** (acelerado por GPU) + **Zellij** (multiplexor Rust) configurados para máxima velocidad.
* **🐧 Híbrido Ubuntu & WSL:** Detección automática del entorno; aprovisiona herramientas de escritorio en Linux nativo y omite dependencias gráficas en WSL.
* **🔒 Seguridad por Diseño:** Manejo estricto de secretos mediante el patrón `~/.zshrc.local` (ignorado en Git).
* **🎯 Scripts de Productividad:** Búsqueda instantánea de sesiones de IA (`find-session` en Gemini, Claude y OpenCode), control de foco con `wmctrl`, y herramientas CLI modernas (`rg`, `fd`, `jq`, `sd`).

---

## 📂 Arquitectura del Repositorio

```text
dotfiles/
├── Makefile                    # 🎯 Orquestador maestro (make, make work, make personal, make doctor)
├── install.sh                  # Instalador idempotente y detector de SO (--tools: apt + Homebrew)
├── Brewfile                    # Herramientas CLI vía Homebrew (rg, sd, lazygit, lazydocker, zellij)
├── .gitignore                  # Protección contra secretos, dist/ y temporales
├── docs/                       # 📚 Arquitectura, especificaciones y plan maestro (ver docs/INDEX.md)
│   ├── INDEX.md                # Mapa general de especificaciones de Allostasis y Dotfiles
│   └── PLAN_MAESTRO_REFACTORING_Y_OSS.md # Plan de implementación en 5 fases
│
├── agents/                     # 🤖 Orquestación unificada de Agentes de IA
│   ├── AGENTS.md               # Catálogo maestro y gobernanza de agentes
│   ├── rules/                  # Reglas de comportamiento inyectadas por turno
│   │   ├── src/                # Fuentes modulares (core.md, work.md, personal.md)
│   │   └── dist/               # Artefacto activo compilado (active-rules.md, readonly)
│   ├── skills/                 # Procedimientos y runbooks bajo demanda
│   │   ├── common/             # Skills universales (find-session, dotfiles-sync)
│   │   ├── desktop-linux/      # Skills exclusivas GNOME/X11 (wmctrl-focus)
│   │   └── work/               # Skills de trabajo empresarial (alo: tickets y worktrees)
│   └── mcp/                    # Servidores Model Context Protocol (MCP)
│       ├── gemini_mcp.json     # Integración global para Gemini CLI (agy)
│       └── opencode.json       # Configuración global y MCP para OpenCode
│
├── terminal/                   # 🖥️ Configuración de emuladores y multiplexores
│   ├── alacritty/              # Configuración modular (fuentes, temas, atajos)
│   └── zellij/                 # Layouts y keybindings de Zellij
│
├── shell/                      # 🐚 Entorno de línea de comandos
│   ├── .zshrc                  # Configuración optimizada de Zsh (carga tema xxf)
│   ├── .zshrc.local.example    # Plantilla para secretos y variables de Plane
│   └── themes/                 # Temas personalizados de Oh My Zsh
│       └── xxf.zsh-theme       # Tema propio modificado (branch status, host, etc.)
│
└── bin/                        # 🚀 Utilidades y automatizaciones
    ├── common/                 # Scripts universales (WSL + Ubuntu): find-session, dotfiles-doctor
    ├── desktop-linux/          # Scripts específicos de GNOME/X11: focus-alacritty, clip-copy, etc.
    ├── wsl/                    # Scripts exclusivos de WSL: shot (capturas vía Windows), clip-copy (portapapeles)
    └── work/                   # Scripts y binarios de trabajo (perfil work)
```

---

## 👥 Perfiles Multi-Cuenta de Agentes (`claude-new` y `agy-new`)

El entorno incluye gestión ergonómica de identidades y rotación de cuentas en Zsh ([`shell/.agent-profiles.zsh`](shell/.agent-profiles.zsh)):

* **`claude-new <nombre>` (Pool de Cuotas Claude Code):**
  - **Uso:** Crea un perfil en `~/.claude-<nombre>` invocable como `claude-<nombre>`.
  - **Modelo:** Rotación de cuotas. **Aísla exclusivamente las credenciales de login** (`.credentials.json` y `.claude.json`) y **comparte todo el contexto de trabajo**: sesiones activas por proyecto (`projects/`), historial (`history.jsonl`), memoria (`session-env/`), `CLAUDE.md`, `settings.json`, `skills` y `plugins`. Si agotas el límite de 5 horas en una cuenta, abres `claude-<nombre>` en el mismo repo y continúas la conversación en el mismo punto exacto.
* **`agy-new <nombre>` (Pool de Cuotas Antigravity / Gemini CLI):**
  - **Uso:** Crea un perfil en `~/.agy-<nombre>` invocable como `agy-<nombre>`.
  - **Compatibilidad:** Linux Nativo (Ubuntu, Arch, Fedora) y WSL. *(En macOS no aplica debido a que el CLI interactúa directamente con Apple Keychain mediante el Security Framework).*
  - **Modelo:** Rotación de cuotas. **Aísla exclusivamente las credenciales OAuth** (neutralizando la conexión D-Bus al Keyring global de GNOME para forzar almacenamiento por archivo local en el perfil) y el ámbito XDG (`~/.config/antigravity`), disponiendo de un script puente `xdg-open` para abrir la autenticación en el navegador activo (Zen, Chrome, Firefox o Windows en WSL) sin colisión de procesos.
  - **Contexto compartido:** Comparte deliberadamente todo el trabajo: historial (`history.jsonl`), conversaciones (`conversations/`), base de datos SQLite (`conversation_summaries.db`), artefactos (`brain/`), reglas (`GEMINI.md`) y extensiones/mcp.
  - **Nota de concurrencia:** El pool está diseñado para rotación sucesiva de cuentas o sesiones independientes concurrentes; dos terminales no deben ejecutar `/resume <ID>` sobre el mismo ID de conversación simultáneamente para evitar carreras de escritura en disco.

---

## 🚀 Instalación Rápida

En cualquier máquina nueva con Ubuntu o WSL (puedes clonarlo en `~/Code/dotfiles`, `~/.dotfiles` o la ruta que prefieras; el instalador y las herramientas son 100% agnósticos):

```bash
git clone https://github.com/johantv/dotfiles.git ~/Code/dotfiles
cd ~/Code/dotfiles
./install.sh --tools   # primera vez: instala zsh, oh-my-zsh, bun, openssh-client, jq, Homebrew y el Brewfile (pide sudo)
./install.sh           # siguientes veces: solo enlaza y avisa de lo que falte
```

El script `install.sh`:
1. Crea enlaces simbólicos (*symlinks*) limpios a tu `$HOME`.
2. Respalda automáticamente cualquier configuración preexistente con sufijo `.bak`.
3. Detecta si estás en WSL o Ubuntu nativo para enlazar solo lo que corresponde.
4. Con `--tools` (opt-in, idempotente) instala lo que falte: paquetes apt base (`zsh`, `openssh-client`, `gh`, `tree`, `btop`, `jq`, `fd-find`, `bat`…), `zsh` como shell de login, oh-my-zsh con el plugin `zsh-autosuggestions`, `bun`, Homebrew y el `Brewfile`. Sin el flag no usa `sudo` y solo avisa.

SSH **no** se versiona (hosts y llaves van a mano). `dotfiles-doctor` te dice qué falta y el comando exacto.

---

## 🔒 Variables y Secretos Locales

Para añadir API keys, tokens o alias privados sin subirlos a GitHub:

```bash
cp shell/.zshrc.local.example ~/.zshrc.local
# Edita ~/.zshrc.local con tus tokens privados
```
El archivo `~/.zshrc.local` se cargará automáticamente al iniciar tu shell y está excluido de Git.

---

## 📜 Licencia

MIT © [Johan](https://github.com/johantv)
