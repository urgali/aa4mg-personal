# Security

This is an unofficial personal fork of [sn-00-x/aa4mg](https://github.com/sn-00-x/aa4mg).
The module runs as root, so this page says what it does with root and what is checked.

## What the module does as root

- **Installation** (`customize.sh`): copies its own files into the module folder and picks
  the Android Auto stub for the Android version. It changes no file of the system
  partitions: the root manager (or its metamodule) places the module files over `/system`
  and `/product` while the module is enabled, and they disappear when it is removed.
- **One copy into Android Auto's data folder**: the Android Auto settings file
  (`com.google.android.projection.gearhead.pb`) is copied once, at installation or at the
  first boot after Android Auto is installed. Android Auto can write in that folder, so the
  copy trusts nothing there: Android Auto is stopped first (it starts again when you open it
  or connect to the car; wireless Android Auto may need the app opened once), a symbolic link or an unexpected
  file at any level stops the copy, and owner, mode and SELinux label are changed only on
  the copied file and on folders the module created. `.github/scripts/test-copy.sh` checks
  this at every build.
- **At every boot and with the Action button** (`service.sh`, `action.sh`): reads package
  and overlay information (`pm`, `dumpsys`, `cmd`) and writes the result in the module
  description and in `status.txt` inside the module folder.

There is no uninstall script: before removing the module, uninstall the Android Auto updates
by hand (see the README).

## What is checked

At every push and every Monday (GitHub Actions, "Security scan"):

- every binary file matches `SHA256SUMS`, no binary file is missing from it;
- every APK is signed with the certificate listed in `.github/apk-certs.txt`;
- antivirus scan (ClamAV).

At every push (GitHub Actions, "Build module ZIP", which also makes the release):

- the binary file and certificate checks above;
- shell syntax and ShellCheck (errors stop the build);
- the symbolic-link test of the copy into Android Auto's data folder;
- `module.prop`, `update.json` and the release tag describe the same version.

On the 1st of every month (GitHub Actions, "Sources check"): the original module and the
NikGapps Android Auto addons are compared with `.github/sources.txt`; the run fails (and
GitHub sends an e-mail) when something changed or a source cannot be read. Nothing is
downloaded into the module automatically.

The binary files are byte-identical to the original module, except the files in `a12l/`,
`a13/`, `a15/` and `a17/`, which come unchanged from the NikGapps Android Auto addons of
those Android versions (see "Bundled files and where they come from" in the README). Their source code is not part of
this repository: they cannot be rebuilt here, and these checks only show that they are the
same files as their sources.

## Limits

- The copy into Android Auto's data folder runs as a shell script, not as a native program:
  if Android Auto were started again by the system in the few milliseconds of the copy, it
  could still change its folder at that moment. Only Android Auto itself (or root) can
  write there.
- Nothing here has been reviewed by the original authors.

## Reporting a problem

Open an issue in this repository. Do not report problems of this fork to the original
project.
