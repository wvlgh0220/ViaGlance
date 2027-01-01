# ViaGlance user guide

[Download Windows or Mac](https://github.com/wvlgh0220/ViaGlance/releases/tag/v1.5.0) · [Project home](../README.md) · [Troubleshooting](#troubleshooting)

This guide covers **Windows 1.5** and **Mac 1.4**. Screenshots show simulated connections and sample addresses. Your routes depend on your network and proxy rules.

| I want to… | Start here |
| --- | --- |
| Check my IP without setting up a proxy | [First launch](#first-launch) |
| See connections from Chrome or a desktop app | [Windows setup](#windows-connection) or [Mac setup](#mac-connection) |
| Understand why two tabs show different IPs | [Compare two sites](#compare-two-sites-in-one-browser) |
| Test a service before opening a browser | [Route Check](#test-before-opening-a-site) |
| Keep favorite sites visible | [Pins and custom domains](#pin-your-favorites) |
| Check that my exit IP stayed the same | [Expected IP](#verify-an-expected-ip) |
| Interpret a result or a slow graph | [Result labels](#read-the-results) and [traffic chart](#read-the-traffic-chart) |
| Hide private details or see what is stored | [Privacy and network requests](#privacy-and-network-requests) |

## First launch

1. Choose the ZIP for your operating system on the [release page](https://github.com/wvlgh0220/ViaGlance/releases/tag/v1.5.0). The files named **Source code** are for developers.
2. **Windows** users can right-click the ZIP, choose **Extract All**, then open `ViaGlance.exe`. **Mac** users can double-click the ZIP and open `ViaGlance.app` from the extracted folder.
3. Choose **Settings → Language**. The globe marks the language control on Mac. Windows lists it at the top of Settings. The choice takes effect immediately and is saved locally.
4. Return to **Live**. Press **Ctrl+R** on Windows or **⌘R** on Mac. The checks contact external IP services. See [the list of providers](#privacy-and-network-requests) if you want to review them first.

The **China** and **Global** groups each use two check services. You might see the same IP in both groups, even when a VPN is working. That can happen when all requests share one exit. A missing address means ViaGlance could not establish a reliable estimate for that field. On Mac, a single provider may show a tentative result marked as pending.

**Basic mode is enough** if you only need the IPs those services see, response times and current interface traffic. Continue below for individual sites, apps and active route tests.

### Windows connection

You need a client that exposes a compatible local Clash or Mihomo HTTP controller. A VPN, browser extension or regular HTTP/SOCKS proxy by itself may provide no access to connection records.

1. In your proxy client, locate the **existing external controller** address. It must be accessible on this PC at `127.0.0.1`. Keep the controller local.
2. Open **ViaGlance → Settings → Local Clash controller**. Enter only the port number from that address in **Controller port**. Use the API port, even if you see separate HTTP, SOCKS and mixed proxy ports.
3. If your client requires authentication, enter its controller key in **Session key** on your PC. Do not paste a subscription URL, account password or sign-in code. Keep the key out of screenshots and support requests.
4. Leave **Only check with the fixed 209 profile** off for an ordinary setup. Click **Connect**.
5. In **Live**, open or reload a page handled by the client. A row with the domain and route confirms that ViaGlance can read the connection.

![Windows Settings showing Language, Controller port, Session key, Connect and Use basic mode](images/windows-settings.png)

The controller must supply `/configs`, `/proxies` and `/connections` and report a usable local HTTP or mixed proxy port. The session key stays in memory. If your controller requires one, re-enter it after restarting ViaGlance. A failed controller connection pauses probes. **Use basic mode** switches back to system checks and clears the saved controller port.

### Mac connection

1. Start a compatible **Clash Verge Rev** service under the same Mac user account.
2. Open ViaGlance. It looks for the current user’s local service socket automatically. The Windows controller fields do not appear on Mac.
3. In **Live**, choose **All**, clear the search field and reload a page handled by the client. A matching row should appear as it transfers data.

If you stay in Basic mode, check that the service is running under your account. Other clients can still affect the IP seen by basic checks. This version needs the compatible local socket to show per-site routes.

![Mac Live screen showing an active connection list with app, route, and estimated exit IP](images/live.png)

## Compare two sites in one browser

Suppose a browser IP lookup reports an overseas address. You want to know whether a second tab also uses that exit.

1. Open **Live** and choose **All**. Reload the first site, search for its domain and check **App**. This separates a browser connection from a desktop app accessing the same service.
2. Select the site name. Check the hostnames, route and most recent activity time. A row can include several hosts for the same service, app and route.
3. Clear the search, refresh the second site and repeat. Compare **Route** and **Estimated IP** for the two rows.

| Example from the Windows screenshot | Observed route | Estimated exit IP |
| --- | --- | --- |
| Chrome → `www.douyin.com` | Direct | `198.•••.•••.20` |
| Chrome → `gemini.google.com` | Proxy | `203.•••.•••.10` |

Those rows can both be correct. Rules can send two requests from Chrome through different routes. ViaGlance sees connection metadata, so it cannot identify the exact browser tab, page path or account that initiated a request. If a browser extension sends work to a cloud service, the remote service’s own outbound connections are outside this computer’s view.

**After switching relays**, reload the site and look for fresh activity. An existing connection can continue through its previous relay. A city in the relay name describes an intermediate hop. The public exit may be in a different country.

## Test before opening a site

Use **Route Check** in connected mode. No browser window or sign-in is required.

- **One service** — Click **Check** beside ChatGPT to test `chatgpt.com`. You can leave the checkboxes alone. **Retest** refreshes that row and its timestamp.
- **Several services** — Tick the desired rows and click **Check selected**. Compare the times because rows can come from different runs.
- **Your favorites** — Click **Select pins**, review the selection, then click **Check selected**. Only supported built-in services are eligible.
- **From Live** — A pinned built-in service has a check button beside it. Use it to open the result in Route Check.

![Windows Route Check showing the observed path and the time for each test](images/windows-checks.png)

ViaGlance checks public IPs and opens an encrypted connection to a representative domain for each selected service. It does not load the page, sign in or reuse browser cookies. A login, video, API request, upload or desktop app may use another domain or app-specific rule. Use **Live** to inspect that activity when it actually happens.

## Pin your favorites

Click a **star** beside an observed service to pin it. Click again to remove it. A pinned website stays visible under **All** even when idle. **No activity** means there is no recent matching connection.

To add a site before it appears, open **Settings → Pinned services** on Windows or **Settings → Pinned sites** on Mac. Search for a service, select its star or **Pin**, then use the arrows to arrange the list. New traffic does not rearrange your chosen order.

![Mac settings with ChatGPT and Douyin pinned, move arrows and a domain search field](images/mac-pins.png)

For a custom site, enter a hostname such as `portal.example.org` without a scheme, path or query. Custom pins observe exact hostnames in Live. They do not trigger an active check. If a site uses different subdomains, pin the host you actually see.

## Verify an expected IP

Use this when you already know which public address you expect the global checks to see.

1. On **Windows**, open **Settings → Verify the global IP**. On **Mac**, open **Settings → Verify IP**. A narrow Mac window may call this **Exit IP**.
2. Enter the full expected public IP and click **Save IP**. An internal Wi-Fi address or a relay name cannot serve as the public address.
3. Return to **Live**, refresh and wait for both global checks. Check the time so you know you are looking at a fresh reading.
4. Repeat after changing Wi-Fi, VPNs or relays. Choose **Remove** when you no longer want to compare against that address.

![Mac Verify IP panel showing the saved reference indicator, Remove button and optional fixed profile switch](images/mac-verify.png)

**The fixed 209 option is for a specific custom configuration.** You can save an expected address without it. If enabled, that option pauses ViaGlance’s own probes when the required profile is unavailable. It cannot block other programs or enforce a particular exit.

## Read the results

| If you see… | What it means | What to do |
| --- | --- | --- |
| **Direct** or **CN direct** | The client reported a direct route for this connection. Other system-level VPNs may still affect it. | Check the estimated IP and host if the location matters. |
| **Proxy** or **Fixed exit** | The client reported a proxy path. | Expand the row to see the hop when masking is off. |
| **By rule** or **Rule-based** | Different destinations can use different nodes. | Read the route on each site’s row. |
| **IPs agree** or **Route OK** | Providers agree or the route could be associated with a check. | Save an expected IP if you need a specific address. |
| **Match** or **IP match** | The relevant address matched your saved reference. | Check the service row as well. A matching Global card alone does not verify every app. |
| **Mismatch** or **Unexpected IP** | A reported address differs from the reference. | Verify your network, current route and saved reference before relying on that exit. |
| **Pending**, **Unverified**, **Not seen**, or a dash | ViaGlance lacks enough evidence for this field. | Refresh or retest. Check that records are available for the same route. |
| **Skipped** | A required exit check did not pass. | Confirm the global address and retry. |
| **No activity** | A pin has no recent traffic. | Reload the site, or use **Check** for a built-in service. |

An IP beside a site is an **estimate** based on check services using a matching route. ViaGlance has no access to the destination’s server logs. A successful test cannot prove that every later request will use the same exit.

## Read the traffic chart

- **Blue ↓ and green ↑** show combined download and upload rates over the last 60 seconds. Basic mode uses network interface counters. Connected mode uses the client’s totals.
- **KB/s and MB/s** measure data moving right now. To check whether the graph responds, load a media page or start a download. An idle chart does not measure your connection’s maximum bandwidth.
- **China and Global in ms** show the fastest successful HTTPS response in each group, including connection setup. The result measures the check request and differs from a relay ping or a specific page’s load time.

Use **Settings → Refresh & privacy** on Windows or **Settings → Refresh** on Mac. Choose a check interval of 30 seconds, one minute, three minutes or no timer. The default in connected mode is one minute. Basic mode uses manual refresh. This timer never starts a batch of service checks.

## Privacy and network requests

| Action | Network access or local storage |
| --- | --- |
| Check public IPs | The China pair uses `myip.ipip.net` and `ip.3322.net`. The Global pair uses `api.ipify.org` and `www.cloudflare.com`. Each sees the source IP of its own request. |
| Look up a city | An optional extra request goes to `ipwho.is`. Turn off the extra city lookup in Settings if you prefer. IP-based locations are approximate. |
| Run Route Check | The selected service domains can see the source IP of each test connection. ViaGlance does not send them your browser history. |
| Pin or reorder a service | The list is saved locally. Pinning alone does not contact the website. |
| Save a reference | Only a comparison digest of the expected IP is retained. Windows also saves the controller port, while the key stays in memory. |
| Close ViaGlance | Monitoring ends and recent activity clears. Preferences and pins remain. Activity can be kept in memory for 1, 3, 5 or 10 minutes while running. |

### Before sharing a screenshot

1. On Windows, enable **Settings → Language & display → Hide the entire IP when masking**. On Mac, choose **Settings → Privacy → Hide the full address**.
2. Click **Hide IP** or press **Ctrl+Shift+H** on Windows or **⌘⇧H** on Mac. The default partial mask keeps the first and last IPv4 sections visible. IPv6 addresses are fully masked when hiding is active.
3. Review the remaining names, domains, search text and connection details. Those can still identify activity. Share only the part of the screen you intend to show.

![Mac privacy panel with full and partial IP masking controls](images/privacy.png)

## Troubleshooting

| Problem | Try this first |
| --- | --- |
| **Check** is disabled | Wait for the current refresh to finish. Confirm that a compatible local controller is connected. For a batch, select at least one service. |
| Windows reports **Disconnected** after restart | Re-enter the controller session key if required and click **Connect**. Verify the HTTP controller port with your client. |
| Sites are missing from **Live** | Select **All**, clear search and reload the site. Cached pages, very brief connections, missing process metadata and traffic outside the client may not appear. |
| A browser IP lookup disagrees with ViaGlance | Find that lookup site itself in Live. A browser-only extension, different app rules or another domain can take a separate path. |
| The relay changed but an older row stayed the same | The row may describe a reused connection. Look at the activity time and run a new check for the same service. |
| Both groups show one IP | A shared exit is possible. Inspect each route before assuming that a split rule failed. |
| The fixed profile warning stays on | If you never configured the special fixed profile, leave its option off. If you rely on it, restore the intended profile before testing. |
| App launch is blocked | The Windows app is unsigned and the Mac build is not Apple-notarized. Follow local device policy or review the [source build instructions](../README.md#build-from-source). |

## Built-in services

Route Check includes 32 services. The domain beside each name is the one used for an active test. Live can recognize additional related hosts.

| Service | Test domain |
| --- | --- |
| Alipay | `alipay.com` |
| Apple | `apple.com` |
| Baidu | `www.baidu.com` |
| Bilibili | `www.bilibili.com` |
| ChatGPT | `chatgpt.com` |
| Claude | `claude.ai` |
| DeepSeek | `deepseek.com` |
| DingTalk | `dingtalk.com` |
| Doubao | `www.doubao.com` |
| Douyin | `www.douyin.com` |
| Facebook | `facebook.com` |
| Feishu | `feishu.cn` |
| GitHub | `github.com` |
| Gmail | `mail.google.com` |
| Google | `www.google.com` |
| Google Docs | `docs.google.com` |
| Google Drive | `drive.google.com` |
| Google Gemini | `gemini.google.com` |
| Instagram | `instagram.com` |
| JD.com | `jd.com` |
| Jianying | `jianying.com` |
| Microsoft | `microsoft.com` |
| Muse | `muse.ai` |
| OpenAI | `openai.com` |
| RedNote | `www.xiaohongshu.com` |
| Taobao | `taobao.com` |
| Tencent | `qq.com` |
| Tencent Meeting | `meeting.tencent.com` |
| WeChat | `weixin.qq.com` |
| Weibo | `weibo.com` |
| YouTube | `youtube.com` |
| Zhihu | `zhihu.com` |

[Back to the top](#viaglance-user-guide) · [Download ViaGlance](https://github.com/wvlgh0220/ViaGlance/releases/tag/v1.5.0) · [Report a problem](https://github.com/wvlgh0220/ViaGlance/issues/new/choose)
