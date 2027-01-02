# Security

## Reporting a vulnerability

Please write to sultan@foxoman.net and do not open a public issue. Describe the steps and the result. I will fix it in a new
version and credit you if you like.

Only the latest version gets fixes. Bugs in the browser engine belong to Mozilla: <https://www.mozilla.org/security/>. Qaws
gets those fixes with the next engine update, `.github/workflows/engine.yml` checks for one every night.

## Protection

| | |
|---|---|
| Pages | run in Android's isolated processes: no files, no direct network access, no camera, no access to other apps. Sites with a login get their own process |
| Permissions | are requested per site. Allow is enabled after half a second, and overlays of other apps are blocked while a prompt is open |
| URLs | pages and other apps can open only http and https URLs, no local files and no internal pages |
| Other apps | get only the action, the data and the package name of an intent from a page. No flags, no components, and never Qaws itself |
| Downloads | file names cannot hide the real type. An APK needs a confirmation before the installation |
| Passwords and addresses | are stored in one file, encrypted with AES-GCM and a key from the Android Keystore. Viewing them needs the device lock. They are hidden in screenshots, and copied passwords are cleared from the clipboard after a minute |
| Android's backup | does not include Qaws. The app's own backup does not include passwords |
| Updates | are downloaded over HTTPS. SHA-256, signature, package name and version are checked before the installer opens, and Android checks the signature again |
| The `qaws` command | is off by default, accepts only local connections, and needs a key |

## Release builds

The APK is built and signed on GitHub from the tagged commit. External parts are pinned: the actions by commit hash and
Mozilla's engine by checksum (`src/qaws/android/GECKOVIEW.sha256`). The four engine patches are in
[`tools/engine.py`](tools/engine.py) and `src/qaws/android/engine`, and the build stops if a patch no longer applies. GitHub
signs the provenance of each file:

```sh
gh attestation verify qaws-1.11.1-arm64.apk -R foxoman/qaws
```

## Known limits

- Isolated processes still talk to the engine in the app process. A bug in that interface could break the isolation, same as
  in Firefox and Chrome.
- There has been no external security audit. Reviews are welcome.
