# Android Auto 4 MicroG (for A11, A12, A13, A14, A15, A16, A17)

> **This is a personal fork of [sn-00-x/aa4mg](https://github.com/sn-00-x/aa4mg)**
> (Android Auto 4 MicroG by sn00x, Rikj000 & byReqz, with its other contributors).
> All credit for the original module goes to its authors: see [Credits](#credits).
>
> The fork was adapted with **[Claude](https://claude.com/claude-code)** (Anthropic's AI)
> to make it usable on **Android 16 / 17** and with **KernelSU / KernelSU Next**
> (supported Android versions: [11 to 17](#supported-android-versions)):
>
> - Android 12L, 13, 15, 16 and 17: the Android Auto stub, overlay and permission list of the
>   NikGapps Android Auto addon of that Android version, placed in `/product` as NikGapps
>   does and chosen automatically (Android 16 files as proposed in upstream PR #47); see
>   [Supported Android versions](#supported-android-versions)
> - KernelSU / KernelSU Next / APatch metamodule check at install
> - Built-in [diagnostic report](#diagnostic-report) (module description + Action button)
> - Fixes to file ownership and SELinux labels of the copied phenotype file; the copy refuses
>   symbolic links in Android Auto's data folder (see [SECURITY.md](SECURITY.md))
> - The 15 MB `phenotype.db` of Google Play services is no longer shipped (microG never reads it)
> - XLauncher Unlocked is no longer shipped (no release since 2023); see [3rd party apps](#3rd-party-apps)
> - Automatic updates from the root manager (see [Updates](#updates))
>
> These changes are not made or reviewed by the original authors: please do not report
> problems of this fork upstream. Full list in [CHANGELOG](CHANGELOG).
>
> **Automatic checks** (GitHub Actions): every push builds the flashable ZIP
> ([Build module ZIP](../../actions/workflows/build.yml)); at every push and every Monday
> an antivirus scan (ClamAV) and an integrity check run
> ([Security scan](../../actions/workflows/security.yml)): binaries must match
> `SHA256SUMS` and every APK must be signed with the certificate listed in
> `.github/apk-certs.txt`. Pushing a tag like `v0.7.4` publishes the ZIP as a release.
> On the 1st of every month the [Sources check](../../actions/workflows/sources.yml) looks for
> news in the sources of the bundled files (see [Updates](#updates)).
> The scheduled runs and Dependabot use the **default branch** only, and GitHub pauses
> scheduled runs after 60 days without commits: turn them back on in the Actions tab.
> Every build also runs ShellCheck on the scripts and a test that symbolic links in
> Android Auto's data folder cannot redirect the module's copy (see [SECURITY.md](SECURITY.md)).

This is a [Magisk](https://topjohnwu.github.io/Magisk/) / [KernelSU](https://kernelsu.org/) / [KernelSU Next](https://github.com/KernelSU-Next/KernelSU-Next) / APatch module that provides an AA (Android Auto) stub as system app, optionally together with stubs for Google TTS, Google Maps & Google Search.
It is intended to be used on de-googled devices running MicroG!

## Supported Android versions

**Android 11 to Android 17** (API 30 to 37). The installer picks the files for the Android
version it runs on:

| Android | API | Android Auto stub, overlay and permission list | Placed in |
|---|---|---|---|
| 11, 12 | 30-31 | files of the original module (NikGapps ships the full Android Auto app there, not a stub) | `/system` |
| 12L | 32 | NikGapps-Addon-12.1-AndroidAuto-20260204 | `/product` |
| 13 | 33 | NikGapps-Addon-13-AndroidAuto-20260204 | `/product` |
| 14 | 34 | files of the original module (the stub is the one of NikGapps-Addon-14-AndroidAuto-20260204) | `/product` |
| 15 | 35 | NikGapps-Addon-15-AndroidAuto-20260204 | `/product` |
| 16 | 36 | NikGapps-Addon-16-AndroidAuto-20260222 | `/product` |
| 17 | 37 | NikGapps-Addon-17-AndroidAuto-20261119 | `/product` |

The overlay of the original module declares Android 14 as its minimum version, and Android
normally refuses to load a system overlay that needs a newer version: up to 0.7.3 Android
12L and 13 used it; from 0.7.4 they get the overlay made for them.

Android 10 and older, and Android 18 and newer, are **not supported**: the installer warns,
and on a newer Android it installs the Android 17 files, which may not work. After an
Android upgrade, flash aa4mg again (see [Updates](#updates)).

If you instead prefer a non-root solution to be built into your own rom, please have a look at [Android Auto as user app with media apps support](https://github.com/sn-00-x/android-auto)

## Warning

**Before uninstalling `aa4mg`,**
Settings => Apps => See all apps => Android Auto => Triple dot icon *(top right corner)* => Uninstall updates

**Otherwise you may end up with an un-boot-able device.**
If the AA system app is missing *(by disabling `aa4mg` or booting without root)*,
but the AA update installed is still present,
your device may fail to boot due to permission errors!

## Installation

1. Install de-googled ROM with microG (for example [LineageOS for MicroG](https://lineage.microg.org/))
2. Install a root solution: [Magisk](https://topjohnwu.github.io/Magisk/install.html),
   KernelSU / KernelSU Next (with a metamodule, see [below](#kernelsu--kernelsu-next)) or APatch
3. Install the aa4mg ZIP of this fork ([Releases](../../releases)) through the Magisk / KernelSU / APatch manager => Reboot
    *(Select the desired dependency stubs with the volume keys during the installation process)*
4. Install [Android Auto](https://play.google.com/store/apps/details?id=com.google.android.projection.gearhead) through [Aurora Store](https://gitlab.com/AuroraOSS/AuroraStore),
    use `Root installer` or `Aurora Services` as installation method to "install as Google Play Store".
    *(You can also install through your Package Manager if Aurora doesn't work, not preferred as it does not "install as Google Play Store")*
5. **(Optional)** Settings => Apps => See all apps => Android Auto => Mobile data & Wi-Fi => UnCheck all - ***WARNING:*** **THIS WILL MAKE IT IMPOSSIBLE TO CONNECT WIRELESSLY**. If you want to use Android Auto wirelessly you should keep these options enabled (already enabled by default) and skip this step. This step only provides further privacy.
6. Settings => Notifications => Device & app notifications => Android Auto => Check `Allow Notification Access` => Allow
   ([A15] Settings => Notifications => Notification read, reply & control)
7. [A15 and LineageOS based]  Settings => Security & privacy => Privacy controls => Permissions manager => Check Android Auto is allowed in every permission, especially Call logs and Phone.
   (a permission refused by mistake in a popup can be changed here)
8. Settings => Connected Devices => Connection Preferences => Android Auto
    - About => Tap `Version` a lot => Accept PopUp to become a developer
    - Triple dot icon *(top right corner)* => Developer Settings
        - Application Mode => Developer
        - Scroll down => Check `Unknown Sources`
    - Close app

## Testing

This fork has no systematic tests on phones. Support for KernelSU, KernelSU Next, APatch
and Magisk follows their official documentation. The files for Android 12L, 13, 15 and 17
(`a12l/`, `a13/`, `a15/`, `a17/`) are new in 0.7.4. Reports of working and non-working combinations are welcome.

## KernelSU / KernelSU Next

The module works the same as with Magisk, with these differences:

1. **A metamodule is required (KernelSU 3.x, KernelSU Next 3.x, APatch 11219 and newer).**
   These versions do not place module files on `/system` / `/product` by themselves.
   Install one metamodule first (for example `meta-overlayfs` from the KernelSU releases,
   [meta-hybrid_mount](https://github.com/Hybrid-Mount/meta-hybrid_mount/) or
   [NoMount](https://github.com/maxsteeel/nomount)), reboot, then install aa4mg.
   Without it Android Auto stays a normal user app: it then shows **only media apps,
   no navigation apps**. The installer warns you when no metamodule is found.
2. **Volume keys** work in the KernelSU manager as in Magisk. If no key is pressed in time,
   the fake Google Maps, TTS and Search stubs are **not** installed (default NO).
3. **Root installer in Aurora Store**: grant root to Aurora Store in the KernelSU manager,
   otherwise the "Root installer" method fails silently.
4. **Hiding modules from apps** ("Umount modules", NoMount app exclusions): do not exclude
   Android Auto, the navigation apps or the system (UID 1000).

## Diagnostic report

At every boot the module checks the setup and writes the result in its description
in the root manager:

- `✅ Android Auto is a privileged system app` - the module part is OK
- `⚠️ ...` - Android Auto is OK, but something else will hide apps (for example a
  navigation app that neither comes from the Play Store nor is accepted by microG
  Companion, or the projection role missing)
- `❌ ...` - Android Auto is not privileged, not mounted, not installed or still the stub

The **Action** button of the module (Magisk 28+, KernelSU, APatch) prints the full report:
stub and permission list visible, Android Auto privileged / updated / installer,
automotive projection role, overlay, Google stubs, installed navigation apps and who installed
them. The same report is saved in `/data/adb/modules/aa4mg/status.txt`.

### Only media apps, no navigation apps?

Android Auto shows navigation apps only when **all** of these are true:

1. Android Auto is a **privileged** system app (report: `[OK] Android Auto is a PRIVILEGED system app`).
   A normal (user) Android Auto shows only media apps.
2. Android Auto believes the navigation app comes from the Play Store. With a recent
   **microG Companion** this happens by itself: during a car session Android Auto asks
   Companion, and Companion accepts every app (report: `accepted through microG Companion`).
   Otherwise reinstall the app as Play Store (see [3rd party apps](#3rd-party-apps)).

`Unknown Sources` in the developer settings of Android Auto does **not** help navigation
apps made with the Car App Library (HERE, CoMaps, Organic Maps, ...): Android Auto 18 accepts
them only through the Play Store check. It still helps media apps.

Android Auto asks Companion **only while connected to the car**: on the phone alone
(for example in the launcher settings) these navigation apps may be missing from the list.
Check in the car before changing anything.

## Updates

Once the installation is complete:
- [Android Auto](https://play.google.com/store/apps/details?id=com.google.android.projection.gearhead) can be updated through [Aurora Store](https://gitlab.com/AuroraOSS/AuroraStore).
- aa4mg: with 0.7.2 or newer installed, the root manager (Magisk, KernelSU, KernelSU Next,
  APatch) shows new versions of this fork by itself and installs them with its update button.
  From older versions, flash the new ZIP from the [Releases](../../releases) by hand once.
- After an **Android version upgrade** (for example 16 to 17), flash the aa4mg ZIP again:
  the installer picks the files for the Android version it runs on (the report warns).
- The files inside the module (stubs, overlays, permission list) only change when a new
  Android version or a new Android Auto addon of NikGapps needs it. On the 1st of every month
  the **Sources check** (GitHub Actions) compares the original module (`master` and PR #47)
  and the NikGapps Android Auto addons with `.github/sources.txt`: when something is new, or a
  source cannot be read, the run fails and GitHub sends an e-mail. Nothing is replaced
  automatically: a new file is reviewed (signature, hash) and shipped in a new version.
  The GitHub Actions used by the workflows are kept up to date by Dependabot.

## Uninstall

1. **First, by hand** (the module cannot do it for you): Settings => Apps => See all apps =>
   Android Auto => Triple dot icon *(top right corner)* => Uninstall updates
2. Magisk / KernelSU / APatch manager => Modules => Remove "Android Auto 4 MicroG" => Reboot

## First steps

When first using your device in your car,
follow the usual flow on your head unit and device until you reach a page asking for location permissions for maps.
Double check maps has permissions and click "cancel".

If nothing happens, unplug and re-plug your device.
When asked for, grant all permissions.

In case you encounter an error "Communication error 17",
manually open Settings and grant all available permissions to the Android Auto app.
Then unplug and re-plug your device.

## 3rd party apps

#### Android Auto won't show apps not installed through Google Play Store.
With a recent microG Companion this is not needed (see
[Only media apps, no navigation apps?](#only-media-apps-no-navigation-apps)).
Otherwise, first un-install the app, then you can use following ways to "install as Google Play Store".

- **Play Store APKs**: Use [Aurora Store](https://gitlab.com/AuroraOSS/AuroraStore) + `Root installer` or `Aurora Services` as the installation method, works for single + split APKs.
- **Non Play Store APKs**: Use [King Installer](https://github.com/Rikj000/KingInstaller), works for single APK.
- Or use **direct Android Shell install**, works for single APK:   
    ```bash
    pm install -i "com.android.vending" <apk>
    ```
- **Split APKs**: Use [AppManager](https://github.com/MuntashirAkon/AppManager), in the settings in `Installer => Installer App` choose microG Companion or manually enter `com.android.vending` before installing the APK.

#### Android Auto still won't show some apps.
Some apps have additional restrictions applied on them by AA,
which leads to them still not showing up, even if "installed as Google Play Store".
Up to 0.7.1 this module shipped [Android Auto - XLauncher Unlocked](https://github.com/Rikj000/Android-Auto-XLauncher-Unlocked)
for them (an Xposed module, needs LSPosed). It has had no release since April 2023 and is no longer shipped:
updating to 0.7.2 or newer removes it.

## Can not open Android Auto
If you can not directly open the AA app after installation,
then you can still access the AA settings this way:

- Settings => Connected Devices => Connection Preferences => Android Auto

## Bundled files and where they come from

The files in `system/`, `data/` and `a16/` are byte-identical to the original module
([sn-00-x/aa4mg](https://github.com/sn-00-x/aa4mg)), checked on 2026-12-16 against its
`master` branch and its pull request #47. The files in `a12l/`, `a13/`, `a15/` and `a17/`
come unchanged from the NikGapps Android Auto addons (SourceForge, downloaded 2026-12-17).
On Android 12L, 13, 15, 16 and 17 the module places in `/product` the same three files as
the NikGapps addon of that version (stub, overlay, permission list), checked byte by byte
on 2026-12-17; the Android 16 permission list is the one in `system/product`, identical to
the NikGapps one. All stubs are signed by Google: the Android 12L one with the older
Android Auto key, of which the current key is the declared successor (APK key rotation),
so Android Auto updates still install over it. All overlays are signed by NikGapps.
`SHA256SUMS` and `.github/apk-certs.txt` hold their hashes and signing certificates,
checked by every build.

| File | What it is | Origin |
|---|---|---|
| `system/product/priv-app/AndroidAutoStubPrebuilt/` | Android Auto stub (Android 11, 12, 14) | upstream `master` (same file as NikGapps-Addon-14-AndroidAuto-20260204) |
| `system/product/overlay/AndroidAutoOverlay.apk` | Android Auto overlay (Android 14; needs Android 14) | upstream `master` |
| `system/product/etc/permissions/` | permission list (Android 11, 12, 14, 16) | upstream PR #47 (same file as NikGapps-Addon-16-AndroidAuto-20260222) |
| `a12l/` | stub, overlay, permission list (Android 12L) | NikGapps-Addon-12.1-AndroidAuto-20260204 |
| `a13/` | stub, overlay, permission list (Android 13) | NikGapps-Addon-13-AndroidAuto-20260204 |
| `a15/` | stub, overlay, permission list (Android 15) | NikGapps-Addon-15-AndroidAuto-20260204 |
| `a16/` | stub and overlay (Android 16) | upstream PR #47 (NikGapps-Addon-16-AndroidAuto-20260222) |
| `a17/` | stub, overlay, permission list (Android 17+) | NikGapps-Addon-17-AndroidAuto-20261119 |
| `system/product/app/Maps/`, `app/GoogleTTS/`, `priv-app/Velvet/` | fake Google Maps, Speech Services and Search stubs | upstream `master` ([SolidHal](https://github.com/SolidHal/android-auto-stub) stubs) |
| `data/.../com.google.android.projection.gearhead.pb` | Android Auto settings file, copied once into Android Auto's data folder | upstream `master` |

## Permissions

`com.google.android.projection.gearhead.xml` is the privileged-permission list that
Android requires for a privileged system app. On Android 12L, 13, 15 and 17 the installer
uses the list of the NikGapps addon of that version (in `a12l/`, `a13/`, `a15/`, `a17/`); on
Android 11, 12, 14 and 16 the one in `system/product/etc/permissions/`, the file of upstream
pull request #47, identical to the NikGapps Android 16 list (it contains every entry the
Android 11-15 lists need). By itself a list grants nothing:

- Android gives an updated system app only the privileged permissions that its stub also
  requests: entries the stub does not request have no effect.
- Contacts, call log, phone, SMS, microphone and location are runtime permissions:
  Android still asks you, and you can deny or revoke them in Settings.
- On ROMs that enforce the list, a missing entry for a permission the stub requests can stop
  the phone from booting, so entries are not removed without checking the stub.

## Build

GitHub Actions builds the ZIP at every push (Actions tab, workflow "Build module ZIP", artifact).
Locally:

```bash
zip -9 -r aa4mg.zip . -x '.git/*' '.github/*' '.gitignore' 'SHA256SUMS' 'SECURITY.md' 'update.json' '*.zip'
```

If a binary file is changed on purpose, update `SHA256SUMS` (and `.github/apk-certs.txt`
for a new APK signer), otherwise the integrity check fails.

**New release**: in one commit raise `version` and `versionCode` in `module.prop`, write the
same values and the new tag in `update.json`, add the version on top of `CHANGELOG` (and,
when bundled files were updated, the new values in `.github/sources.txt`); push,
wait until the build of that push is green (Actions tab), then push the tag (`v` + version).
The build stops if these do not match. Between the push and the release (a few minutes) the
manager may already offer the update but cannot download it yet.

## Credits

This fork is built on the work of the original project and of the people it credits.

**Original project: [Android Auto 4 MicroG (aa4mg)](https://github.com/sn-00-x/aa4mg)**

- **[sn00x (@sn-00-x)](https://github.com/sn-00-x)**: author and maintainer of aa4mg (and of
  [Android Auto as user app](https://github.com/sn-00-x/android-auto))
- **[@Rikj000](https://github.com/Rikj000)**: co-author of aa4mg, author of
  [Android Auto - XLauncher Unlocked](https://github.com/Rikj000/Android-Auto-XLauncher-Unlocked)
  (shipped up to 0.7.1) and [King Installer](https://github.com/Rikj000/KingInstaller)
- **[@byReqz](https://github.com/byReqz)**: co-author of aa4mg
- the other [contributors of aa4mg](https://github.com/sn-00-x/aa4mg/graphs/contributors)
  (bioluks, 3-w-c, curbengh, nicman23, tosiek)
- **[@alpianon](https://github.com/alpianon)**: Android 16 support,
  [upstream pull request #47](https://github.com/sn-00-x/aa4mg/pull/47), whose Android Auto
  stub, overlay and permission list this fork uses

**Credited by the original project**

- **Nikhil Menghani** for [NikGapps](https://nikgapps.com/) (this fork also uses its
  Android Auto addon for Android 17)
- **[@braga2](https://github.com/braga2)** for his [tutorial on xda](https://forum.xda-developers.com/t/microg-android-auto-fully-working.4319159/page-6)
- **[@SolidHal](https://github.com/SolidHal)** for the initial [dependency stub APKs](https://github.com/SolidHal/android-auto-stub)

**Also used**

- [microG](https://microg.org/): its Companion lets Android Auto show navigation apps not
  installed from the Play Store
- [Magisk](https://github.com/topjohnwu/Magisk), [KernelSU](https://kernelsu.org/),
  [KernelSU Next](https://github.com/KernelSU-Next/KernelSU-Next) and APatch, and the
  KernelSU metamodules that mount the module files

## License

The original project publishes no license file. This fork is an unofficial, personal,
non-commercial adaptation: all rights to the original code and files stay with their
authors, and the bundled APKs belong to their respective owners.
