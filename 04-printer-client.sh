#!/bin/bash
#
# 04-printer-client.sh
# ---------------------------------------------------------------------------
# DEMO STEP 4 of 4 : Run the PRINTER CLIENT (the "lookup -> use" step).
#
# JINI CONCEPT: this is the payoff moment of the whole demo. The client:
#   LOOKUP -> asks reggie for any registered service implementing the
#             Printer INTERFACE (it never names PrinterServer directly -
#             this is the loose coupling Jini is built around)
#   USE    -> reggie hands back a PROXY object. Its bytecode is downloaded
#             on the fly from the class server (port 8080) if the client
#             doesn't already have the Printer class locally. Calling
#             printer.print(...) on that proxy transparently performs a
#             real network call (RMI) to the PrinterServer process and
#             returns its actual result.
#
# Run this LAST, in its own terminal, while classserver / reggie /
# printer-server are all still running. This script runs once and exits
# after printing the result - that's expected, not a crash.
#
# You can re-run this script as many times as you like during the demo to
# show the call happening live and repeatably.
# ---------------------------------------------------------------------------

RIVER_DIR="$HOME/river"
APACHE_RIVER="$RIVER_DIR/apache-river-2.2.2"
PRINTER_DIR="$APACHE_RIVER/examples/printer"
export JAVA_HOME="/usr/lib/jvm/java-8-openjdk-amd64"
export PATH="$JAVA_HOME/bin:$PATH"

cd "$PRINTER_DIR"

HOST=$(hostname)

echo ">>> Running PrinterClient (discovery -> lookup -> use)..."
echo ">>> Watch for: 'Found Printer service, calling print()...'"
echo ">>> followed by: 'Result: PrinterService-1 printed: ...'"
echo ""

java \
  -Djava.security.policy="$RIVER_DIR/run/policy.all" \
  -Djava.rmi.server.codebase="http://$HOST:8080/jsk-dl.jar" \
  -cp "lib/printer-server.jar:$APACHE_RIVER/lib-dl/printer-dl.jar:$APACHE_RIVER/lib/jsk-platform.jar:$APACHE_RIVER/lib/jsk-lib.jar" \
  com.sun.jini.example.printer.PrinterClient \
  config/printer-client.config
