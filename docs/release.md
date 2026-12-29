# Make a release

This page is for the owner of the project.

## Before the first Android release

Android installs an update only if it has the same signature as the app that
is on the phone. So there is one key, and you make it one time.

1. Make the key. This needs Java 17 or newer, or Android Studio.

   ```bash
   ./scripts/make-android-key.sh
   ```

2. Copy the folder `Kabinett-Android-Key` from your home folder to a second
   safe place, such as a password manager or a USB drive. If you lose the key,
   each user must delete the app and install it again.
3. Give the key to GitHub, so that the workflow can sign the APK. GitHub keeps
   it as a secret and does not show it again.

   ```bash
   ./scripts/give-key-to-github.sh
   ```

Without the key, a release has no APK. The workflow never publishes an APK with
a test key, because such an app could not get updates.

To sign on your own computer, copy `key.properties` from the key folder to
`app/android/`. Git ignores that file.

## Each release

1. Change `version` in [app/pubspec.yaml](../app/pubspec.yaml) and `appVersion`
   in [services.dart](../app/lib/data/services.dart). Also add 1 to the number
   after the `+`.
2. Write the changes in [CHANGELOG.md](../CHANGELOG.md), below a title such as
   `## 0.2.0 (2027-01-31)`.
3. Put the work on `main`, and wait until the CI workflow passes.
4. Push a tag. The tag starts the release workflow.

   ```bash
   git tag v0.2.0 && git push origin v0.2.0
   ```

The workflow stops if the tag, the two versions, and the changelog do not
agree. If one file is missing in a release, start the workflow "Release" again
by hand and select the tag.

If the validator of the types changed, also write the new commit in
`.kabinett-commit` of the
[gallery](https://github.com/Stiven-Gjekaj/Kabinett-Gallery).

## SideStore

[sidestore.json](sidestore.json) is the entry for
[the SideStore source](https://github.com/Stiven-Gjekaj/sidestore-source) of the
owner. Copy it one time to `apps/kabinett.json` in that repository and push it.
After that, the source finds each new release itself.

## Google and Android in 2027

Google wants to know who makes each app, also outside its store. These facts
are from
[the questions and answers of Google](https://developer.android.com/developer-verification/guides/faq)
on 29 December 2026:

- Since 30 September 2026, the rule applies in four countries, and only to apps
  from some stores. An APK from GitHub is not affected yet.
- In 2027 or later, the rule applies in all countries.

Then there are these ways:

| Way | Cost | Effect |
|---|---|---|
| Do nothing | Free | A user turns on the "advanced flow" one time, waits one day, and then installs the app. |
| Limited account | Free | No identity document is necessary. The app goes to 50 devices or fewer. |
| Full account | 25 dollars, one time | You show an identity document. Everyone can install the app as before. |

An installation from a computer with `adb` also stays possible.
