# Qaws and your privacy

*Sultan Al Isaiee, 31 December 2026. For Qaws 1.9.0 and newer.*

**I get nothing.** Qaws has no account, no advertising, no analytics and no crash reports. I run no server for it.
I do not know who uses it, or what for.

## What stays on your device

Your tabs, spaces, history, notes, drawings, reading list, downloads and settings are files in Qaws' own folder,
which Android keeps from other apps. So are the cookies and the sign-ins of the sites you use. Clear any of them in
Settings, Privacy. Take Qaws off the device and all of it goes.

**Passwords and addresses** are kept only when you say so, encrypted with a key that never leaves the device's own key
store. They are not in Qaws' backup file. An address goes into a form only when you press it, and to that site alone.
Payment cards are never kept.

**The camera's picture**, when you scan a QR code, is read on the device and not kept. Qaws shows what the code says and
opens nothing before you press Open.

**The last seven days.** Qaws keeps a copy of your spaces, tabs, notes and settings of each of the last seven days you used
it, in the same folder, so that you can go back to one. A tab or a note you delete is in those copies until they are a
week old. Clear the archive in the Library and they are deleted at once. History is not in them.

**Why Qaws stopped.** Android keeps a short record of how each app ended. Qaws reads its own when you press Copy the
Diagnostics, and puts it on the clipboard with the rest. It is sent to nobody.

**A private space** keeps nothing once it is closed, and is in none of these copies.

**The link you copied** is offered in the bar. On Android 12 and newer Qaws asks only whether there is a link, and reads it
when you press; before that it reads the clipboard as the bar opens. It is not kept and not sent.

**A backup** is a file you ask for and put where you want. Who has that file can read what is in it.

**A file of passwords** from another browser is read once, on the device. Qaws makes no copy of it, and deletes it when
the passwords are in, if you leave that on.

**Android's own backup** gets nothing of Qaws, neither to your Google account nor to a new device set up from this one.

## What goes out, and to whom

A browser talks to the sites you open, and to what those sites use. Beyond that, Qaws itself asks these:

| When | Who is asked | What is sent | To turn it off |
|---|---|---|---|
| You type in the bar | your search engine | what is typed so far | Settings, General, Suggestions as You Type. Never in a private space |
| You search, or press Ask | the search engine or the assistant you chose | what you searched or asked | |
| A page opens | Google's list of dangerous sites, by the engine's Safe Browsing | the lists are fetched whole; now and then a few letters of a scrambled address, never the address | Settings, Privacy, Warn of Dangerous Sites |
| You put an add-on in, or it is renewed | addons.mozilla.org | which add-on | put none in |
| You turn on Secure DNS | the service you choose there: Cloudflare at first | the names of the sites you open | Settings, Privacy, Secure DNS. It is off at first |
| You type an amount of money in the bar | cdn.jsdelivr.net, twice a day at most | the question for the day's rates, not the amount | |
| You press the microphone in the bar | your device's own speech service, Google's on most | what you say | do not press it. Not every device has one |
| A page does not open, or the Wi-Fi asks for a sign-in | detectportal.firefox.com | the question whether the network lets it through | |
| You turn on Your Other Devices | the folder or the WebDAV address you give | this device's tabs, sealed with your words. Whoever carries the file cannot read it | turn it off there: the file is taken out |
| A page is translated | Mozilla, once for each language | which language is needed. The page is translated on the device | do not translate |
| A paid film plays, or you press Video on This Device | Google, by Android, the first time | the device asks for its own certificate for protected films (Widevine). The film's service is asked for the film's key each time | Settings, Privacy, Protected Video |
| You press Update the Ad List | github.com, and the lists you added | nothing but the question | do not press it |
| You made a live folder | the site it follows; GitHub or GitLab for a project | the question for its newest pages | delete the folder |
| Once a day | github.com | the question for the newest version of Qaws | Settings, About, Look for New Versions. A copy from an app store never asks |

The engine is Mozilla's GeckoView. Its telemetry and its crash reporter are off in Qaws. It asks Mozilla for lists it
needs to be safe, such as certificates that are no longer good and add-ons that do harm.

As with every request on the internet, whoever is asked sees the device's network address.

## The qaws command

Off until you turn it on. It then lets programs on the same device, and nobody else, ask Qaws for your open tabs and the
page on the screen, if they have the key you gave them. Private spaces and password boxes are out of its reach.

## What Qaws may ask Android for

| | |
|---|---|
| Camera, microphone, place | only for a site that asks, and only after you say yes to that site. The camera also when you scan a QR code, the microphone when you search by voice |
| Notifications | downloads, sound that plays on, and sites you allowed |
| Installing apps | only to open an app package you downloaded, and to renew Qaws. Not in a copy from an app store |

## Children

Qaws is a browser: it opens any site. It is not made for children, and I collect nothing from anyone of any age.

## Changes, and questions

This page changes with Qaws, and its history is public with the code:
<https://github.com/foxoman/qaws/commits/main/PRIVACY.md>. Ask me anything at
<https://github.com/foxoman/qaws/issues>, or write to sultan@foxoman.net.

---

<div dir="rtl">

# قوس وخصوصيتك

**لا يصلني شيء.** لا حساب في قوس ولا إعلانات ولا إحصاءات ولا تقارير أعطال، ولا خادم لي. لا أعرف من يستخدمه ولا فيمَ يستخدمه.

**ما يبقى على جهازك:** التبويبات والمساحات والسجل والملاحظات والرسوم وقائمة القراءة والتنزيلات والإعدادات وملفات تعريف
الارتباط، في مجلد التطبيق الذي يحجبه أندرويد عن غيره. تُحفظ كلمات المرور والعناوين بموافقتك فقط، مشفرة بمفتاح لا يغادر الجهاز، ولا تُحفظ بطاقة دفع أبدًا.
وملف كلمات المرور من متصفح آخر يُقرأ مرة واحدة على الجهاز ثم يُحذف إن أردت. ولا تأخذ نسخة أندرويد الاحتياطية شيئًا من قوس.
وصورة الكاميرا حين تمسح رمز QR تُقرأ على الجهاز ولا تُحفظ.
المساحة الخاصة لا تحتفظ بشيء بعد إغلاقها.

**ما يخرج منه:** المواقع التي تفتحها، ومحرك البحث الذي اخترته حين تبحث، وقائمة المواقع الخطرة من غوغل، وموقع إضافات
موزيلا حين تثبت إضافة، وصفحة قوس على GitHub مرة في اليوم للسؤال عن إصدار جديد، وأسعار العملات حين تكتب مبلغًا، ومجلدك أنت
إن فعّلت «أجهزتك الأخرى»، بملف مقفل بكلماتك. الجدول أعلاه يذكر كل واحدة وكيف توقفها.

للأسئلة: sultan@foxoman.net

</div>
