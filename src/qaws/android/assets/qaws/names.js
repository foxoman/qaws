// A page told that this is another browser finds in its scripts what that browser has, and not what Firefox alone
// has: many ask there, and not only for the line their server was sent. Put among the page's own scripts, and only
// while some site is told another name. That name is the engine's, tab by tab: a page that is told none is left alone.
// Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
(() => {
  const ua = navigator.userAgent, chrome = /Chrome\/(\d+)/.exec(ua), safari = !chrome && /Version\/[\d.]+.* Safari\//.test(ua);
  if (!chrome && !safari && !/Windows|Mac OS X|X11; Linux/.test(ua)) return;
  const N = Navigator.prototype;
  const say = (o, name, value) => { try { Object.defineProperty(o, name, { get() { return value; }, set: undefined, configurable: true, enumerable: true }); } catch (e) { } };
  const windows = /Windows/.test(ua), mac = /Macintosh/.test(ua), phone = /iPhone/.test(ua), android = /Android/.test(ua);
  if (!android || chrome) say(N, "platform", windows ? "Win32" : mac ? "MacIntel" : phone ? "iPhone" : android ? "Linux armv81" : "Linux x86_64");
  if (!chrome && !safari) { if (windows) say(N, "oscpu", "Windows NT 10.0; Win64; x64"); return; }
  say(N, "appVersion", ua.replace(/^Mozilla\//, ""));
  say(N, "productSub", "20030107");
  say(N, "vendor", chrome ? "Google Inc." : "Apple Computer, Inc.");
  for (const k of ["oscpu", "buildID", "taintEnabled"]) try { delete N[k]; } catch (e) { }
  if (!chrome) return;
  if (!window.chrome) window.chrome = { app: { isInstalled: false }, csi() { return {}; }, loadTimes() { return {}; } };
  if (!window.isSecureContext || "userAgentData" in navigator) return;
  const v = chrome[1], full = v + ".0.0.0";
  const brand = /Edg(A)?\//.test(ua) ? "Microsoft Edge" : /OPR\//.test(ua) ? "Opera" : "Google Chrome";
  const list = n => [{ brand: "Chromium", version: n }, { brand, version: n }, { brand: "Not_A Brand", version: n === v ? "24" : "24.0.0.0" }];
  const platform = windows ? "Windows" : android ? "Android" : /Mac OS X/.test(ua) ? "macOS" : "Linux", mobile = /Mobile/.test(ua);
  const more = { architecture: android ? "" : "x86", bitness: android ? "" : "64", formFactors: [mobile ? "Mobile" : android ? "Tablet" : "Desktop"], fullVersionList: list(full), model: "",
                 platformVersion: windows ? "15.0.0" : android ? "14.0.0" : "", uaFullVersion: full, wow64: false };
  class NavigatorUAData {
    get brands() { return list(v); }
    get mobile() { return mobile; }
    get platform() { return platform; }
    async getHighEntropyValues(l) {
      const r = this.toJSON();
      for (const k of l) if (k in more) r[k] = more[k];
      return r;
    }
    toJSON() { return { brands: list(v), mobile, platform }; }
  }
  const it = new NavigatorUAData();
  say(N, "userAgentData", it);
  if (!window.NavigatorUAData) Object.defineProperty(window, "NavigatorUAData", { value: NavigatorUAData, configurable: true, writable: true, enumerable: false });
})();
