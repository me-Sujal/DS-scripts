#!/bin/bash
#
# 02-reggie.sh
# ---------------------------------------------------------------------------
# DEMO STEP 2 of 4 : Start reggie, the Jini LOOKUP SERVICE.
#
# JINI CONCEPT: reggie is the "phone book" of a Jini federation. Services
# REGISTER (join) themselves here, and clients ASK reggie (lookup) for
# services matching an interface they care about. Reggie itself is found
# via multicast - services and clients don't need to know its address
# ahead of time, they just listen for its announcements on the network.
#
# This is the component that makes Jini's DISCOVERY step possible at all.
#
# Run this SECOND, in its own terminal, AFTER 01-classserver.sh is running.
# Leave it running for the whole demo - everything else depends on it.
# ---------------------------------------------------------------------------

RIVER_DIR="$HOME/river"
APACHE_RIVER="$RIVER_DIR/apache-river-2.2.2"
export JAVA_HOME="/usr/lib/jvm/java-8-openjdk-amd64"
export PATH="$JAVA_HOME/bin:$PATH"

cd "$APACHE_RIVER/examples/hello"

echo ">>> Starting reggie (Jini lookup service)..."
echo ">>> Group: nonsecure.hello.example.jini.sun.com"
echo ">>> Watch for: 'started Reggie: <uuid>, [group], jini://<host>/'"
echo ""

java \
  -Djava.security.policy="$RIVER_DIR/run/policy.all" \
  -Djava.rmi.server.RMIClassLoaderSpi=net.jini.loader.pref.PreferredClassProvider \
  -cp "../../lib/start.jar:../../lib-dl/reggie-dl.jar:../../lib-dl/jsk-dl.jar" \
  com.sun.jini.start.ServiceStarter \
  config/start-reggie.config
