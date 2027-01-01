# Qaws and your privacy

*Sultan Al Isaiee, 1 January 2027. For Qaws 1.10.0 and newer.*

**Qaws sends me nothing.** It has no account, no ads, no analytics and no crash reports, and I run no server for it. I do
not know who uses it or which sites they open.

## What stays on your device

Tabs, spaces, history, notes, drawings, the reading list and the settings are files in Qaws' own folder, which Android
protects from other apps. The cookies and sign-ins of websites are there too. You can delete each of them in Settings,
Privacy. Uninstalling Qaws deletes everything.

- **Passwords and addresses** are saved only if you agree. They are encrypted with a key from the device's key store and
  are not part of a Qaws backup file. An address is filled in only when you tap it. Payment cards are never saved.
- **The camera picture** is read on the device when you scan a QR code, and is not saved. Qaws shows the content of the
  code and opens it only when you tap Open.
- **Daily copies.** Qaws keeps a copy of your spaces, tabs, notes and settings for each of the last seven days you used it,
  so you can restore an earlier day. A tab or note you delete stays in these copies for up to a week. Clearing the
  archive in the Library deletes them immediately. History is not included.
- **Crash information.** Android keeps a short record of how each app ended. Qaws reads its own record when you open
  Report a Problem or tap Copy Diagnostics. You see the text before you send it, and Qaws does not send it by itself.
- **Private spaces** are deleted when you close them and are not part of any copy.
- **The link you copied** is offered in the command bar. On Android 12 and newer Qaws asks Android only if there is a link,
  and reads it when you tap it. On older versions it reads the clipboard when the command bar opens. It is not saved or
  sent.
- **A backup** is a file that you create and store where you want. Anyone who has the file can read it.
- **A password file** from another browser is read on the device. Qaws does not copy it, and deletes it after the import
  if you leave that option on.
- **Files you drag onto a page** are given to that page only. Qaws does not keep them.
- **Android's backup** does not include any Qaws data.

## Connections

A browser connects to the sites you open and to the servers these sites use. Apart from that, Qaws and its engine contact
only the servers in this table. The same list is in the app, with the current state of each one: Settings, Privacy, Qaws
Connections.

| When | Server | What is sent | How to turn it off |
|---|---|---|---|
| Once a day | github.com | a request for the newest version of Qaws | use a version from an app store, which does not check |
| While you browse | Google Safe Browsing, by the engine | the lists are downloaded. If an address could be on a list, the first part of its hash is sent, never the address | Settings, Privacy, Warn About Dangerous Sites |
| From time to time | Mozilla, by the engine (firefox.settings.services.mozilla.com, cdn.mozilla.net) | a request for the lists of revoked certificates, blocked add-ons and trackers | - |
| You type in the command bar | your search engine | what you have typed so far | Settings, General, Search Suggestions. Off in private spaces |
| You type in the command bar, or links are on a page | the site you will probably open next | only a connection, no page is requested | Settings, Speed, Preconnect to Links |
| You search or tap Ask About This Page | the search engine or assistant you chose | your search words, or the page address or selected text with your question | do not use it |
| You install or update an add-on | addons.mozilla.org | the name of the add-on | do not use it |
| You turn on Secure DNS | the service you choose, Cloudflare by default | the names of the sites you open | Settings, Privacy, Secure DNS. Off by default |
| You type an amount of money in the command bar | cdn.jsdelivr.net, at most twice a day | a request for the exchange rates. The amount is not sent | do not use it |
| You tap the microphone in the command bar | the speech service of your device, on most devices from Google | your voice | do not use it |
| You tap Search for This Image | lens.google.com | the address of the image | do not use it |
| A page does not open | detectportal.firefox.com | a request to find out if the Wi-Fi asks you to sign in | - |
| You turn on Your Other Devices | the folder or WebDAV server you choose | the tabs of this device, encrypted with your passphrase. The owner of the server cannot read them | turn it off on the same page. This also deletes the file |
| You translate a page | Mozilla, once per language | which language file is needed. The page is translated on the device | do not use it |
| You play a protected film or open Video on This Device | Google, by Android, the first time | a request for a Widevine certificate for this device | Settings, Privacy, DRM Video |
| You tap Update Block List | raw.githubusercontent.com and the lists you added | a request for the lists | do not use it |
| Every 30 minutes, if you have a live folder | the site it follows | a request for its newest pages | delete the folder |

The engine is Mozilla's GeckoView. In Qaws its telemetry and crash reporter are turned off, and it does not ask Mozilla for
the country of your device or Google about the files you download.

Every server you connect to sees the network address (IP) of your device. This is the same for every request on the
internet.

## The qaws command

Off by default. If you turn it on, programs on the same device that have the key can read your open tabs and the visible
page. Private spaces and password fields are not accessible.

## Android permissions

| Permission | Used for |
|---|---|
| Camera, microphone, location | sites that ask for it, after you allow it for that site. The camera also for QR codes, the microphone for voice search |
| Notifications | downloads, media playback and sites you allowed |
| Install apps | opening an app package you downloaded, and updating Qaws. Not in versions from an app store |

## Children

Qaws can open any website and is not made for children. It collects no data from anyone.

## Changes and questions

The history of this page is public: <https://github.com/foxoman/qaws/commits/main/PRIVACY.md>. For questions, open an issue
at <https://github.com/foxoman/qaws/issues> or write to sultan@foxoman.net.

---

<div dir="rtl">

# قوس وخصوصيتك

**لا يرسل قوس إليّ شيئًا.** ليس فيه حساب ولا إعلانات ولا إحصاءات ولا تقارير أعطال، وليس لي خادم له. لا أعرف من يستخدمه ولا أي المواقع يفتح.

**ما يبقى على جهازك:** التبويبات والمساحات والسجل والملاحظات والرسوم وقائمة القراءة والإعدادات وملفات تعريف الارتباط، في مجلد
قوس الذي يحميه أندرويد من التطبيقات الأخرى. تُحفظ كلمات المرور والعناوين بموافقتك فقط، مشفرة بمفتاح من الجهاز، ولا تُحفظ بطاقات الدفع أبدًا.
ملف كلمات المرور من متصفح آخر يُقرأ على الجهاز ثم يُحذف إن أردت. والملفات التي تسحبها إلى صفحة تصل إلى تلك الصفحة وحدها.
صورة الكاميرا عند مسح رمز QR لا تُحفظ. المساحة الخاصة تُحذف عند إغلاقها. والنسخ الاحتياطي في أندرويد لا يشمل بيانات قوس.

**الاتصالات:** غير المواقع التي تفتحها، يتصل قوس ومحركه بالخوادم المذكورة في الجدول أعلاه فقط، مثل GitHub مرة في اليوم للسؤال
عن إصدار جديد، وقوائم غوغل للمواقع الخطرة، وقوائم موزيلا للشهادات الملغاة، ومحرك بحثك عند الكتابة إن فعّلت الاقتراحات.
تجد القائمة كاملة بالعربية، ومعها حالة كل اتصال، في الإعدادات، الخصوصية، «اتصالات قوس».

**الإبلاغ عن مشكلة:** ترى النص كاملًا قبل إرساله، ولا يرسله قوس من نفسه.

للأسئلة: sultan@foxoman.net

</div>
