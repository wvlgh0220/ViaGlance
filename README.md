<div align="center">

# ViaGlance

**See how each app and website connects to the internet.**

[**Download for Windows**](https://github.com/wvlgh0220/ViaGlance/releases/download/v1.5.0/ViaGlance-1.5-Windows.zip) · [**Download for Mac**](https://github.com/wvlgh0220/ViaGlance/releases/download/v1.5.0/ViaGlance-1.4-macOS-universal.zip) · [Release notes and checksums](https://github.com/wvlgh0220/ViaGlance/releases/latest)

English and Simplified Chinese · Live traffic · Individual route checks

</div>

![ViaGlance for Windows with simulated activity, pinned sites and masked addresses](docs/images/windows-live.png)

## Get started

| Platform | Requirements | First run |
| --- | --- | --- |
| [Windows 1.5](windows/QuickStart.txt) | Windows 10 or 11 with Microsoft .NET Framework 4.8 or later | Extract the ZIP and open **ViaGlance.exe**. No installer or administrator rights required. |
| [macOS 1.4](docs/QuickStart.txt) | macOS 13 or later on Apple silicon or Intel | Extract the ZIP and open **ViaGlance.app**. |

Choose **Settings → Language** to switch languages. ViaGlance follows your system preference by default.

The Windows executable is unsigned. The Mac app is ad hoc signed and has not been notarized by Apple. Follow your device policy if a download is blocked. Both versions can also be [built from source](#build-from-source).

## One browser, two routes

An IP lookup page shows the address that page saw. Another tab may take a different route. ViaGlance brings public IP checks and your local connection records together in one window.

1. **Inspect a site.** Open **Live**, reload the site and search for a domain, service or app. Select the site name to see related hosts, its observed route and traffic. Star a service to pin it.
2. **Check before you sign in.** In **Route Check**, check a single built-in service or select several. Each row keeps its own result and time. Checks establish an encrypted connection to a representative domain without browser cookies or a sign-in.
3. **Compare public addresses.** Save your expected global address in **Settings**, then refresh. Both global check providers must agree with the complete address for a match.

| Mode | What you can see |
| --- | --- |
| Basic | Interface throughput, manual public IP checks and HTTPS response times. No proxy required. |
| Connected | Recent sites, source applications, observed routes, per-site IP estimates, service checks and automatic public IP checks. |

**Windows setup** — In Settings, use your compatible client's existing HTTP controller port on 127.0.0.1 and the session key if required. The proxy and controller ports serve different purposes. The controller key stays in memory for this session. [Windows guide](windows/QuickStart.txt)

**Mac setup** — ViaGlance automatically uses a compatible local Clash Verge Rev service through the current user's Unix socket. [Mac guide](docs/QuickStart.txt)

<details>
<summary>See Route Check on Windows and the Mac interface</summary>

![Windows Route Check with example services](docs/images/windows-checks.png)
![Mac Live view with example addresses](docs/images/live.png)
![Mac Route Check](docs/images/check.png)
![Mac settings](docs/images/privacy.png)

</details>

All screenshots show simulated data.

## Understanding the results

- The **relay** is an intermediate hop. Its city can differ from the public exit location. Older connections can still use an earlier hop.
- **Routes** come from observed local connections. The **estimated IP** comes from matching checks on the same path. ViaGlance cannot read the site's server logs or identify a specific browser tab.
- A login, upload, desktop app or another subdomain can take a different path. Cached responses, short-lived connections and traffic outside Clash may be absent.
- The chart shows total throughput over the last minute. Response times include connection setup and the fastest successful HTTPS response in each group.

ViaGlance is read-only. It does not provide a proxy, change subscriptions, switch nodes or block other applications.

## Privacy

Recent connections stay in memory for three minutes by default. Quitting clears them. Preferences, pins and a digest of the expected IP stay on your computer. Masking hides the middle IPv4 sections by default. Choose full masking before sharing screenshots and review visible app and domain names.

Public IP checks contact myip.ipip.net, ip.3322.net, api.ipify.org and www.cloudflare.com. You can disable the additional ipwho.is city lookup. Each contacted service sees the source address of its own connection. Locations are approximate. ViaGlance does not send your browsing list or subscription to check providers.

## Build from source

### Windows

Use PowerShell with Visual Studio Build Tools, the .NET desktop build tools and the .NET Framework 4.8 targeting pack installed.

```powershell
./windows/build.ps1 -Test
```

The script builds a portable WPF app, runs offline checks with a loopback test controller, and renders the interface at two window sizes. Find the app in `windows/out` and the screenshots in `windows/reports`. Hosted Windows tests use simulated data. Live Windows Clash integration still needs testing on a configured PC.

### macOS

With Xcode installed, run the following at the repository root.

```sh
./test.sh
./build.sh
open build/ViaGlance.app
```

The Mac app uses SwiftUI, AppKit and the system libcurl. The universal build has been tested on Apple silicon. Intel hardware testing is pending.

## Feedback

[Open an issue](https://github.com/wvlgh0220/ViaGlance/issues/new/choose) with your operating system, app version and steps to reproduce the problem. Please keep IPs, account information, controller keys, subscription links and raw connection logs private.

If ViaGlance helps you understand your network, a **Star** helps others find it. To hear about new versions, choose **Watch → Custom → Releases**.
