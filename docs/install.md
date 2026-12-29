# Install Kabinett

Get the file for your device from the
[newest release](https://github.com/Stiven-Gjekaj/Kabinett/releases/latest).
Kabinett is not in a store.

| Device | File |
|---|---|
| Android 7 or newer | `Kabinett.apk`, if the release has one |
| iPhone or iPad, iOS 15 or newer | `Kabinett.ipa` |
| Mac, macOS 12 or newer | `Kabinett-macOS.zip` |
| Windows 10 or 11, 64 bits | `Kabinett-Windows.zip` |
| Linux, 64 bits | `Kabinett-Linux.tar.gz` |

`SHA256SUMS.txt` has a checksum of each file.

**Select a backup folder after you install the app.** A phone deletes the data
of an app together with the app. A backup in a folder outside the app stays.

## Android

1. Open `Kabinett.apk` on the phone.
2. Permit your browser or your file app to install apps, if Android asks.

To get updates, install [Obtainium](https://obtainium.imranr.dev) and add this
address:

```
https://github.com/Stiven-Gjekaj/Kabinett
```

Google starts to examine who makes an app, also outside its store. Google says
that this applies in all countries in 2027 or later. See
[release.md](release.md#google-and-android-in-2027) for what this changes.

## iPhone and iPad

The file has no signature. One of these tools signs it with your own free
Apple account and installs it:

- [SideStore](https://sidestore.io)
- [AltStore](https://altstore.io)
- [Sideloadly](https://sideloadly.io)

With a free account, Apple ends the signature after 7 days. SideStore and
AltStore sign the app again if you open them in time. Your data stays in the
app. Make a backup before you change the tool or the Apple account, because
iOS can then see a different app.

The app asks for the local network when you turn on sync. It asks for the
camera when you scan or take a photo.

## macOS

1. Open the ZIP file and move `Kabinett.app` to Applications.
2. Open the app. macOS says that it cannot verify the app, because Apple sells
   that service to developers and this project uses only free services.
3. Open System Settings, Privacy & Security. Select "Open Anyway" near the end
   of the page.

To update, replace the app. The data is in your Library folder, and it stays.

## Windows

1. Extract the ZIP file to a folder that you keep, such as `Documents`.
2. Start `kabinett.exe`.
3. Windows can show "Windows protected your PC", because the app has no paid
   certificate. Select "More info", and then "Run anyway".
4. Permit the app on private networks if you want to use sync.

To update, replace the folder. The data is in a different place, and it stays.

## Linux

The app is built on Ubuntu 24.04. It needs a system that is as new as that, such
as Debian 13. It does not start on Ubuntu 22.04.

The app needs GTK 3, libsecret with a keyring, GStreamer, and Avahi. On Ubuntu
and Debian:

```bash
sudo apt install libgtk-3-0 libsecret-1-0 gnome-keyring gstreamer1.0-plugins-good avahi-daemon
```

Then extract the file and start the app:

```bash
tar -xzf Kabinett-Linux.tar.gz && ./Kabinett/kabinett
```

`./Kabinett/add-to-menu.sh` adds the app to your menu. The keyring keeps the
keys of sync and of the sources. Avahi finds your other devices.

## Link two devices

1. Connect the two devices to the same Wi-Fi, and open the app on both.
2. On the first device, open Settings, Devices, and select "Show a code".
3. On the second device, select "Scan a code". If it has no camera, select
   "Link without a camera" and compare the six digits.

If the devices do not find each other, type the address that the first device
shows. Some Wi-Fi networks for guests do not let devices talk to each other.
