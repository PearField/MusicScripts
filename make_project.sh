#!/bin/bash
set -euo pipefail

# ---------------------------
# Settings & config locations
# ---------------------------
BASE_DIR="${BASE_DIR:-$HOME/Documents/Compositions}"
CONFIG_DIR="$HOME/.config/makeproject"
ENSEMBLES_FILE="$CONFIG_DIR/ensembles.conf"

# ---------------------------------
# Ensure config exists with defaults
# ---------------------------------
ensure_config() {
  mkdir -p "$CONFIG_DIR"
  if [ ! -f "$ENSEMBLES_FILE" ]; then
    cat > "$ENSEMBLES_FILE" <<'EOF'
# makeproject ensembles.conf
# One preset per line:
# preset_name = comma-separated instruments
# Examples:
piano_solo = piano
violin_solo = violin
string_duo = violin, cello
string_trio = violin, viola, cello
string_quartet = violin 1, violin 2, viola, cello
piano_trio = violin, cello, piano
piano_quartet = violin, viola, cello, piano
piano_quintet = violin 1, violin 2, viola, cello, piano
wind_quintet = flute, oboe, clarinet, bassoon, horn
satb_choir = soprano, alto, tenor, bass
ssa_choir = soprano 1, soprano 2, alto
ttbb_choir = tenor 1, tenor 2, bass 1, bass 2
string_orchestra = violin 1, violin 2, viola, cello, double bass
EOF
  fi
}

# -------------------
# Utility: trim spaces
# -------------------
trim() { awk '{$1=$1}1' <<< "$*"; }

# -----------------------------------------
# Read preset instruments from config by key
# -----------------------------------------
get_preset() {
  local key="$1"
  # Case-insensitive lookup: normalize spaces/underscores
  local norm_key="$(echo "$key" | tr '[:upper:]' '[:lower:]' | sed 's/[[:space:]]\+/_/g')"
  # Read file lines ignoring comments and blanks
  while IFS= read -r line; do
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    [[ -z "$(trim "$line")" ]] && continue
    # Split on '='
    local left="${line%%=*}"
    local right="${line#*=}"
    left="$(trim "$left")"
    right="$(trim "$right")"
    local left_norm="$(echo "$left" | tr '[:upper:]' '[:lower:]' | sed 's/[[:space:]]\+/_/g')"
    if [ "$left_norm" = "$norm_key" ]; then
      echo "$right"
      return 0
    fi
  done < "$ENSEMBLES_FILE"
  return 1
}

# -----------------------
# List all available keys
# -----------------------
list_presets() {
  echo "Available ensembles (from $ENSEMBLES_FILE):"
  awk -F'=' '
    /^[[:space:]]*#/ {next}
    NF>=1 {
      gsub(/^[[:space:]]+|[[:space:]]+$/,"",$1);
      if(length($1)>0) print " - " $1
    }' "$ENSEMBLES_FILE"
}

# ---------------------------------
# Interactive add-preset into config
# ---------------------------------
add_preset() {
  ensure_config
  echo "Add a new ensemble preset"
  read -rp "Preset name (e.g., modern_trio): " p_name
  [ -z "${p_name// }" ] && { echo "Aborted: empty name."; exit 1; }
  read -rp "Instruments (comma-separated, e.g., violin, clarinet, piano): " p_insts
  [ -z "${p_insts// }" ] && { echo "Aborted: empty instruments."; exit 1; }

  # Avoid duplicates: remove existing line if same normalized key exists
  local nkey="$(echo "$p_name" | tr '[:upper:]' '[:lower:]' | sed 's/[[:space:]]\+/_/g')"
  tmp="$(mktemp)"
  awk -v key="$nkey" -F'=' '
    BEGIN{IGNORECASE=1}
    {
      line=$0
      if ($0 ~ /^[[:space:]]*#/ || NF==0) { print line; next }
      left=$1
      gsub(/^[[:space:]]+|[[:space:]]+$/,"",left)
      left_norm=left
      gsub(/[[:space:]]+/, "_", left_norm)
      left_norm_tolower=tolower(left_norm)
      if (left_norm_tolower==key) next
      print line
    }' "$ENSEMBLES_FILE" > "$tmp"
  printf "%s = %s\n" "$p_name" "$p_insts" >> "$tmp"
  mv "$tmp" "$ENSEMBLES_FILE"
  echo "Added/updated preset '$p_name' -> [$p_insts]"
}

# -----------------------
# Normalize for foldering
# -----------------------
to_folder_name() {
  # lowercase, spaces -> underscores, collapse multiples
  echo "$1" \
    | tr '[:upper:]' '[:lower:]' \
    | sed -E 's/[[:space:]]+/_/g; s/_+/_/g; s/[^a-z0-9_]+/_/g; s/^_+|_+$//g'
}

# -----------------------
# Parse args (optional)
# -----------------------
OVERRIDE_BASE=""
while (( "$#" )); do
  case "${1:-}" in
    --list-presets) ensure_config; list_presets; exit 0 ;;
    --add-preset) add_preset; exit 0 ;;
    --base-dir) shift; OVERRIDE_BASE="${1:-}"; shift || true ;;
    -h|--help)
      cat <<EOF
makeproject — create a date-prefixed composition project with parts folders

Usage:
  makeproject                      # interactive
  makeproject --list-presets       # show ensemble presets
  makeproject --add-preset         # add/update a preset
  makeproject --base-dir PATH      # override base dir for this run

Config file:
  $ENSEMBLES_FILE
  Format: preset_name = comma, separated, instruments
EOF
      exit 0
      ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done

# -----------------------
# Main interactive flow
# -----------------------
ensure_config
[ -n "$OVERRIDE_BASE" ] && BASE_DIR="$OVERRIDE_BASE"

read -rp "Enter project name: " project_name
[ -z "${project_name// }" ] && { echo "Aborted: empty project name."; exit 1; }

# Build dated folder
date_prefix="$(date +%Y-%m-%d)"
folder_name="${project_name// /_}"
project_path="$BASE_DIR/${date_prefix}_${folder_name}"

# Metadata
default_composer="$(whoami)"
read -rp "Composer name [default: $default_composer]: " composer_name
composer_name="${composer_name:-$default_composer}"
read -rp "Opus/Catalog number (optional): " opus_number

echo
echo "Instrumentation options:"
echo "  • Type a preset name (try '--list-presets' in another tab)"
echo "  • OR type a comma-separated list"
read -rp "Instrumentation (preset or list): " instrumentation_input
instrumentation_pretty="$instrumentation_input"  # what we’ll show in notes.txt

# Resolve preset if it exists
instruments_list=""
if preset_line="$(get_preset "$instrumentation_input")"; then
  instruments_list="$preset_line"
else
  instruments_list="$instrumentation_input"
fi

# ------------
# Make folders
# ------------
folders=(
  "$project_path/01_Sketches"
  "$project_path/02_Structure"
  "$project_path/03_Orchestration"
  "$project_path/04_Engraving"
  "$project_path/05_Proofs/Parts"
  "$project_path/06_Final/Parts_Final"
)

for d in "${folders[@]}"; do
  mkdir -p "$d"
done

# Parts subfolders (normalized)
if [ -n "${instruments_list// }" ]; then
  IFS=',' read -ra instruments <<< "$instruments_list"
  for inst in "${instruments[@]}"; do
    inst_trimmed="$(trim "$inst")"
    [ -z "$inst_trimmed" ] && continue
    inst_folder="$(to_folder_name "$inst_trimmed")"
    mkdir -p "$project_path/05_Proofs/Parts/$inst_folder"
    mkdir -p "$project_path/06_Final/Parts_Final/$inst_folder"
  done
fi

# ----------------------
# Create notes.txt seed
# ----------------------
notes_file="$project_path/notes.txt"
{
  echo "Project: $project_name"
  echo "Created: $(date '+%Y-%m-%d %H:%M:%S')"
  echo "Composer: $composer_name"
  echo "Opus/Catalog Number: $opus_number"
  echo "Instrumentation: $instrumentation_pretty"
  echo
  echo "Performance Notes:"
  echo "------------------"
  echo
  echo "Initial ideas:"
  echo "--------------"
} > "$notes_file"

echo
echo "✅ Project created at: $project_path"
echo "🗒  Notes file: $notes_file"
echo "📁 Parts folders created for: $instruments_list"
echo
echo "(Presets live in $ENSEMBLES_FILE — edit freely or use '--add-preset')"

