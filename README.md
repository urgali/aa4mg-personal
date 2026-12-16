# Android Auto 4 MicroG (for A11, A12, A13, A14, A15, A16, A17)

> **This is a personal fork of [sn-00-x/aa4mg](https://github.com/sn-00-x/aa4mg)**
> (Android Auto 4 MicroG by sn00x, Byreqz & Rikj000).
> All credit for the original module goes to its authors.
>
> The fork was adapted with **[Claude](https://claude.com/claude-code)** (Anthropic's AI)
> to make it usable on **Android 16 / 17** and with **KernelSU / KernelSU Next**:
>
> - Android 16 Android Auto stub and overlay (from NikGapps-Addon-16-AndroidAuto-20260222,
>   as proposed in upstream PR #47), chosen automatically on Android 16 and newer (also used
>   on Android 17); older Android unchanged
> - KernelSU / KernelSU Next / APatch metamodule check at install
> - Built-in [diagnostic report](#diagnostic-report) (module description + Action button)
> - Fixes to file ownership and SELinux labels of the copied phenotype file
> - The 15 MB `phenotype.db` of Google Play services is no longer shipped (microG never reads it)
>
> These changes are not made or reviewed by the original authors: please do not report
> problems of this fork upstream. Full list in [CHANGELOG](CHANGELOG).
>
> **Automatic checks** (GitHub Actions): every push builds the flashable ZIP
> ([Build module ZIP](../../actions/workflows/build.yml)); at every push and every Monday
> an antivirus scan (ClamAV) and an integrity check run
> ([Security scan](../../actions/workflows/security.yml)): binaries must match
> `SHA256SUMS` and every APK must be signed with the certificate listed in
> `.github/apk-certs.txt`. Pushing a tag like `v0.7.1` publishes the ZIP as a release.
> The Monday scan and Dependabot use the **default branch** only, and GitHub pauses the
> Monday scan after 60 days without commits: turn it back on in the Actions tab.

This is a [Magisk](https://topjohnwu.github.io/Magisk/) / [KernelSU](https://kernelsu.org/) / [KernelSU Next](https://github.com/KernelSU-Next/KernelSU-Next) / APatch module that provides an AA (Android Auto) stub as system app, optionally together with [XLauncher Unlocked](https://github.com/Rikj000/Android-Auto-XLauncher-Unlocked) and stubs for Google TTS, Google Maps & Google Search.
It is intended to be used on de-googled devices running MicroG!

If you instead prefer a non-root solution to be built into your own rom, please have a look at [Android Auto as user app with media apps support](https://github.com/sn-00-x/android-auto)

## Warning

**Before uninstalling `aa4mg`,**
Settings => Apps => See all apps => Android Auto => Triple dot icon *(top right corner)* => Uninstall updates

**Otherwise you may end up with an un-boot-able device.**
If the AA system app is missing *(by disabling `aa4mg` or booting without Magisk)*,
but the AA update installed is still present,
your device may fail to boot due to permission errors!

## Installation

1. Install de-googled ROM with microG (for example [LineageOS for MicroG](https://lineage.microg.org/))
2. Install [Magisk](https://topjohnwu.github.io/Magisk/install.html)
3. Install the aa4mg ZIP of this fork ([Releases](../../releases)) through the Magisk / KernelSU manager => Reboot
    *(Select the desired dependency stubs with the volume keys during the installation process)*
4. Install [Android Auto](https://play.google.com/store/apps/details?id=com.google.android.projection.gearhead) through [Aurora Store](https://gitlab.com/AuroraOSS/AuroraStore),
    use `Root installer` or `Aurora Services` as installation method to "install as Google Play Store".
    *(You can also install through your Package Manager if Aurora doesn't work, not preferred as it does not "install as Google Play Store")*
5. **(Optional)** Settings => Apps => See all apps => Android Auto => Mobile data & Wi-Fi => UnCheck all - ***WARNING:*** **THIS WILL MAKE IT IMPOSSIBLE TO CONNECT WIRELESSLY**. If you want to use Android Auto wirelessly you should keep these options enabled (already enabled by default) and skip this step. This step only provides further privacy.
6. Settings => Notifications => Device & app notifications => Android Auto => Check `Allow Notification Access` => Allow
   ([A15] Settings => Notifications => Notification read, reply & control)
7. [A15 and LineageOS based]  Settings => Security & privacy => Privacy controls => Permissions manager => Check Android Auto is allowed in every permisssion, especcialy Call logs and Phone.
   (sometimes you can refuse permission by mistake when popup came prompt, here you cane change that)
8.Settings => Connected Devices => Connection Preferences => Android Auto
    - About => Tap `Version` a lot => Accept PopUp to become a developer
    - Triple dot icon *(top right corner)* => Developer Settings
        - Application Mode => Developer
        - Scroll down => Check `Unknown Sources`
    - Close app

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
4. **Zygisk for XLauncher Unlocked** (optional): KernelSU has no built-in Zygisk. LSPosed is
   only needed for apps that Android Auto still hides even with microG Companion (see
   [3rd party apps](#3rd-party-apps)); for it install a Zygisk implementation
   (ZygiskNext, ReZygisk or NeoZygisk), then LSPosed.
5. **Hiding modules from apps** ("Umount modules", NoMount app exclusions): do not exclude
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
them, Zygisk and LSPosed. The same report is saved in `/data/adb/modules/aa4mg/status.txt`.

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
- aa4mg: flash the new ZIP from the [Releases](../../releases) of this fork
- After an **Android version upgrade** (for example 15 to 16), flash the aa4mg ZIP again:
  the installer picks the files for the Android version it runs on (the report warns).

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

To unlock these apps we'll use the Xposed module, included by [Android Auto - XLauncher Unlocked](https://github.com/Rikj000/Android-Auto-XLauncher-Unlocked)

1. Magisk => Settings => Magisk => Check `Zygisk`
2. Install [LSPosed (Zygisk) + Shamiko](https://lsposed.org/)
3. LSPosed => Modules => Android Auto - XLauncher Unlocked
    - Check `Enable module`
    - Check `Android Auto`
4. Reboot

## Can not open Android Auto
If you can not directly open the AA app after installation,
then you can still access the AA settings through either of below ways:

- Settings => Connected Devices => Connection Preferences => Android Auto
- [Android Auto - XLauncher Unlocked](https://github.com/Rikj000/Android-Auto-XLauncher-Unlocked) => Click
    - Check `Set the next used launch option as default`
    - Click `Classic` or `Material3` *(Choose which you prefer)*

## Build

GitHub Actions builds the ZIP at every push (Actions tab, workflow "Build module ZIP", artifact).
Locally:

```bash
zip -9 -r aa4mg.zip . -x '.git/*' '.github/*' '.gitignore' 'SHA256SUMS' '*.zip'
```

If a binary file is changed on purpose, update `SHA256SUMS` (and `.github/apk-certs.txt`
for a new APK signer), otherwise the integrity check fails.

## Credits

- **Nikhil Menghani** for [NikGapps](https://nikgapps.com/)
- **[@braga2](https://github.com/braga2)** for his [tutorial on xda](https://forum.xda-developers.com/t/microg-android-auto-fully-working.4319159/page-6)
- **[@SolidHal](https://github.com/SolidHal)** for the initial [dependency stub APKs](https://github.com/SolidHal/android-auto-stub)
- **[@Rikj000](https://github.com/Rikj000)** for [Android Auto - XLauncher Unlocked](https://github.com/Rikj000/Android-Auto-XLauncher-Unlocked)
