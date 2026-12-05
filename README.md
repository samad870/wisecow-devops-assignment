# Wisecow DevOps Assignment

Containerisation, Kubernetes deployment, CI/CD and TLS for the [upstream Wisecow application](https://github.com/nyrahul/wisecow), a Bash HTTP service that displays random quotes using fortune and cowsay.

## Prerequisites

Docker, kubectl, a running Kubernetes cluster (tested with Docker Desktop), OpenSSL and curl. The application listens on port 4499.

## Docker

```bash
docker build -t wisecow:local .
docker run --rm -d --name wisecow-demo -p 4499:4499 wisecow:local
curl --max-time 15 http://localhost:4499
docker logs wisecow-demo
docker stop wisecow-demo
```

The Dockerfile uses Ubuntu 24.04 and installs Bash, fortune-mod, fortunes-min, cowsay and netcat-openbsd. The fortune data package is necessary for generating quotes.

## Kubernetes

```bash
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl rollout status deployment/wisecow-deployment
kubectl get pods -l app=wisecow
kubectl get services
curl --max-time 15 http://localhost:30499
```

The Deployment specifies two replicas. The Service selects pods using app=wisecow and exposes port 4499 through NodePort 30499. The checked-in deployment uses Docker Hub image samad870/wisecow:v2; CI publishes newer images to GHCR.

## TLS / HTTPS

Generate a local development certificate before applying the Nginx manifest:

```bash
mkdir -p tls
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout tls/tls.key -out tls/tls.crt \
  -subj "/CN=localhost" \
  -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
kubectl create secret tls wisecow-tls --cert=tls/tls.crt --key=tls/tls.key
kubectl apply -f k8s/nginx-tls.yaml
kubectl rollout status deployment/wisecow-nginx
curl --cacert tls/tls.crt --max-time 15 https://localhost:30443
```

Request flow: client -> HTTPS NodePort 30443 -> Nginx TLS termination -> wisecow-service:4499 -> Wisecow pods. Internal traffic and the separate HTTP NodePort remain unencrypted. The certificate is self-signed for local testing, not production. Never commit private keys.

## CI/CD

GitHub Actions builds and publishes linux/amd64 and linux/arm64 images to ghcr.io/samad870/wisecow with latest and commit SHA tags. The original deployment job targets Docker Desktop using a self-hosted macOS ARM64 runner and verifies the rollout and HTTP endpoint.

CI image publication succeeded. A manual rollout of the GHCR commit image and local HTTPS testing succeeded. The automated deployment job has not yet been verified successful. Do not attach a personal or production self-hosted runner to this public repository; use an isolated disposable runner or an appropriately secured deployment environment instead.

[Workflow runs](https://github.com/samad870/wisecow-devops-assignment/actions)

## Troubleshooting

- No fortunes found: install fortunes-min and rebuild.
- ImagePullBackOff / unauthorized: check registry access and image reference; use imagePullSecrets for private images.
- Inspect pods with kubectl describe pod and kubectl logs.
- Check rollout with kubectl rollout status deployment/wisecow-deployment.

## Problem Statement 2

Two Bash scripts are provided in scripts/. Run system monitoring on Linux with procps, util-linux and coreutils installed; application monitoring requires curl.

```bash
bash scripts/system_health.sh
CPU_WARNING=0 RAM_WARNING=0 DISK_WARNING=0 INTERVAL=1 bash scripts/system_health.sh
bash scripts/application_health.sh http://localhost:30499/
CA_CERT=tls/tls.crt bash scripts/application_health.sh https://localhost:30443/
bash scripts/application_health.sh http://127.0.0.1:1/
```

System monitoring reports CPU (10-second default sample), RAM, root disk usage and top processes, with configurable thresholds and console/file alerts. A lock prevents overlapping runs against the same log. The application checker reports UP for HTTP 2xx and DOWN for other final HTTP responses or connection errors, with exit status 0 or 1 respectively. TLS verification remains enabled. No email credentials are required. Runtime tests of these assignment versions remain to be verified.
