# OutletMeter for macOS

See which apps and domains connect directly and which use a proxy. Test an individual supported service before opening a browser, or check several at once.

[Download 1.3 for Mac](https://github.com/wvlgh0220/OutletMeter/releases/download/v1.3.0/OutletMeter-1.3-macOS-universal.zip) · [Release notes](https://github.com/wvlgh0220/OutletMeter/releases/tag/v1.3.0) · [中文](../README.md)

The interface is in Simplified Chinese. The universal build targets macOS 13 and later on Apple silicon and Intel. It was tested on Apple silicon. This locally signed build has not been notarized by Apple. Some Macs may block it. Follow your device policy or build from source.

![Live activity using simulated, masked addresses](images/live.png)

- **实时访问** shows recent traffic by domain, source app and observed route. Star a service to pin it.
- **线路自检** opens an encrypted connection to a selected built-in domain without browser cookies or a sign-in. Click **检测** for one row or **检测所选** for a batch.
- **设置** manages favorite services, refresh intervals, expected public address and masking. Choose full masking before sharing a screenshot. Hostnames and app names remain visible.

Per-site routes require a compatible local Clash Verge Rev service. Without it, you can check public addresses and response times manually and see interface throughput. The app does not provide a proxy or change routes.

Only the IP check services directly report an observed public address. Per-site IPs are estimates based on matching routes. A successful preflight does not prove every request, account login or upload will take the same path.

## Data handling

Recent connections remain in memory. Preferences, favorites and a digest of the expected address stay on the Mac. Public checks contact myip.ipip.net, ip.3322.net, api.ipify.org and www.cloudflare.com. Optional IP location lookup uses ipwho.is. Each contacted service sees the source address of its own connection.

## Build and test

With Xcode installed on a Mac, run `./test.sh`, then `./build.sh`. Open the application from the build directory. Report issues without posting credentials, addresses, subscription URLs or browser history.
