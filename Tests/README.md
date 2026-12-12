# Tests

- **Rol:** teste pentru aplicație și pentru funcțiile Swift Package.
- **Structură:** `HabitQuestTests/` este targetul XCTest al aplicației; `Domain/HabitEngine/Tests/` aparține pachetului independent.
- **Verificare:** `xcodebuild test -project HabitQuest.xcodeproj -scheme HabitQuestTests -destination 'platform=iOS Simulator,name=iPhone 18 Pro'`.
