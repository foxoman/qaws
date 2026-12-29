# Qaws in the stores

What each store asks, answered. The texts are in `fastlane/metadata/android` (English and Arabic), the pictures beside
them in `images`. What the rules said on 27 December 2026; look again before you send.

## Google Play

| | |
|---|---|
| Package | `net.foxoman.qaws` |
| File | `STORE=1 sh tools/build-apk.sh`: `build/qaws-VERSION-play.aab`, also beside each release at GitHub |
| Target | Android 16 (API 36), as new apps must since 31 August 2026. From Android 8 on |
| Memory pages | every library is laid out for 16 KB pages |
| Category | Communication |
| Price, ads | free, contains no ads |
| Privacy policy | <https://github.com/foxoman/qaws/blob/main/PRIVACY.md> |
| Contact | sultan@foxoman.net, <https://www.foxoman.net> |

**The key.** In *App signing* choose *Use your own key* the first time and give the key Qaws is signed with. A copy from
Play and one from GitHub are then the same app, and either installs over the other. With a key made by Google, whoever
has the one from GitHub must take it off first, and loses what is in it (a backup brings it back). The choice cannot be
changed later without a new key for everybody. Google's page says how: it gives a small tool that encrypts a key from a
keystore, which these two lines make of the two files:

```sh
openssl x509 -inform DER -in debug-cert.der -out cert.pem
openssl pkcs12 -export -name qaws -inkey debug-key.pem -in cert.pem -out qaws.p12
```

**A personal account** opened after 13 November 2023 has to run a closed test first: 12 people, 14 days in a row
([the rule](https://support.google.com/googleplay/android-developer/answer/14151465)). Ask 20, some always leave.

### App content, as I answer it

- **App access:** all of it is there without signing in.
- **Ads:** none.
- **Content rating:** *Utility*, and yes to *is a web browser or search engine*. It gives access to the open web, so
  expect the older ages.
- **Target audience:** 18 and over. Do not add children: a browser opens any site.
- **News, health, finance, government:** no.
- **Data safety:** no data collected, no data shared. What the person sends to sites by browsing is not the app
  collecting it. Data is encrypted on its way: yes. A way to ask for deletion: not needed, nothing leaves the device.
  Leave *Location* out: a site asks for it, not Qaws.
- **Foreground services:** each needs a line and a short film of the screen
  ([the form](https://support.google.com/googleplay/android-developer/answer/13392821)).

  | Type | What to write | What to film |
  |---|---|---|
  | Media playback | Sound or video the person started in a web page goes on when they leave the app or turn the screen off. The notification pauses and stops it. | Play a sound in a page, press Home, use the notification |
  | Data sync | A download the person started goes on when they leave the app. The notification shows how far it is; it ends with the download. | Start a large download, press Home, show the notification until it is done |

- **Permissions:** camera, microphone and location are asked for only when a site wants them, after Qaws has asked the
  person about that site. The camera also when the person scans a QR code: its picture is read on the device and not kept.
  None is used in the background. The copy for Play does not ask to install packages, and does
  not renew itself.

### Pictures

| | Size | Where |
|---|---|---|
| Icon | 512 x 512, PNG | `images/icon.png` |
| Feature graphic | 1024 x 500, no transparency | `images/featureGraphic.png` |
| Tablet, 10 inch | 2560 x 1600 | `images/tenInchScreenshots` |
| Tablet, 7 inch | 1920 x 1200 | `images/sevenInchScreenshots` |
| Phone | 1080 x 1920 | `images/phoneScreenshots` |

They are Qaws itself on Android, showing pages of my own (`tests/android/site/show`): no other site's name or picture.

## The others

The APK for them: `STORE=apk sh tools/build-apk.sh`, `build/qaws-VERSION-store.apk`. It is signed with the same key, so it
and the one from GitHub install over each other.

- **Huawei AppGallery.** The APK as it is: Qaws needs nothing of Google's to run. It asks for the privacy policy, for
  what each permission is for (the lines above), and may ask you to show that the app is yours.
- **Samsung Galaxy Store, Amazon Appstore.** The APK, the same texts and pictures.
- **F-Droid.** Not as it is: GeckoView comes built from Mozilla, and F-Droid builds everything itself.
- **Obtainium** needs nothing: it follows the releases at GitHub by the repository's address.

**The copy from GitHub, too.** Google asks every developer to say who they are and to register the names of their apps, also
those given out without a store: since 30 September 2026 it is looked at in Brazil, Indonesia, Singapore and Thailand,
for apps from stores that take part first, and from 2027 everywhere on devices with Google's services. An app that is not
registered can then only be installed by a longer way. It is done once, in the Android Developer Console or the Play
Console, with the key's certificate: [what Google asks](https://developer.android.com/developer-verification).

I have not sent Qaws to any of them yet: what they ask on the way may be more than this.

## Before each release

1. `nimble test`, `python3 tools/words.py`, `python3 tools/release.py --check`.
2. The version's file in `fastlane/metadata/android/*/changelogs`, named by its number: 1.3.0 is `10300`.
3. `python3 tests/android/try.py build/qaws-VERSION-x86_64.apk`, on an emulator or a device.
4. `git push origin main --tags`. When the release is there, its `.aab` goes to Play, the store APK to the others.
