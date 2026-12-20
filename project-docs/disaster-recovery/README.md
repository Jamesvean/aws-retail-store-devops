# Kubernetes Automated Rollback Testing

## Overview

This exercise validates automatic deployment recovery using
Helm and Kubernetes within an isolated K3s namespace.

## Technology Stack

- Kubernetes (K3s)
- Helm 4
- GitHub Container Registry
- Jenkins
- Docker

## Test Environment

| Configuration | Value |
|---|---|
| Test date | 20 December 2026 |
| Namespace | retail-rollback-test |
| Release | rollback-demo |
| Microservice | Catalog |
| Chart version | 1.6.3 |
| Deployment timeout | 90 seconds |

## Failure Scenario

A healthy Catalog microservice was deployed using a
versioned container image from GHCR.

An intentionally invalid image tag was introduced
to simulate a failed application upgrade.

The deployment failed its readiness requirements,
triggering Helm's automatic rollback mechanism.

## Recovery Results

| Revision | Status | Description |
|---|---|---|
| 1 | Superseded | Initial healthy deployment |
| 2 | Failed | Invalid container image |
| 3 | Deployed | Automatic rollback to revision 1 |

## Validation

- Automatic rollback completed successfully.
- Recovered application pod reached Running and Ready.
- Original Retail Store deployment remained healthy.
- All five original microservices reported zero restarts.
- Failure testing was isolated from existing workloads.

## Evidence

- deployment-baseline.txt
- pod-baseline.txt
- helm-history.txt
- rollback-history.txt
- rollback-events.txt
- recovery-status.txt

## Lessons Learned

- Versioned container images support reproducible deployments.
- Deployment readiness checks help identify failed upgrades.
- Automated rollback reduces manual recovery intervention.
- Namespace isolation supports controlled failure testing.

## Scope

This exercise validates Helm deployment recovery.
Database backup, data restoration and Jenkins-triggered
failure recovery require separate validation.
