#!/bin/bash
#
# 01-classserver.sh
# ---------------------------------------------------------------------------
# DEMO STEP 1 of 4 : Start the HTTP class server.
#
# JINI CONCEPT: "Code mobility". Jini services don't just send data over
# the network - they send PROXY OBJECTS whose bytecode must be downloadable
# by whoever receives them (the lookup service, and later the client).
# This tiny built-in HTTP server is what makes that bytecode fetchable.
# It must be running and reachable on port 8080 BEFORE reggie or any
# service starts, because their codebase URLs point here.
#
# Run this FIRST, in its own terminal. Leave it running for the whole demo.
# ---------------------------------------------------------------------------

RIVER_DIR="$HOME/river"
APACHE_RIVER="$RIVER_DIR/apache-river-2.2.2"
export JAVA_HOME="/usr/lib/jvm/java-8-openjdk-amd64"
export PATH="$JAVA_HOME/bin:$PATH"

cd "$APACHE_RIVER"

echo ">>> Starting HTTP class server on port 8080, serving lib-dl/ ..."
echo ">>> (this is what lets remote machines DOWNLOAD our proxy bytecode)"
echo ""

java -jar lib/classserver.jar -port 8080 -dir lib-dl -verbose
