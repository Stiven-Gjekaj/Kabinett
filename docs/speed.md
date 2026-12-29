# Speed

These numbers are from 29 December 2026, on a MacBook with an Apple processor,
in a release-like build (Flutter profile mode). The collection has 10,000
items, 12,000 copies, and 5,000 photos (980 MB).

| Action | Measured |
|---|---|
| Open the data | 3 to 11 ms |
| Show the home screen after that | 104 to 173 ms |
| Search | 16 to 17 ms |
| Scroll the grid | No frame above 16.7 ms |
| Export all | 2.5 s, or 7.5 s with the window behind another one |
| Import all into an empty app | 10.7 s, or 12.1 s with the window behind another one |
| The longest stop of the screen in an export or import | 24 ms |

The time from a click on the icon to the first picture was not measured. Nobody
measured the speed on a phone.

To measure again:

```bash
cd app && flutter drive --profile -d macos --driver=test_driver/integration_test.dart --target=integration_test/speed_test.dart
```

macOS slows an app that has its window behind another one. Before Kabinett
turned this off, the same import took 53 s in the background.
