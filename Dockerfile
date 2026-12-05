# syntax=docker/dockerfile:1

# The mod requires Java 21. The JRE is included, so Java is not needed on the host.
FROM eclipse-temurin:21-jre-alpine

# The MIT license applies to this packaging, not to the user-provided mod jar.
LABEL org.opencontainers.image.title="Witcher Online Docker Server" \
      org.opencontainers.image.description="Unofficial Docker wrapper for the Witcher 3 Online server mod. The mod jar is supplied by the user at build time and is not part of this repository."

# su-exec lets the entrypoint start as root, fix ownership of the data volume,
# and then drop privileges before running Java.
RUN apk add --no-cache su-exec \
    && addgroup -g 1000 witcher \
    && adduser -D -u 1000 -G witcher witcher \
    && mkdir -p /app/server /opt/witcher/defaults \
    && chown -R witcher:witcher /app /opt/witcher

# ---------------------------------------------------------------------------
# Mod jar (provided by the user, never committed to git)
# ---------------------------------------------------------------------------
# Download the mod from Nexus Mods, extract it, and place WitcherServer.jar at
# mod/WitcherServer.jar before building. See README.md.
COPY mod/WitcherServer.jar /opt/witcher/WitcherServer.jar

COPY docker/entrypoint.sh /usr/local/bin/witcher-entrypoint
RUN chmod 0755 /usr/local/bin/witcher-entrypoint

ENV HOME=/tmp
WORKDIR /app/server

# UDP game port and optional TCP status page.
EXPOSE 40000/udp

ENTRYPOINT ["/usr/local/bin/witcher-entrypoint"]
