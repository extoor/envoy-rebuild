# Changelog

One entry per image release tag (`<envoy-version>-sec[-r<n>]`, see release.env); the top one must match release.env
(checked by the checks workflow).

## 1.40.2-sec

2026-12-16

- First build: the Envoy 1.40.2 binary of the official image `envoyproxy/envoy:distroless-v1.40.2` on
  `gcr.io/distroless/base-nossl-debian13:nonroot` (Debian 13.8) pinned by digest; runs as 65532:65532.
  Official image 1.40.2: 1 HIGH by trivy (glibc CVE-2026-136270 in its Debian 13.7 base).
- Example and test config `test/containerd-readonly.yaml`: read-only gRPC proxy for containerd.
