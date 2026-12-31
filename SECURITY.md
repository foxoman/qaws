# Security

Found a way to make Qaws do harm? Please write to sultan@foxoman.net, not in a public issue. Say what you did and what
happened. I mend it in a new version, and name you there if you like.

The newest version is the one I mend. Mistakes in the engine that draws the pages belong to Mozilla:
<https://www.mozilla.org/security/>. Qaws gets what they mend with the next engine: GitHub looks for one each night
(`.github/workflows/engine.yml`).

## What stands between a page and you

| | |
|---|---|
| The page | runs in one of Android's isolated processes: no files, no network of its own, no camera, no other app. Sites you sign in to have a process of their own |
| What it asks for | is asked of you, one site at a time. The answer waits half a second, and nothing of another app's lies over the question |
| Addresses | a page, or another app, opens pages of the web and nothing else: no file of the device's, no page of the engine's own |
| Other apps | get from a page what to do, an address, and the app's name. Never flags, parts of an app, or Qaws itself |
| Downloads | keep an honest name. An app asks before it is installed |
| Passwords and addresses | one file, AES-GCM, its key in the device's key store. Behind your finger or code to look at, locked as you leave, not in screenshots, the clipboard cleared after a minute |
| Android's backup | gets nothing. Qaws's own backup leaves passwords out |
| A new version | comes over HTTPS; its SHA-256, its signature, its name and its number are looked at before Android is given it, and Android looks at the signature again |
| The `qaws` command | is off until you turn it on, answers this device alone, and only with the key |

## What a release is made from

The APK is built at GitHub from the commit with its tag, and signed there. What the build takes from elsewhere is named by
its fingerprint: the actions it runs, Mozilla's engine (`src/qaws/android/GECKOVIEW.sha256`). Four changes are made to
that engine, all of them in [`tools/engine.py`](tools/engine.py) and the folder beside it, and a newer engine they do not
fit stops the build. GitHub signs a statement of what each file was made from:

```sh
gh attestation verify qaws-1.9.1-arm64.apk -R foxoman/qaws
```

## What I know is not there

- Android's isolated processes have no camera and no files, but they share the engine: a mistake in the part that speaks
  with them is a mistake in the wall. It is the same wall as in Firefox and Chrome.
- One person writes this. Nobody has been paid to attack it. If you would like to, you are welcome.
