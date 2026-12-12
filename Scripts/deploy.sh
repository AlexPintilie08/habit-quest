#!/bin/bash
set -euo pipefail

director_proiect="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cale_xcode="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
id_dispozitiv="${1:-${HABIT_QUEST_DEVICE_ID:-}}"
schema="${HABIT_QUEST_SCHEME:-HabitQuest}"
configuratie="${HABIT_QUEST_CONFIGURATION:-Debug}"
date_derivate="${HABIT_QUEST_DERIVED_DATA:-$HOME/Library/Developer/Xcode/DerivedData/HabitQuest-Deploy}"
nume_aplicatie="${HABIT_QUEST_APP_NAME:-HabitQuest}"
cale_aplicatie="$date_derivate/Build/Products/${configuratie}-iphoneos/$nume_aplicatie.app"

if [[ -z "$id_dispozitiv" ]]; then
    echo "Folosire: ./deploy.sh <UDID-sau-numele-dispozitivului>" >&2
    echo "Dispozitive cunoscute de Xcode:" >&2
    DEVELOPER_DIR="$cale_xcode" xcrun devicectl list devices >&2
    exit 64
fi

if [[ ! -d "$cale_xcode" ]]; then
    echo "Nu gasesc Xcode la: $cale_xcode" >&2
    exit 1
fi

export DEVELOPER_DIR="$cale_xcode"

echo "Construiesc $nume_aplicatie pentru iPhone..."
xcodebuild \
    -quiet \
    -project "$director_proiect/HabitQuest.xcodeproj" \
    -scheme "$schema" \
    -configuration "$configuratie" \
    -destination 'generic/platform=iOS' \
    -derivedDataPath "$date_derivate" \
    build

if [[ ! -d "$cale_aplicatie" ]]; then
    echo "Build-ul nu a produs aplicatia asteptata: $cale_aplicatie" >&2
    exit 1
fi

identificator_pachet="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$cale_aplicatie/Info.plist")"

echo "Instalez $identificator_pachet pe $id_dispozitiv..."
xcrun devicectl device install app --device "$id_dispozitiv" "$cale_aplicatie"

echo "Lansez aplicatia fara debugger..."
if rezultat_lansare="$(xcrun devicectl device process launch --terminate-existing --device "$id_dispozitiv" "$identificator_pachet" 2>&1)"; then
    printf '%s\n' "$rezultat_lansare"
    echo "Habit Quest a fost instalata si lansata."
else
    printf '%s\n' "$rezultat_lansare" >&2
    if [[ "$rezultat_lansare" == *"explicitly trusted"* ]]; then
        echo "Pe iPhone, deschide Settings > General > VPN & Device Management > Developer App si confirma Trust pentru profilul Apple Development, apoi ruleaza din nou deploy.sh." >&2
    elif [[ "$rezultat_lansare" == *"device was not, or could not be, unlocked"* ]]; then
        echo "Deblocheaza iPhone-ul si ruleaza din nou deploy.sh. devicectl poate instala aplicatia cand telefonul este blocat, dar iOS cere deblocarea pentru lansare." >&2
    fi
    exit 1
fi
