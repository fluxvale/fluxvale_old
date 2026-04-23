# Local Development DNS

Add these entries to `/etc/hosts` for local development:

```
127.0.0.1 fluxvale.local
127.0.0.1 app.fluxvale.local
127.0.0.1 my-forgejo.fluxvale.local
```

## Wildcard DNS Alternative

For wildcard DNS in local dev (so any subdomain works without manual entries), consider:

### Option 1: dnsmasq

Install and configure dnsmasq to resolve `*.fluxvale.local` to 127.0.0.1:

```bash
# Create resolver config
sudo mkdir -p /etc/resolver
sudo bash -c 'echo "nameserver 127.0.0.1" > /etc/resolver/fluxvale.local'

# Configure dnsmasq
echo 'address=/fluxvale.local/127.0.0.1' >> /opt/homebrew/etc/dnsmasq.conf
sudo brew services restart dnsmasq
```

### Option 2: ingress-nginx local DNS patch

The nginx ingress controller has a patch for local DNS resolution. Not applicable to Traefik.

## For MVP

Manual `/etc/hosts` entries are sufficient for initial development. Wildcard DNS is a nice-to-have for later phases.
