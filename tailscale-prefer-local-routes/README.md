# tailscale-prefer-local-routes

OPNsense advertises the home LAN (`192.168.22.0/23`) as a Tailscale subnet route. With `--accept-routes` on,
Tailscale's table 52 would send home traffic through the tunnel even when fedoray is at home. This adds
`ip rule pref 100 to 192.168.22.0/23 lookup main` (ahead of Tailscale's `lookup 52`) **only when at home**.

"Home" = both checks pass, measured outside the tunnel on the interface holding the LAN address:
1. A local interface address is inside a subnet route in Tailscale's table 52.
2. The public WAN IP (`https://1.1.1.1/cdn-cgi/trace`) equals the A record of the Dynu DDNS name
   `jj9uh8h4zu2kw335csue44j.ddnsfree.com` that OPNsense's os-ddclient keeps current (looked up with
   DNS-over-HTTPS at 1.1.1.1, so local/tailnet DNS can't answer for it).

Anything failing or ambiguous removes the rule, so traffic goes through Tailscale (still works at home).
WAN matching is a location hint, not authentication.

| File | Installed to |
|---|---|
| `tailscale-prefer-local-routes` (Python) | `/etc/tailscale/tailscale-prefer-local-routes` |
| `tailscale-prefer-local-routes.service` / `.timer` (every 30 s) | `/etc/systemd/system/` |
| `90-tailscale-prefer-local-routes` (runs the service on up / dhcp4-change / connectivity-change) | `/etc/NetworkManager/dispatcher.d/` |

Commands: `/etc/tailscale/tailscale-prefer-local-routes check` (dry run, works without root; uses advertised routes when
accept-routes is off), `sudo /etc/tailscale/tailscale-prefer-local-routes cleanup` (remove the rule).
Logs only on changes: `journalctl -t tailscale-prefer-local-routes`. Re-checks WAN/DDNS at most every 5 min
while the rule is in place (state in `/run/tailscale-prefer-local-routes.json`).

Requires `sudo tailscale set --accept-routes`. Installed by `setup.sh`.
Replaced the old `tailscale-prefer-local-routes.sh` (curl of the OPNsense GUI on :443, which is on :8443) on 2026-12-21.
