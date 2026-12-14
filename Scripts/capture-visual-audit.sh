#!/bin/bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
workspace_root="$(cd "$repo_root/.." && pwd)"
developer_dir="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
device_id="${1:-${HABIT_QUEST_DEVICE_ID:-}}"
if [[ -z "$device_id" ]]; then
    device_id="$(DEVELOPER_DIR="$developer_dir" xcrun simctl list -j devices booted | python3 -c 'import json,sys; d=json.load(sys.stdin)["devices"]; print(next((x["udid"] for xs in d.values() for x in xs if x.get("state")=="Booted"), ""))')"
fi
if [[ -z "$device_id" ]]; then
    echo "Porneste un Simulator sau transmite UDID-ul ca prim argument." >&2
    exit 64
fi
if [[ ! -d "$developer_dir" ]]; then
    echo "Nu gasesc Xcode la: $developer_dir" >&2
    exit 1
fi

export DEVELOPER_DIR="$developer_dir"
run_id="${HABIT_QUEST_AUDIT_ID:-sprint02-$(date '+%Y%m%d-%H%M%S')}"
output_root="${HABIT_QUEST_AUDIT_OUTPUT:-$workspace_root/Audits/2026-12-14/production-sprint-02/$run_id}"
derived_data="${HABIT_QUEST_AUDIT_DERIVED_DATA:-$HOME/Library/Developer/Xcode/DerivedData/HabitQuest-Audit-$run_id}"
app_path="$derived_data/Build/Products/Debug-iphonesimulator/HabitQuest.app"
capture_timeout="${HABIT_QUEST_CAPTURE_TIMEOUT_SECONDS:-20}"
minimum_capture_bytes="${HABIT_QUEST_CAPTURE_MIN_BYTES:-100000}"
system_appearance="${HABIT_QUEST_AUDIT_SYSTEM_APPEARANCE:-light}"
bundle_id="com.alexpintilie.habitquest"

mkdir -p "$output_root/capturi"
xcodebuild -quiet \
    -project "$repo_root/HabitQuest.xcodeproj" \
    -scheme HabitQuest \
    -configuration Debug \
    -destination "platform=iOS Simulator,id=$device_id" \
    -derivedDataPath "$derived_data" \
    CODE_SIGNING_ALLOWED=NO \
    build

if [[ ! -d "$app_path" ]]; then
    echo "Build-ul nu a produs aplicatia asteptata: $app_path" >&2
    exit 1
fi
bundle_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app_path/Info.plist")"
DEVELOPER_DIR="$developer_dir" xcrun simctl install "$device_id" "$app_path"
app_data_dir="$(DEVELOPER_DIR="$developer_dir" xcrun simctl get_app_container "$device_id" "$bundle_id" data)"

capturi=0
capture() {
    local screen="$1" theme="$2" mode="$3" section="$4" tab="${5:-today}" appearance_override="${6:-}"
    local appearance="$mode" target="$output_root/capturi/$section" filename="$screen-$theme-$mode.png"
    local arguments=(--hq-visual-audit "--hq-audit-id=$run_id" "--hq-audit-screen=$screen" "--hq-audit-tab=$tab" "--hq-audit-theme=$theme" "--hq-audit-mode=$mode")
    local nonce marker="$app_data_dir/Library/Application Support/HabitQuest/Profiles/VisualAudit/$run_id/audit-ready.txt"
    nonce="$(uuidgen | tr -d '-')"
    arguments+=("--hq-audit-nonce=$nonce")
    if [[ "$mode" == "sistem" ]]; then
        appearance="${appearance_override:-$system_appearance}"
        filename="$screen-$theme-sistem-$appearance.png"
    fi
    mkdir -p "$target"
    DEVELOPER_DIR="$developer_dir" xcrun simctl ui "$device_id" appearance "$appearance"
    DEVELOPER_DIR="$developer_dir" xcrun simctl terminate "$device_id" "$bundle_id" >/dev/null 2>&1 || true
    DEVELOPER_DIR="$developer_dir" xcrun simctl launch --terminate-running-process "$device_id" "$bundle_id" "${arguments[@]}" >/dev/null
    local ready=0
    for ((attempt = 1; attempt <= capture_timeout; attempt++)); do
        if [[ -f "$marker" ]] && [[ "$(cat "$marker")" == "$nonce" ]]; then
            ready=1
            break
        fi
        sleep 1
    done
    if (( ! ready )); then
        rm -f "$target/.capture-in-progress.png"
        echo "Ecranul $screen/$tab nu a randat continut in ${capture_timeout}s (captura sub ${minimum_capture_bytes} bytes)." >&2
        return 1
    fi
    # The marker is written from the Debug-only SwiftUI screen's onAppear.
    # Allow the completed view frame to reach the Simulator before capture.
    sleep 1
    if [[ "$screen" == "home" && "$tab" == "character" ]]; then
        # RealityKit loads the bundled USDZ asynchronously after the tab appears.
        sleep "${HABIT_QUEST_3D_CAPTURE_SETTLE_SECONDS:-3}"
    fi
    DEVELOPER_DIR="$developer_dir" xcrun simctl io "$device_id" screenshot "$target/$filename" >/dev/null 2>&1
    local bytes
    bytes="$(stat -f '%z' "$target/$filename")"
    if (( bytes < minimum_capture_bytes )); then
        rm -f "$target/$filename"
        echo "Captura $filename prea mica pentru a fi considerata continut randat ($bytes bytes)." >&2
        return 1
    fi
    capturi=$((capturi + 1))
    echo "$target/$filename"
}

# Capture the real app tabs across all themes and explicit Light/Dark modes.
for theme in cloud midnight forest parchment obsidian arcane; do
    for mode in light dark; do
        for tab in today sat journey character settings; do
            capture home "$theme" "$mode" "$tab" "$tab"
        done
    done
done

# Cloud/System follows the Simulator appearance; exercise both system appearances
# for the two principal experiences.
for appearance in light dark; do
    capture home cloud sistem today today "$appearance"
    capture home cloud sistem character character "$appearance"
done

# Supporting flows and their core themes/appearances.
for theme in cloud midnight forest parchment obsidian arcane; do
    for mode in light dark; do
        capture habit-detail "$theme" "$mode" habits today
        capture habit-create "$theme" "$mode" habits today
        capture character-creator "$theme" "$mode" character-creator
        capture welcome "$theme" "$mode" onboarding
        capture login "$theme" "$mode" authentication
    done
done

{
    printf '# Capturi reale Habit Quest — Production Sprint 02\n\n'
    printf -- '- Data rulării: %s\n' "$(date '+%Y-%m-%d %H:%M:%S %z')"
    printf -- '- Dispozitiv Simulator: %s\n' "$device_id"
    printf -- '- Scheme/build: HabitQuest / Debug / CODE_SIGNING_ALLOWED=NO\n'
    printf -- '- Profil: Demo local izolat, ID `%s`; fără cont Auth și fără sincronizare cloud.\n' "$run_id"
    printf -- '- Capturi: %s\n' "$capturi"
    printf -- '- Matrice completă: cele cinci taburi, Welcome, Login, habit create/detail și Character Creator în șase teme × Light/Dark; Azi și Character în Cloud/System cu ambele aparențe ale Simulatorului.\n'
    printf -- '- Sursa: `%s`\n' "$repo_root"
} > "$output_root/manifest.md"

echo "Capturi create: $capturi"
echo "Manifest: $output_root/manifest.md"
