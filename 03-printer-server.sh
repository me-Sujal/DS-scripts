#!/bin/bash
#
# 03-printer-server.sh
# ---------------------------------------------------------------------------
# DEMO STEP 3 of 4 : Start our custom PRINTER SERVICE (the "join" step).
#
# JINI CONCEPT: this is OUR service - a custom example, not a built-in
# River component. Starting it triggers:
#   DISCOVERY -> finds reggie via multicast (using the matching group name)
#   JOIN      -> registers its exported proxy with reggie, gets a unique
#                ServiceID back, and a renewable LEASE on that registration
#
# Watch for the line "Assigned service ID: <uuid>" - that confirms reggie
# accepted the join and the proxy is now downloadable by any client.
#
# Run this THIRD, in its own terminal, AFTER reggie is running.
# Leave it running - it needs to stay alive to answer client calls and
# to keep renewing its lease with reggie.
# ---------------------------------------------------------------------------

RIVER_DIR="$HOME/river"
APACHE_RIVER="$RIVER_DIR/apache-river-2.2.2"
PRINTER_DIR="$APACHE_RIVER/examples/printer"
export JAVA_HOME="/usr/lib/jvm/java-8-openjdk-amd64"
export PATH="$JAVA_HOME/bin:$PATH"

cd "$PRINTER_DIR"

HOST=$(hostname)

echo ">>> Starting PrinterServer..."
echo ">>> Watch for: 'Printer server '\''PrinterService-1'\'' is ready'"
echo ">>> followed by: 'Assigned service ID: <uuid>'"
echo ""

java \
  -Djava.security.policy="$RIVER_DIR/run/policy.all" \
  -Djava.rmi.server.codebase="http://$HOST:8080/printer-dl.jar http://$HOST:8080/jsk-dl.jar" \
  -cp "lib/printer-server.jar:$APACHE_RIVER/lib-dl/printer-dl.jar:$APACHE_RIVER/lib/jsk-platform.jar:$APACHE_RIVER/lib/jsk-lib.jar" \
  com.sun.jini.example.printer.PrinterServer \
  config/printer-server.config
