# Daily Memories

An iOS app that creates daily memory videos by compiling your favorited videos from the same day across all previous years.

## Features

- 📱 **Photo Library Integration**: Accesses your favorited videos from the Photos app
- 📅 **Daily Memories**: Finds videos from "this day" in all previous years
- 🎬 **Video Compilation**: Automatically stitches videos together with year labels
- 🔔 **Daily Notifications**: Reminds you when your daily memory is ready
- 📤 **Easy Sharing**: Share your compiled memory video via Messages, Email, or social media

## Requirements

- iOS 17.0+
- Xcode 15.0+
- Swift 5.0+

## Setup

1. Clone this repository
2. Open `DailyMemories/DailyMemories.xcodeproj` in Xcode
3. Select your development team in the project settings
4. Build and run on your device or simulator

## TestFlight Distribution

1. Archive the app in Xcode (Product → Archive)
2. Upload to App Store Connect
3. Add testers in the TestFlight section
4. Testers will receive an email invitation to install the app

## Privacy

This app:
- Only accesses videos you've marked as favorites
- Processes everything locally on your device
- Does not upload any photos or videos to external servers
- Compiled videos are saved to your device's Documents folder

## Technical Details

### Core Technologies
- **SwiftUI**: Modern declarative UI framework
- **PhotoKit**: Access and manage photo library assets
- **AVFoundation**: Video composition and rendering
- **UserNotifications**: Local notification scheduling

### Architecture
```
DailyMemories/
├── DailyMemoriesApp.swift      # App entry point
├── ContentView.swift            # Main UI view
├── Services/
│   ├── PhotoLibraryService.swift    # Photo library access
│   ├── VideoComposerService.swift   # Video composition
│   └── NotificationService.swift    # Local notifications
├── Models/                      # Data models
└── Assets.xcassets/            # App icons and colors
```

## License

MIT License - Feel free to use this for personal projects.

## Author

Created for personal family memories 💝

