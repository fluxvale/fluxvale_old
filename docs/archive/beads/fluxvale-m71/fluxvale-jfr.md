# Task 2.7: Grafana Alloy

**Beads ID:** `fluxvale-jfr`  
**Epic:** Server Provisioning (Ticket 2.0) — `fluxvale-m71`  
**Priority:** P1  
**Status:** Open

## Goal

Metrics and logs shipped to Grafana Cloud Free tier from **all three clusters**.

## Ansible Role: `monitoring`

- [ ] Install Grafana Alloy on all three clusters via Helm or DaemonSet
- [ ] Configure Alloy to ship:
  - K8s node metrics (CPU, RAM, disk, network)
  - K8s container metrics (cAdvisor)
  - K8s logs
- [ ] Point to Grafana Cloud endpoint
- [ ] Store Grafana Cloud credentials as K8s Secret

## Acceptance Criteria

- [ ] Grafana Cloud dashboard shows metrics from all three clusters
- [ ] Logs are flowing to Grafana Cloud Loki
