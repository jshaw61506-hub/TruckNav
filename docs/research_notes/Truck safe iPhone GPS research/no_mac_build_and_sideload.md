# Building and installing a native Swift/SwiftUI iPhone app with no Mac and a free Apple ID (as of Dec 2026)

Research date: 2026-12-21. 21 tool calls were used, so some items below are marked as gaps or inferences instead of being fully verified.

## Cloud macOS CI free tiers: can they produce an unsigned .ipa for $0?

### Takeaway
GitHub Actions on a **public** repo is the strongest $0 option. Standard macOS runners are free there with no minute cap, and the macos-26 image ships Xcode 26.x, with Xcode 27 in preview. Codemagic (500 free M2 minutes a month on a personal account) and Bitrise Hobby (500 shared minutes, card check required) are fallbacks. Xcode Cloud needs the paid program. An unsigned .ipa built with `CODE_SIGNING_ALLOWED=NO` and re-signed locally with Sideloadly is a well-documented pattern.

### Cited Findings
- **GitHub Actions, public repos:** Standard GitHub-hosted runners, macOS included, are free in public repositories and don't count against the included allowance. Larger runners are billed even for public repos. — [GitHub Docs: How use of GitHub Actions is measured](https://docs.github.com/en/billing/concepts/product-billing/github-actions)
- **GitHub Actions, private repos:** Billing now uses a dollar allowance instead of minutes: GitHub Free $12/month, Pro $18/month. macOS 3/4-core costs $0.062/min, against Linux 2-core at $0.006/min. — [GitHub Docs](https://docs.github.com/en/billing/concepts/product-billing/github-actions)
  - My own arithmetic: $12 / $0.062 ≈ 190 macOS minutes a month on a Free account's private repo. That is about 10–20 small builds, so it is workable but tight.
- **Older multiplier model:** Older docs and pages describe a 10x minute multiplier for macOS. This is superseded by the per-dollar model above. — [GitHub Docs (older billing page)](https://docs.github.com/en/billing/managing-billing-for-github-actions/about-billing-for-github-actions); [GitHub changelog Dec 2025 pricing update](https://github.blog/changelog/2025-12-16-coming-soon-simpler-pricing-and-a-better-experience-for-GitHub-Actions/)
- **macOS 26 runner labels:** The macOS 26 image became generally available on 2026-02-26. Labels are `macos-26` (arm64, standard), `macos-26-intel`, `macos-26-large` and `macos-26-xlarge`. — [GitHub changelog 2026-02-26](https://github.blog/changelog/2026-02-26-macos-26-is-now-generally-available-for-github-hosted-runners/)
- **Xcode versions on the image:** The base Xcode on macos-26 is Xcode 26, with several 26.x versions installed. The default was set to Xcode 26.6 on 2026-07-21, and the July 2026 image announced Xcode 27 in public preview. — [runner-images issue](https://github.com/actions/runner-images/issues/14344); [macos-26/20260729 release](https://newreleases.io/project/github/actions/runner-images/release/macos-26%2F20260729.0423)
- **macOS 26 as the default:** One source reports macOS 26 became the default macOS for GitHub Actions in Aug 2026. This is third-party (Depot), not GitHub. — [Depot changelog](https://depot.dev/changelog/2026-08-10-macos-26-default-github-actions)
- **Codemagic:** Personal accounts get 500 free macOS M2 minutes a month, reset on the 1st. This is not available on Teams, and Linux/Windows builds get no free minutes. Overage is $0.095/min on M2. — [Codemagic docs: pricing](https://docs.codemagic.io/billing/pricing/)
  - Third-party sites list a 120-minute maximum build and 1 concurrent build on the free tier. Not verified against Codemagic. — [freetier.co](https://freetier.co/directory/products/codemagic); [Toolradar](https://toolradar.com/tools/codemagic/pricing)
- **Bitrise Hobby (free):** 500 build minutes a month in one pool shared by Linux and macOS. Card verification ($0) is required to activate, and optional pay-as-you-go is capped at $15/month. The page gives no macOS machine specs. — [Bitrise Hobby plan](https://bitrise.io/hobby-plan)
- **Xcode Cloud:** Needs Apple Developer Program membership. The 25 compute hours a month are a paid-membership benefit, so it is **not usable on a free Apple ID**. Confirmed. — [Apple: Get started with Xcode Cloud](https://developer.apple.com/xcode-cloud/get-started); [Apple news: 25 hours included](https://developer.apple.com/news?id=ik9z4ll6)
- **Unsigned builds on CI:** Run `xcodebuild archive` with `CODE_SIGN_IDENTITY=""`, `CODE_SIGNING_REQUIRED=NO` and `CODE_SIGNING_ALLOWED=NO`. An Apple forums thread reports this is what made archives build on GitHub Actions. — [Apple Developer Forums 756119](https://developer.apple.com/forums/thread/756119)
- **Packaging the unsigned IPA:** Put the .app in a `Payload/` folder, zip it and rename it to .ipa. This is described specifically for installing via Sideloadly. — [DEV Community: unsigned IPA for Sideloadly](https://dev.to/oivoodoo/build-unsigned-ios-ipa-to-install-via-sideloadly-236f); [mrkai77 export-unsigned-ipa](https://awesome.ecosyste.ms/projects/github.com%2Fmrkai77%2Fexport-unsigned-ipa-files)
- **Full workflow example:** A Habr article gives a full GitHub Actions YAML on `macos-latest` that uploads the unsigned IPA as an artifact. The snippet was garbled in search results, so it is not verified. — [Habr](https://habr.com/ru/articles/1058788/)

### Inferences
- **Recommended CI route:** A public GitHub repo plus a `macos-26` job running `xcodebuild ... CODE_SIGNING_ALLOWED=NO` gives unlimited free builds with the real Xcode toolchain. This covers asset catalogs, widget extensions and everything else Xcode supports.
  - The cost is that the source code is public.
  - If the code must stay private, the private-repo allowance of about 190 macOS minutes plus Codemagic's 500 minutes is still roughly 30+ builds a month at $0.
- **Signing happens on the user's side:** Signing is not done in CI. The unsigned .ipa is downloaded and signed with the free Apple ID by Sideloadly, AltStore or SideStore. The Apple ID password never has to be stored in CI.
- **No Mac needed to edit the project:** There is no Xcode GUI, so the project should be defined in text. XcodeGen/Tuist `project.yml` or a pure SwiftPM layout can be generated on the CI runner. This avoids hand-editing `.pbxproj` on Windows. (Engineering inference, not sourced.)

### Gaps
- I did not fetch the exact list of Xcode versions in the current macos-26 image README.
- I did not confirm whether a `macos-27` image exists yet in Dec 2026.
- The concurrency limit for GitHub's free macOS runners on public repos was not checked.
- MacinCloud and MacStadium trials were not researched. Historically they are short paid trials, not a sustainable $0 option.

## Cross-compiling on Windows/Linux: xtool, Theos, Swift SDKs

### Takeaway
xtool (xtool-org/xtool, by Kabir Oberai, announced May 2025) is the leading option. It builds SwiftPM packages into iOS apps, then signs and installs them from Linux or Windows via WSL, and xtool 2.0 is in beta. It needs the user to supply an **Xcode.xip** (an Apple ID download), from which it extracts the iOS SDK. That conflicts with the Xcode license, which allows use only on Apple-branded hardware.

### Cited Findings
- **What xtool is:** A cross-platform (Linux/WSL/macOS) Xcode replacement. It builds a SwiftPM package into an iOS app, signs and installs it, and talks to Apple Developer Services. xtool 2.0 is in beta, adding hot reload, building Xcode projects, and compiling macOS apps (see PR #449). — [xtool README](https://raw.githubusercontent.com/xtool-org/xtool/HEAD/README.md)
- **xtool needs your own Xcode.xip:** xtool does not ship Apple SDKs. The user downloads Xcode.xip and xtool builds the iOS SDK from it. The setup flow is `xtool setup`, `xtool auth` (Apple ID) and `xtool sdk`, a one-time download of about 2 GB. — [Swift Forums announcement, May 8 2025](https://forums.swift.org/t/xtool-cross-platform-xcode-replacement-build-ios-apps-on-linux-and-more/79803); [byteiota guide](https://byteiota.com/xtool-build-and-deploy-ios-apps-on-linux-no-mac-needed/)
- **xtool limitations at announcement (May 2025):**
  - No Interface Builder; SwiftUI is the intended UI layer.
  - No asset catalogs; raw image files are used instead.
  - Apple-proprietary macros such as SwiftData need rebuilding.
  - App Extensions were not supported at first.
  - No integrated LLDB.
  - No App Store Connect upload.
  - `@Observable` works.

  — [Swift Forums thread](https://forums.swift.org/t/xtool-cross-platform-xcode-replacement-build-ios-apps-on-linux-and-more/79803)
- **App Extensions were added later:** The xtool releases mention "Add support for App Extensions" (#97). The docs describe adding Widget/Share extensions as products in Package.swift, listed under `extensions:` in `xtool.yml` with their own Info.plist. Entitlements go through `entitlementsPath` in xtool.yml. — [xtool releases](https://github.com/xtool-org/xtool/releases); [xtool docs search](https://docsearch.algolia.com/mcp/docs/repo/xtool-org/xtool)
- **No simulator:** There is no iOS Simulator on Linux, so a physical device connected over USB is required. — [byteiota](https://byteiota.com/xtool-build-and-deploy-ios-apps-on-linux-no-mac-needed/)
- **Free Apple ID works, with the 7-day expiry:** Reported by press coverage, not the README. — [byteiota](https://byteiota.com/xtool-build-and-deploy-ios-apps-on-linux-no-mac-needed/); [iDownloadBlog Jul 2025](https://www.idownloadblog.com/2025/07/22/xtool-cross-platform-apple-development-tool/)
- **WSL walkthrough:** A Japanese article covers iOS development on WSL with xtool. — [Zenn](https://zenn.dev/mnonamer/articles/ios-dev-on-wsl-with-xtool?locale=en)
- **Alternative: CrossCode (nab138):** A similar tool with Apple ID signing. It needs a user-provided Xcode 26 to generate the Darwin SDK. — [CrossCode GitHub](https://github.com/nab138/crosscode)
- **Licensing:** On the Swift forums, a commenter quoted Apple's license limiting SDK use to Apple-branded computers and called the approach risky. The author replied that users must accept the license themselves and could do final App Store builds on macOS CI. — [Swift Forums thread](https://forums.swift.org/t/xtool-cross-platform-xcode-replacement-build-ios-apps-on-linux-and-more/79803)

### Inferences
- **Frameworks:** Because xtool compiles against the real iOS SDK extracted from Xcode, SwiftUI, MapKit, CoreLocation and AVFoundation should link normally. They are system frameworks and need no extra toolchain support.
  - What breaks is Xcode-only *build features*: asset catalogs (.xcassets / app icon sets), storyboards, Core Data model compilation, and SwiftData/other proprietary macros.
  - Not independently confirmed per framework.
- **ActivityKit / Live Activities:** These need a WidgetKit extension. That depends on xtool's newer extension support, which is plausible but untested here.
- **xtool vs. GitHub Actions:** xtool is best for a fast edit-build-install loop on the PC over USB. GitHub Actions is more reliable for full Xcode fidelity and has no licensing grey zone, since it runs on genuine Apple hardware.

### Gaps
- I did not verify the current xtool release number or whether 2.0 is out of beta by Dec 2026.
- Theos and Swift SDK-for-iOS (`swift sdk`) cross-compilation and swift-bundler were not researched due to the tool-call budget.
- No per-framework compatibility list exists for xtool. MapKit, CoreLocation, AVFoundation and ActivityKit were not confirmed by any source.

## Sideloading from Windows with a free Apple ID (limits and auto-refresh)

### Takeaway
Two tools fit:
- **Sideloadly on Windows** to sign and install the .ipa. Free-account limits are 3 active apps, 10 App IDs per 7 days, and a 7-day expiry. Its auto-refresh daemon needs the PC on the same Wi-Fi.
- **SideStore** for refreshing on the phone without a PC. It needs a computer once, for setup through iloader and a pairing file, then refreshes on the phone over Wi-Fi with LocalDevVPN.

SideStore best matches the "PC not always on" constraint.

### Cited Findings
- **Sideloadly limits:** Free accounts can have 3 sideloaded apps on iOS 10+ and create up to 10 App IDs every 7 days. Apps expire after 7 days; paid accounts last 1 year. — [Sideloadly FAQ](https://sideloadly.io/faq)
- **Sideloadly auto-refresh:** The Sideloadly Daemon refreshes apps near expiry whenever it detects the device over USB or Wi-Fi. That requires the same network, a first USB connection, and the device screen on. — [Sideloadly FAQ](https://sideloadly.io/faq)
- **Sideloadly on Windows:** Supports Windows 7 SP1 through 11. For connection problems the FAQ recommends the web/installer iTunes over the Microsoft Store version. It claims support for "iOS 7 through iOS 27+". In-app purchases don't work on sideloaded apps. — [Sideloadly FAQ](https://sideloadly.io/faq)
- **Conflicting App ID window:** Corellium says the 10 App IDs reset every 4 days, conflicting with the 7-day figure from Sideloadly and others. — [Corellium support](https://support.corellium.com/features/apps/sideloadly); vs [Sideloadly FAQ](https://sideloadly.io/faq)
- **SideStore prerequisites:**
  - Computer needed only for the initial install (Windows 8+ OK), using the **iloader** installer.
  - iOS 15.0+ with a passcode set.
  - Wi-Fi, not cellular.
  - **LocalDevVPN** must be connected whenever installing or refreshing.

  — [SideStore docs: prerequisites](https://docs.sidestore.io/docs/installation/prerequisites)
- **SideStore on iOS 26:** Third-party guides from 2026 report it works on iOS 26 up to about 26.3–26.4, sometimes needing nightly builds. LiveContainer is used to get around the 3-app limit. These are tutorial/SEO sites, so lower confidence. — [ipswdl iOS 26 guide](https://ipswdl.com/blog/post/how-to-install-sidestore-livecontainer-on-ios-26); [iphonesoft.fr, Mar 2026](https://iphonesoft.fr/2026/03/11/guide-ios-26-installer-sidestore-livecontainer-sideloader-apps-jailbreak); [Gigazine, Jun 2026](https://www.gigazine.net/gsc_news/en/20260628-sidestore-sideloading-ios)
- **LiveContainer and the 3-app limit:** Apps inside LiveContainer don't count toward the 3-app limit. Apps installed directly by SideStore do count. — [ipswdl guide](https://ipswdl.com/blog/post/how-to-install-sidestore-livecontainer-on-ios-26)
- **JIT on iOS 26.4:** One report says iOS 26.4 may break JIT for sideloaded apps. This matters for emulators, not a normal Swift app. — [PiunikaWeb, Mar 2026](https://piunikaweb.com/2026/03/26/ios-26-4-may-break-jit-for-sideloaded-apps/)

### Inferences
- **Recommended setup for this project:**
  1. Install SideStore once from the PC with iloader.
  2. Install the app's .ipa through SideStore. It can be downloaded on the phone from the GitHub Actions artifact or a GitHub Release.
  3. Refresh weekly on the phone with LocalDevVPN on.

  This uses 2 of the 3 app slots (SideStore plus the app), and the PC is only needed for the first setup.
  - Sideloadly is the fallback, and also the simplest first-install path.
- **App ID budget:** Each app extension, such as a Live Activity widget, likely uses another App ID from the 10-per-week budget. A free account may also allow fewer App IDs and slots than a design with many extensions needs. Keep the app to one main target plus at most one widget extension.
- **AltStore/AltServer:** Its Windows refresh relies on AltServer running on the PC on the same Wi-Fi, so it fails the "PC not always on" constraint. This is from background knowledge; AltStore's site was not fetched this session.

### Gaps
- The AltStore Classic/AltServer for Windows status in 2026 was not fetched.
- Impactor and other newer signers were not researched.
- I did not verify whether SideStore works on iOS 26.5/26.6 or iOS 27 betas. Sources only cover up to about 26.4.

## Free (Personal Team) provisioning: which capabilities are allowed vs. forbidden

### Takeaway
Free Personal Teams **cannot** use Push Notifications, iCloud or Siri, and on a free account MapKit can't provide routing directions. Some capabilities look plausible but aren't verified: background location/audio (Info.plist-only background modes), local Live Activities, and App Groups. CarPlay is effectively impossible because Apple must grant the entitlement.

### Cited Findings
- **Membership tiers:** Apple's capability matrix distinguishes ADP (paid), ADEP (enterprise) and "Apple Developer" (free Apple Account). The checkmarks didn't extract, so the per-capability free column was not read. — [Apple: Supported capabilities (iOS)](https://developer.apple.com/help/account/reference/supported-capabilities-ios)
- **Maps (confirmed):** Without Program membership you can use MapKit but **cannot provide routing directions**, and uploading geolocation files in App Store Connect also needs membership. — [Apple: Supported capabilities (iOS)](https://developer.apple.com/help/account/reference/supported-capabilities-ios)
  - This is a key constraint for a GPS app. Routing must come from your own engine or a free routing API, not Apple's MKDirections. Treat any MKDirections use as at risk.
- **Push Notifications and iCloud (confirmed unavailable):** Apple DTS says Push Notifications are available only to paid programs, not free Personal Teams. Another thread says personal teams don't support Push Notifications or iCloud. — [Apple Developer Forums 718388](https://developer.apple.com/forums/thread/718388?page=1); [Apple Developer Forums search results](https://developer.apple.com/forums/thread/768748)
- **Siri (old source):** Siri is missing from Capabilities for free personal teams. This is from the Xcode 8 era (2016), so flag it as old. — [Apple Developer Forums 74156](https://developer.apple.com/forums/thread/74156)
- **DTS on Personal Teams generally:** A DTS engineer said the Personal Team feature "has significant limitations". — [Apple Developer Forums 764682](https://developer.apple.com/forums/thread/764682)
- **Free-account signing issues on iOS 26.5:** An Oct 2026 thread reports a free-account Xcode-installed app on iOS 26.5 failing with "Unable to Verify App… internet connection is required to verify trust of the developer". Developer Mode was on and ppq.apple.com was reachable. DTS directed the user to code-level support, which free accounts can't open, and there is no resolution. — [Apple Developer Forums 851228](https://developer.apple.com/forums/thread/851228)

### Inferences
- **CarPlay:** Not possible. CarPlay navigation needs an Apple-granted entitlement requested through a paid account. CarPlay is not listed in the capability page text extracted here.
- **Background location and audio:** Likely work. These are `UIBackgroundModes` in Info.plist, not provisioning-profile entitlements, so a free profile shouldn't block them. This is widely assumed but not confirmed by a source this session; test it early on device.
- **Live Activities:** `NSSupportsLiveActivities` is an Info.plist key, and *locally started and updated* Live Activities may work on a free account. *Push-updated* Live Activities need APNs, which is unavailable. Uncertain.
- **App Groups:** Needed to share data between the app and a widget/Live Activity extension. Uncertain on free teams; no source confirmed either way.

### Gaps
- I could not read Apple's free-vs-paid checkmark matrix as text. A human should open https://developer.apple.com/help/account/reference/supported-capabilities-ios in a browser to check App Groups, Background Modes and Sign in with Apple in the "Apple Developer" column.

## Developer Mode and iOS 16 to 26 changes affecting sideloading

### Takeaway
Developer Mode (iOS 16+) must be enabled under Settings > Privacy & Security > Developer Mode. Sideloading with free accounts still works on iOS 26 through SideStore and Sideloadly. There are scattered 2026 reports of trust-verification and Developer Mode problems on iOS 26.x with free accounts.

### Cited Findings
- **Developer Mode is required:** Needed on iOS 16+ for sideloaded apps, at Settings > Privacy & Security > Developer Mode. — [Sideloadly FAQ](https://sideloadly.io/faq)
- **Developer Mode toggle not showing:** Free-account users report the toggle missing. It usually appears only after a development-signed app is installed, and one commenter speculates device registration matters. — [AppleVis forum](https://www.applevis.com/forum/app-development-programming/free-developer-account-trying-put-iphone-developer-mode-crickets); [iloader issue 314](https://github.com/nab138/iloader/issues/314)
- **iOS 26.5 trust-verification failure (Oct 2026), unresolved:** — [Apple Developer Forums 851228](https://developer.apple.com/forums/thread/851228)
- **iOS 26.2/26.3 changes:** A third-party guide claims iOS 26.2 and 26.3 brought architectural changes that affected sideloading. Low confidence. — [ipswdl](https://ipswdl.com/blog/post/how-to-install-sidestore-livecontainer-on-ios-26)

### Inferences
- **Before updating iOS:** Check the SideStore and Sideloadly GitHub issues before each iOS point update. Breakage tends to show up first on x.y.0 releases and gets patched in nightly builds.

### Gaps
- No authoritative Apple statement on free-account sideloading changes in iOS 26.
- iOS 27 beta behaviour was not researched.

## Legal and licensing: Xcode/SDK terms on non-Apple hardware, Apple ID ToS risk

### Takeaway
The Xcode and Apple SDKs Agreement authorizes use only on Apple-branded hardware running macOS. So extracting the SDK from Xcode.xip for xtool on Windows/WSL is outside the license, a contractual risk to the Apple account rather than a likely legal action for personal use. Building on GitHub/Codemagic macOS runners, which are Apple hardware, avoids the issue.

### Cited Findings
- **License wording:** The Xcode license says the software is authorized only for execution on an Apple-branded product running macOS. A third-party copy adds that users are prohibited from separately using the Apple SDKs on non-Apple hardware. — [Apple Xcode SLA PDF](https://apple.com.cn/legal/sla/docs/xcode.pdf); [Scribd copy (third-party)](https://www.scribd.com/document/679073426/xcode-apple)
- **Restriction is long-standing:** It dates back to at least 2011. — [Apple Developer Forums 114179](https://developer.apple.com/forums/thread/114179)
- **Risk noted for xtool:** A Swift Forums commenter flagged the risk, including Apple terminating developer accounts. — [Swift Forums xtool thread](https://forums.swift.org/t/xtool-cross-platform-xcode-replacement-build-ios-apps-on-linux-and-more/79803)
- **Second Apple ID recommended:** Some guides suggest a secondary Apple ID for sideloading. — [ipswdl](https://ipswdl.com/blog/post/how-to-install-sidestore-livecontainer-on-ios-26)

### Inferences
- **Ranked by reliability and licensing for this project:**
  1. **GitHub Actions** (public repo, `macos-26`, unsigned IPA), then **SideStore** for install and refresh on the phone, with **Sideloadly** for first install and fallback. Most reliable, full Xcode, license-clean.
  2. **Codemagic** free 500 M2 minutes as backup CI, or the main CI if the code must be private.
  3. **xtool on WSL:** fastest local loop, but there's the license grey area, no asset catalogs, and extension support is newer. Best as an optional dev convenience.
  4. **Bitrise Hobby:** 500 minutes but needs a card.

  Xcode Cloud and MacinCloud are not viable at $0 on a free account.
- **Apple ID risk:** Signing with third-party tools (Sideloadly, SideStore, xtool) sends Apple ID credentials or tokens through those tools. Use a dedicated secondary Apple ID.

### Gaps
- I did not fetch Apple's current official Xcode SLA page on apple.com directly; the cited PDF is on apple.com.cn.
- Apple Media Services / Apple ID ToS wording on third-party signing tools was not found.
