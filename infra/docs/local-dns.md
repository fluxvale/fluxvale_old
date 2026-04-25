# Local Development DNS

> This guide covers DNS setup for the local dev cluster. For the full development guide, see [Local Development](../../docs/infrastructure/local-development.md).

## Required /etc/hosts Entries

Add these entries to `/etc/hosts` for local development (or configure DNS rewrite in AdGuard/pi-hole):

```
127.0.0.1 fluxvale.local
127.0.0.1 app.fluxvale.local
127.0.0.1 my-forgejo.fluxvale.local
```

**Note:** Traffic to `localhost` (without a Host header of `fluxvale.local`) will receive a 404 from Traefik. Only requests with the proper domain name will be routed to your apps.

## Accessing the Traefik Dashboard

The Traefik dashboard is exposed on the internal metrics port (9000). Use port-forward to access it:

```bash
# Port-forward to access the dashboard (Terminal 1)
kubectl port-forward -n traefik deployment/traefik 9000:9000

# Then open http://localhost:9000/dashboard/ in your browser
```

**Note:** If port 9000 is already in use (e.g., by MinIO), use a different local port:

```bash
# Use port 9090 instead
kubectl port-forward -n traefik deployment/traefik 9090:9000

# Then open http://localhost:9090/dashboard/
```

You can also view Traefik's current routes and configuration via the API:

```bash
# In another terminal with port-forward running:
curl http://localhost:9000/api/http/routers | jq .
curl http://localhost:9000/api/http/services | jq .
```

## Port Reservation

When `make dev-cluster` is running, **ports 80 and 443 are bound by Traefik**. This is necessary for realistic ingress testing.

If you need to run other services on ports 80/443, you have two options:

### Option 1: Stop the cluster
```bash
make destroy-cluster
# Ports 80/443 are now free
```

### Option 2: Use alternative ports (customize tfvars)
Edit `infra/clusters/customer-apps/local/terraform.tfvars`:

```hcl
http_port  = 8080  # Instead of 80
https_port = 8443  # Instead of 443
```

Then update your `/etc/hosts` and access apps via `http://fluxvale.local:8080`.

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
