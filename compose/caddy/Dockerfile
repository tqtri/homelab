# The standard Caddy image has no Cloudflare plugin, so build a Caddy that includes it.
# Both versions are pinned so a rebuild gives the same Caddy.

# Stage 1: compile Caddy with the plugin
FROM caddy:2.11.9-builder AS builder
RUN xcaddy build \
    --with github.com/caddy-dns/cloudflare@v0.2.4

# Stage 2: the normal Caddy image, with only the program replaced
FROM caddy:2.11.9
COPY --from=builder /usr/bin/caddy /usr/bin/caddy
