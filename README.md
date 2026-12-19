# MacTun for macOS

A small native macOS SSH tunnel client. It opens a local SOCKS5 endpoint with the
system OpenSSH client, can apply that endpoint as the macOS SOCKS proxy, and can
hand it to a real TUN helper for full-device routing.

## Run

Open `Package.swift` in Xcode and run the `MacTun` scheme, or run:

```sh
swift run
```

## Build without Xcode

This repository contains a GitHub Actions build. Upload it to a GitHub repository,
open **Actions → Build macOS app → Run workflow**, and download
`MacTun-macos` once the run finishes. Unzip it and move **MacTun**
to Applications. The artifact is ad-hoc signed only, so macOS may require
right-click → Open the first time. It is not notarized.

The app uses the macOS Keychain for passwords. It never saves passwords in its
configuration JSON.

The SSH server needs TCP forwarding enabled (`AllowTcpForwarding yes`). The
first connection stores the server host key using OpenSSH's `accept-new` policy;
changed host keys are rejected by OpenSSH rather than silently accepted.

## Modes

* **Proxy** — starts `ssh -D` and exposes SOCKS5 at `127.0.0.1:10805` (or the
  selected port). This is immediately usable by a browser/app.
* **System proxy** — additionally changes the SOCKS proxy on the selected macOS
  network service using `networksetup`. Disconnect restores the former setting.
* **TUN** — starts the same SSH SOCKS endpoint then invokes a local TUN helper.
  Set the helper path in Settings. The helper must accept:

  ```text
  <helper> --socks5 127.0.0.1:<port> --tun-name mactun0 --dns 1.1.1.1
  ```

  It is deliberately a separate, auditable executable: macOS virtual interfaces
  and default routes require administrator authorization and a production
  distributable should use a signed Network Extension/helper. The app refuses
  to claim TUN is connected unless that helper remains alive.

  A helper is responsible for creating the `utun` interface, setting DNS, and
  adding/removing default routes when it exits. That makes the routing behavior
  explicit and avoids the common failure mode where an app labels a SOCKS proxy
  as a VPN without actually carrying all system traffic.

## Required entitlement for a notarized VPN build

For App Store/notarized distribution, replace the helper adapter with an embedded
`NEPacketTunnelProvider`, add the `com.apple.developer.networking.networkextension`
entitlement (packet-tunnel-provider), and obtain the entitlement from Apple.
During local development the external helper keeps privilege and routing code
outside the UI process.

## Import format

Paste an `npvt-ssh://<base64 JSON>` URI or a JSON object containing `sshHost`,
`sshPort`, `sshUsername`, `sshPassword`, and optional `remarks`.
