<div align="center">

# ViaGlance

**Which sites go through your proxy? Which connect directly?**

[**Download for Windows**](https://github.com/wvlgh0220/ViaGlance/releases/download/v1.5.0/ViaGlance-1.5-Windows.zip) · [**Download for Mac**](https://github.com/wvlgh0220/ViaGlance/releases/download/v1.5.0/ViaGlance-1.4-macOS-universal.zip) · [Illustrated guide](docs/Guide.md) · [Release notes and checksums](https://github.com/wvlgh0220/ViaGlance/releases/tag/v1.5.0)

Windows 10/11 and macOS 13+ · English and Simplified Chinese

</div>

Two tabs in the same browser can use different public IPs. ViaGlance shows which apps and sites go direct or use a proxy, then estimates the exit IP for each observed route.

**No proxy required for basic checks.** See your public IPs, live traffic and HTTPS response times. A compatible local client adds per-site routes and individual checks for 32 services.

[First launch](#get-your-first-result) · [Do I need Clash?](#do-i-need-clash) · [Common tasks](#what-would-you-like-to-check) · [Troubleshooting](docs/Guide.md#troubleshooting)

![ViaGlance on Windows showing ChatGPT and Google Gemini on a proxy, Douyin and RedNote on direct connections, and a live traffic chart](docs/images/windows-live.png)

*Example with simulated traffic. In the Chrome rows, Douyin goes direct while Google Gemini uses a proxy. A single IP lookup in another tab would miss that difference.*

## Get your first result

| Choose your build | Requirements | After downloading |
| --- | --- | --- |
| [Windows 1.5 ZIP](https://github.com/wvlgh0220/ViaGlance/releases/download/v1.5.0/ViaGlance-1.5-Windows.zip) | Windows 10 or 11 with .NET Framework 4.8 or later | Extract the ZIP and open `ViaGlance.exe`. No installer or admin rights required. |
| [Mac 1.4 ZIP](https://github.com/wvlgh0220/ViaGlance/releases/download/v1.5.0/ViaGlance-1.4-macOS-universal.zip) | macOS 13 or later on Apple silicon or Intel | Extract the ZIP and open `ViaGlance.app`. The same download works on both chips. |

1. Open **Live**. To change languages, go to **Settings → Language** and choose English, Simplified Chinese or System.
2. Click **Refresh** on Windows or **Refresh All** on Mac. Wait for the check time to update.
3. Read the **China** and **Global** cards. Each group asks two services which public IP they see. The groups can show the same address. Their names identify the check services.
4. Load a page or start a download. The blue line shows download traffic and the green line shows upload traffic over the last minute. Near-zero traffic is normal when the computer is idle.

**Seeing Basic mode?** Public IP checks and the graph already work. To see a row for a specific site, follow the connection instructions below.

The Windows executable is unsigned. The Mac app is locally signed and has not been notarized by Apple. If your device blocks a download, follow its security policy. [Build instructions](#build-from-source) are available for both platforms.

## Do I need Clash?

| Your setup | Public IPs and traffic | Routes by site and app |
| --- | --- | --- |
| No proxy, a system proxy, or a VPN | Yes, using ViaGlance’s network path | Requires compatible local connection records |
| A browser-only proxy extension | Yes, but the browser may use a different IP | The extension alone cannot supply the records |
| Windows with a compatible Clash or Mihomo controller | Yes | Connect it in **Settings** |
| Mac with a compatible Clash Verge Rev service | Yes | ViaGlance connects automatically when the service is accessible |

**Windows** — In **Settings → Local Clash controller**, enter the HTTP controller port shown in your client. Enter the session key if required, then click **Connect**. Use the controller port on `127.0.0.1`. The mixed proxy port handles web traffic and cannot supply connection records. [See the setup screen](docs/Guide.md#windows-connection)

**Mac** — Start Clash Verge Rev and open **Live** in ViaGlance. Reload a site that goes through the client. If the list stays empty, [check the Mac connection](docs/Guide.md#mac-connection).

ViaGlance reads connection records. It does not install a proxy, change your rules, switch nodes or block traffic.

## What would you like to check?

| Goal | What to do | What to look for |
| --- | --- | --- |
| See the route for a site you just opened | Go to **Live**, reload the page and search its domain. Select the site name. | The source app, related hosts, observed route, traffic and activity time. |
| Test ChatGPT before signing in | Open **Route Check** and click **Check** beside ChatGPT. No checkbox needed. | The route for `chatgpt.com`, an estimated exit IP when available, and the check time. |
| Watch several favorites | Star services, then use **Select pins → Check selected** in **Route Check**. [Reorder your pins](docs/Guide.md#pin-your-favorites). | Pinned services stay at the top. **Retest** updates one service and keeps the other rows. |
| Confirm an expected IP after a network change | Save the full address in **Settings** and refresh. [See the steps](docs/Guide.md#verify-an-expected-ip). | **Match** or **IP match** means both global checks returned the expected address. |
| Investigate a slow connection | Compare the graph with the response times next to it. | The graph measures current traffic. The times include HTTPS connection setup and the check service’s response. |
| Share a screenshot | Select full masking in **Settings**, then click **Hide IP**. | Check that you also want the visible app names and domains to be public. |

![Windows Route Check with individual Check and Retest buttons, selected services and independent check times](docs/images/windows-checks.png)

**How reliable is the IP beside a site?** The route comes from an observed connection. The address is an estimate from public checks on a matching route. Only the destination can confirm what its own server saw. A relay in Tokyo can lead to a US exit, and a login or upload can use a different domain from the page you checked.

[Compare two tabs step by step](docs/Guide.md#compare-two-sites-in-one-browser) · [Browse the 32 services](docs/Guide.md#built-in-services) · [Understand the results](docs/Guide.md#read-the-results) · [Troubleshoot missing data](docs/Guide.md#troubleshooting)

<details>
<summary><strong>See the Mac interface</strong></summary>

![Live on macOS showing pinned services, observed routes and masked exit IP estimates](docs/images/live.png)

![Route Check on macOS with individual results](docs/images/check.png)

</details>

## Shortcuts and privacy

| Action | Windows | Mac |
| --- | --- | --- |
| Refresh public IPs | Ctrl+R | ⌘R |
| Hide or show addresses | Ctrl+Shift+H | ⌘⇧H |
| Stop monitoring | Close the window | Close the window |

Recent connections stay in memory for three minutes by default and clear when you quit. Pins, preferences and a digest of the expected IP stay on your computer. Each check service sees the source address of its own request. [See which services are contacted and when](docs/Guide.md#privacy-and-network-requests).

## Build from source

Run the commands from the repository root. People using the ready-made ZIPs can skip this section.

### Windows

Install Visual Studio Build Tools with the .NET desktop build tools and the .NET Framework 4.8 targeting pack. In PowerShell, run

```powershell
./windows/build.ps1 -Test
```

The script builds the portable WPF app, runs offline tests with a local test controller and renders two window sizes. Look in `windows/out` for the executable and `windows/reports` for screenshots. The [Windows release checks](https://github.com/wvlgh0220/ViaGlance/actions/runs/53091533444) also tested public IP providers separately. Live integration with a configured Windows Clash client still needs verification.

### macOS

Install Xcode, then run

```sh
./test.sh
./build.sh
open build/ViaGlance.app
```

The Mac app uses SwiftUI, AppKit and system libcurl. The universal build has been tested on Apple silicon. Intel hardware testing is pending.

## Feedback

[Report a problem or suggest a feature](https://github.com/wvlgh0220/ViaGlance/issues/new/choose). Include your operating system, app version, connection mode and the steps that led to the result. Remove real IPs, credentials, controller keys, subscription links and raw connection logs.

If ViaGlance helped you figure out a route, a **Star** helps others find the project. To receive new version notifications, choose **Watch → Custom → Releases**.
