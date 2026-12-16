# Envoy (github.com/envoyproxy/envoy): the binary of the official release image (first FROM, same version and build),
# unchanged, on the current distroless base, so the image has no known HIGH / CRITICAL vulnerability of an outdated
# base (upstream rebuilds its image only with a new Envoy release).
#   - base: gcr.io/distroless/base-nossl-debian13:nonroot, the same kind of base as upstream (glibc, CA certificates,
#     no shell, no package manager, no OpenSSL; Envoy links BoringSSL statically), pinned by digest; Dependabot
#     proposes new digests;
#   - runs as nonroot (65532:65532), as upstream;
#   - same entrypoint, command and default config as upstream.
# The Envoy version is ENVOY_VERSION in release.env; the checks workflow compares it with the tag below.

FROM docker.io/envoyproxy/envoy:distroless-v1.40.2@sha256:09ca6f2140a61ad8df11779a4a30d52b48433d444466328494f9188c9c35eded AS upstream

FROM gcr.io/distroless/base-nossl-debian13:nonroot@sha256:a6d287ece9070d33e24682f426e24c95f3ee30ca5a5ffc0826d6be87aba0441b

# as upstream: the directory first (755: with --chmod on the file alone the new parent would get 644, and uid 65532
# could not enter it: "Invalid path"), then the file
COPY --from=upstream --chown=0:0 --chmod=755 /usr/local/bin/envoy /usr/local/bin/envoy
COPY --from=upstream --chown=0:0 --chmod=755 /etc/envoy /etc/envoy
COPY --from=upstream --chown=0:0 --chmod=644 /etc/envoy/envoy.yaml /etc/envoy/envoy.yaml

USER 65532:65532
WORKDIR /home/nonroot
EXPOSE 10000/tcp
ENTRYPOINT ["/usr/local/bin/envoy"]
CMD ["-c", "/etc/envoy/envoy.yaml"]
