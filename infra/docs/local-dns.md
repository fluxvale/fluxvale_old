# Local Development DNS

## Required /etc/hosts Entries

Add these entries to `/etc/hosts` for local development:

```
127.0.0.1 fluxvale.local
127.0.0.1 app.fluxvale.local
127.0.0.1 my-forgejo.fluxvale.local
```

**Note:** Traffic to `localhost` (without a Host header of `fluxvale.local`) will receive a 404 from Traefik. Only requests with the proper domain name will be routed to your apps.

## Accessing the Traefik Dashboard

The Traefik dashboard is exposed on the internal `traefik` port (9000) and requires port-forwarding to access:

```bash
# Port-forward to access the dashboard
kubectl port-forward -n traefik deployment/traefik 9000:9000

# Then open http://localhost:9000/dashboard/ in your browser
```

**Note:** The dashboard returns 403 by default (requires authentication). For local development, you may need to disable auth or use basic auth. See Traefik documentation for securing the dashboard.

Alternatively, you can use `kubectl` to view Traefik's current routes and configuration:

```bash
# View Traefik routes
curl http://localhost:9000/api/http/routers -s | jq .

# View Traefik services
curl http://localhost:9000/api/http/services -s | jq .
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
