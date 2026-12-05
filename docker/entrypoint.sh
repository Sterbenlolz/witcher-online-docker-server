#!/bin/sh
# Entrypoint for the Witcher Online Docker image.
#
# The app resolves its configuration relative to the jar location, so the jar
# and its JSON/properties files must all live in APP_DIR. The jar is baked into
# the image at /opt/witcher/WitcherServer.jar and copied into APP_DIR on every
# start. That lets the data directory survive image rebuilds while still
# picking up a newer mod jar after `docker compose build`.
set -eu

APP_DIR="${APP_DIR:-/app/server}"
MOD_JAR="${MOD_JAR:-/opt/witcher/WitcherServer.jar}"
DEFAULTS_DIR="${DEFAULTS_DIR:-/opt/witcher/defaults}"
JAVA_OPTS="${JAVA_OPTS:--Xms256m -Xmx1g}"

export JAVA_OPTS

log() {
    printf '%s\n' "$*"
}

if [ ! -f "$MOD_JAR" ]; then
    log "ERROR: $MOD_JAR is missing from the image."
    log "Download the Witcher Online mod from Nexus Mods, extract it, and place"
    log "WitcherServer.jar at mod/WitcherServer.jar, then rebuild the image."
    exit 1
fi

mkdir -p "$APP_DIR"

# Always refresh the jar from the image. A stale jar left in a bind-mounted
# data directory would otherwise silently run the old server version.
if ! cp -f "$MOD_JAR" "$APP_DIR/WitcherServer.jar"; then
    log "ERROR: could not write $APP_DIR/WitcherServer.jar."
    log "Check that $APP_DIR is writable and that PUID/PGID match the owner of ./data."
    exit 1
fi

# Create default configuration only when it is missing. Existing files are
# preserved so bans, whitelist entries, and user settings survive rebuilds.
for file in server.properties banned-players.json whitelisted-players.json; do
    if [ ! -e "$APP_DIR/$file" ] && [ -f "$DEFAULTS_DIR/$file" ]; then
        cp "$DEFAULTS_DIR/$file" "$APP_DIR/$file"
        log "Created default $APP_DIR/$file"
    fi
done

run_java() {
    # JAVA_OPTS is intentionally unquoted so multiple JVM options are split.
    # shellcheck disable=SC2086
    exec sh -c 'jar=$1; shift; exec java -Djava.awt.headless=true $JAVA_OPTS -jar "$jar" "$@"' \
        sh "$APP_DIR/WitcherServer.jar" "$@"
}

if [ "$(id -u)" -eq 0 ]; then
    # Fix ownership of the data directory for bind mounts and named volumes.
    chown -R "$PUID:$PGID" "$APP_DIR" 2>/dev/null || true

    if ! su-exec "$PUID:$PGID" sh -c 'test -w "$1"' sh "$APP_DIR" 2>/dev/null; then
        log "WARNING: $APP_DIR is not writable by $PUID:$PGID."
        log "Ban and whitelist changes may fail. Check PUID/PGID and volume permissions."
    fi

    exec su-exec "$PUID:$PGID" sh -c \
        'jar=$1; shift; exec java -Djava.awt.headless=true $JAVA_OPTS -jar "$jar" "$@"' \
        sh "$APP_DIR/WitcherServer.jar" "$@"
fi

run_java "$@"
