<div align="center">

# ViaGlance

**See which websites and Mac apps connect directly and which use a proxy.**

[**Download for macOS ↓**](https://github.com/wvlgh0220/ViaGlance/releases/download/v1.4.0/ViaGlance-1.4-macOS-universal.zip) · [Release notes & checksum](https://github.com/wvlgh0220/ViaGlance/releases/latest) · [Quick start](docs/QuickStart.txt)

macOS 13+ · Apple silicon and Intel · English and Simplified Chinese

</div>

![ViaGlance Live view with pinned sites, per-app routes, masked example addresses and a throughput chart](docs/images/live.png)

*Screenshots use simulated connections. The download is ad hoc signed and has not been notarized by Apple. macOS or your organization may block it. You can also [build from source](#build-from-source).*

## One browser, two routes

An IP lookup page tells you which address that page saw. A different tab in the same browser may take a different route. ViaGlance uses local Clash Verge Rev records to show the route for each connection it observes.

- **Inspect a site.** Open **Live**, reload the site and search for its name, domain or app. Expand the row to see related hosts, the observed route, traffic and time. Click the star to keep the service at the top.
- **Check before you sign in.** In **Route Check**, click **Check** beside a service, or use **Select Pins** and **Check Selected**. Each row keeps its own result and time.
- **Compare public addresses.** In **Settings → Verify IP**, save the global IP you expect. Choose **Refresh All** after changing networks. A match requires both global check services to report the full expected address.

![Route Check with individual and batch checks, illustrated with simulated data](docs/images/check.png)

## Get started

1. Download the universal ZIP, extract it and open **ViaGlance.app**. Close the window to quit.
2. The app follows your Mac’s preferred language on first launch. Choose **Settings → Language** to switch immediately. Your choice stays on this Mac.
3. With compatible **Clash Verge Rev** running, visit a site and look for its activity in **Live**. In **Basic mode**, use **Refresh All** for public IPs and response times. You can also watch total interface throughput.

| What you see | How to read it |
| --- | --- |
| Relay | The selected hop. Its city can differ from the public exit location. Existing connections can keep using an earlier hop. |
| Route | The path reported for an observed connection. Per-site views and preflight checks need access to a compatible local Clash Verge Rev service. |
| Estimated exit IP | An inference from matching public checks on that route. A site’s own server logs are unavailable to ViaGlance. Missing or conflicting evidence leaves the estimate unverified. |
| Route Check | An encrypted connection to a representative service domain, without browser cookies or a sign-in. An app, login, upload or another subdomain may use a different path. |
| Chart and timing | Total throughput over 60 seconds and the fastest valid HTTPS response in each check group, including connection setup. |

ViaGlance is a read-only companion. It does not configure a proxy, change subscriptions, switch nodes or block traffic. Short-lived connections, cached responses and traffic outside Clash may be missing.

## Privacy

- Recent connections stay in memory for three minutes by default. Quitting clears them. Preferences, pins and a digest of the expected IP stay on this Mac.
- The eye button or **⌘⇧H** masks the middle two IPv4 sections by default. **Settings → Privacy** offers full masking. Review visible apps and domains before sharing a screenshot.
- Public checks contact myip.ipip.net, ip.3322.net, api.ipify.org and www.cloudflare.com. You can disable the extra ipwho.is city lookup. IP locations are approximate.
- Each contacted service sees the source address of its own connection. ViaGlance does not send your activity list, expected IP or subscription to check services. Wi-Fi name access is optional.

<details>
<summary>View language and privacy controls</summary>

![Language menu, masking options and network privacy controls](docs/images/privacy.png)

</details>

## Build from source

Run these commands at the repository root on a Mac with Xcode installed.

```sh
./test.sh
./build.sh
open build/ViaGlance.app
```

The build uses SwiftUI, AppKit and the system libcurl. The test suite runs offline with simulated data. The universal binary has been tested on Apple silicon. Intel hardware testing is still pending.

## Feedback

[Open an issue](https://github.com/wvlgh0220/ViaGlance/issues/new/choose) with your macOS version, the app version and steps to reproduce the problem. Keep IPs, account information, subscriptions and raw connection logs private.

If ViaGlance helps you understand your network, a **Star** helps others find it. To hear about new versions, choose **Watch → Custom → Releases**.
