#!/bin/bash
#
# setup.sh
# ---------------------------------------------------------------------------
# ONE-TIME SETUP for the Jini (Apache River) live demo on Ubuntu.
# Run this once on the presentation machine, well before the demo itself.
#
# What this does (JINI CONCEPT NOTES inline as comments):
#   1. Installs JDK 8        -> River's old codebase needs the classic
#                                java.rmi.* / SecurityManager APIs that were
#                                deprecated/removed in modern JDKs.
#   2. Downloads Apache River -> this is the actual JINI REFERENCE
#                                IMPLEMENTATION: the lookup service (reggie),
#                                discovery protocol classes, JoinManager, etc.
#   3. Installs the Jini security policy provider into the JVM extension dir
#      -> Jini's whole design assumes code can be downloaded and run from
#         remote machines (this is "code mobility" - a core Jini idea).
#         The security policy provider controls what that downloaded code
#         is allowed to do on your machine.
#   4. Writes our own PrinterService (Printer interface + Server + Client)
#      and compiles + packages it into jars.
#
# After this script finishes, you should have everything pre-built so that
# on demo day you ONLY need to run the 4 demo scripts in order.
# ---------------------------------------------------------------------------

set -e  # stop immediately if any step fails - better to fail loud than demo broken later

RIVER_VERSION="2.2.2"
RIVER_DIR="$HOME/river"
APACHE_RIVER="$RIVER_DIR/apache-river-$RIVER_VERSION"

echo "=== [1/6] Installing JDK 8 ==="
sudo apt update
sudo apt install -y openjdk-8-jdk wget unzip

# Point JAVA_HOME at JDK 8 explicitly for this script's own use.
# (We don't force-switch the system default; demo scripts set JAVA_HOME
#  themselves so this won't disturb anything else on the laptop.)
JAVA8_HOME="/usr/lib/jvm/java-8-openjdk-amd64"
if [ ! -d "$JAVA8_HOME" ]; then
    # fallback: ask update-alternatives where it actually put java 8
    JAVA8_HOME=$(dirname $(dirname $(readlink -f $(update-alternatives --list java | grep '1.8\|java-8' | head -1))))
fi
echo "Using JAVA_HOME=$JAVA8_HOME"
export JAVA_HOME="$JAVA8_HOME"
export PATH="$JAVA_HOME/bin:$PATH"

java -version

echo "=== [2/6] Downloading Apache River $RIVER_VERSION ==="
mkdir -p "$RIVER_DIR"
cd "$RIVER_DIR"
if [ ! -f "apache-river-$RIVER_VERSION-bin.zip" ]; then
    wget "https://archive.apache.org/dist/river/river-$RIVER_VERSION/apache-river-$RIVER_VERSION-bin.zip"
fi
if [ ! -d "$APACHE_RIVER" ]; then
    unzip -q "apache-river-$RIVER_VERSION-bin.zip"
fi

echo "=== [3/6] Installing the Jini security policy provider (jsk-policy.jar) ==="
# JINI CONCEPT: River ships a custom java.security.Policy implementation
# (jsk-policy.jar) that supports DYNAMIC permission granting at runtime.
# This matters because Jini services receive downloaded proxy code from
# OTHER machines over the network, and the JVM's security manager needs
# a policy that understands Jini's permission model to decide what that
# downloaded code is allowed to do.
sudo mkdir -p "$JAVA8_HOME/jre/lib/ext"
sudo cp "$APACHE_RIVER/lib-ext/jsk-policy.jar" "$JAVA8_HOME/jre/lib/ext/"

echo "=== [4/6] Writing a permissive demo security policy ==="
# JINI CONCEPT: every Jini process (lookup service, server, client) needs a
# java.security.policy file granting it permissions, because all of them
# run under a SecurityManager (required so downloaded remote code can be
# sandboxed). For a CLASSROOM DEMO we grant AllPermission to keep things
# simple - in production you would scope this down per-component.
mkdir -p "$RIVER_DIR/run"
cat > "$RIVER_DIR/run/policy.all" << 'EOF'
grant {
    permission java.security.AllPermission;
};
EOF

echo "=== [5/6] Writing PrinterService source files ==="
PRINTER_DIR="$APACHE_RIVER/examples/printer"
SRC_DIR="$PRINTER_DIR/src/com/sun/jini/example/printer"
mkdir -p "$SRC_DIR"
mkdir -p "$PRINTER_DIR/build"
mkdir -p "$PRINTER_DIR/lib"
mkdir -p "$PRINTER_DIR/config"

# --- Printer.java : the REMOTE INTERFACE -----------------------------------
# JINI CONCEPT: this interface is the "service contract". Any class on
# ANY machine that implements this interface and gets exported can be
# discovered and called by clients who only know about this interface -
# they never need the concrete implementation class name. This is the
# foundation of Jini's "interface-based discovery" model.
cat > "$SRC_DIR/Printer.java" << 'EOF'
package com.sun.jini.example.printer;

import java.io.Serializable;
import java.rmi.Remote;
import java.rmi.RemoteException;

// extends Remote -> this is callable across the network via RMI
// extends Serializable -> instances/proxies can be marshalled and sent
// over the wire to be downloaded by remote clients
public interface Printer extends Remote, Serializable {
    String print(String document) throws RemoteException;
}
EOF

# --- PrinterServer.java : the SERVICE IMPLEMENTATION -----------------------
# JINI CONCEPT (DISCOVERY -> JOIN):
#   1. DISCOVERY: LookupDiscovery finds lookup services (reggie) on the
#      network that belong to the groups we care about (multicast-based).
#   2. JOIN: once a lookup service is found, JoinManager registers our
#      exported proxy with it, obtaining a lease that must be periodically
#      renewed (LeaseRenewalManager handles that renewal automatically).
# The "exporter" turns "this" object into a remote-callable proxy that can
# be serialized and handed out to clients.
cat > "$SRC_DIR/PrinterServer.java" << 'EOF'
package com.sun.jini.example.printer;

import net.jini.config.Configuration;
import net.jini.config.ConfigurationProvider;
import net.jini.discovery.DiscoveryManagement;
import net.jini.export.Exporter;
import net.jini.lease.LeaseRenewalManager;
import net.jini.lookup.JoinManager;
import net.jini.lookup.ServiceIDListener;
import net.jini.core.lookup.ServiceID;

import java.rmi.RemoteException;
import java.io.Serializable;

public class PrinterServer implements Printer, ServiceIDListener, Serializable {

    private transient Object proxy;       // the exported remote proxy
    private transient JoinManager joinManager;
    private final String printerName;

    public PrinterServer(String[] configArgs) throws Exception {
        this.printerName = "PrinterService-1";

        Configuration config = ConfigurationProvider.getInstance(configArgs);

        // EXPORTER: wraps "this" into a network-callable remote proxy.
        // Here we use JrmpExporter (classic Java RMI under the hood),
        // configured in printer-server.config.
        Exporter exporter = (Exporter) config.getEntry(
                "com.sun.jini.example.printer.Server", "exporter", Exporter.class);
        proxy = exporter.export(this);

        // DISCOVERY MANAGER: listens for Jini lookup services (reggie)
        // on the configured multicast group.
        DiscoveryManagement discoveryManager = (DiscoveryManagement) config.getEntry(
                "com.sun.jini.example.printer.Server", "discoveryManager",
                DiscoveryManagement.class, null);

        // JOIN MANAGER: registers "proxy" (NOT "this"!) with every lookup
        // service that discoveryManager finds, and keeps the registration's
        // LEASE renewed automatically via LeaseRenewalManager. This is the
        // "JOIN" step of discovery -> join -> lookup -> use.
        joinManager = new JoinManager(
                proxy,
                null,
                this,
                discoveryManager,
                new LeaseRenewalManager(),
                config);

        System.out.println("Printer server '" + printerName + "' is ready");
    }

    // Called once reggie assigns us a globally unique ServiceID
    public void serviceIDNotify(ServiceID serviceID) {
        System.out.println("Assigned service ID: " + serviceID);
    }

    // ---- actual business logic (the "USE" step calls this remotely) ----
    public String print(String document) throws RemoteException {
        System.out.println("[" + printerName + "] Printing document: " + document);
        return printerName + " printed: \"" + document + "\" (" + document.length() + " chars)";
    }

    public static void main(String[] args) {
        try {
            // Required: Jini assumes downloaded/remote code runs under a
            // SecurityManager so permissions can be enforced.
            System.setSecurityManager(new java.rmi.RMISecurityManager());
            new PrinterServer(args);
            while (true) {
                Thread.sleep(60000); // keep JVM alive so registration/lease stays active
            }
        } catch (Exception e) {
            e.printStackTrace();
        }
    }
}
EOF

# --- PrinterClient.java : the CLIENT (LOOKUP -> USE) -----------------------
# JINI CONCEPT (LOOKUP -> USE):
#   1. LOOKUP: the client asks a discovered lookup service for any
#      registered service matching a ServiceTemplate (here: "implements
#      Printer"). The client never needs to know the implementation class.
#   2. USE: the returned object is a DOWNLOADED PROXY (its bytecode was
#      fetched over HTTP from the codebase URL we configure) that the
#      client calls like a normal local object - but the call is
#      transparently sent over the network (RMI) to the real PrinterServer.
cat > "$SRC_DIR/PrinterClient.java" << 'EOF'
package com.sun.jini.example.printer;

import net.jini.config.Configuration;
import net.jini.config.ConfigurationProvider;
import net.jini.discovery.LookupDiscovery;
import net.jini.discovery.DiscoveryListener;
import net.jini.discovery.DiscoveryEvent;
import net.jini.core.lookup.ServiceRegistrar;
import net.jini.core.lookup.ServiceTemplate;

public class PrinterClient implements DiscoveryListener {

    private final String document;

    public PrinterClient(String[] configArgs, String document) throws Exception {
        this.document = document;

        Configuration config = ConfigurationProvider.getInstance(configArgs);

        String[] groups = (String[]) config.getEntry(
                "com.sun.jini.example.printer.Client", "groups",
                String[].class, new String[] { "" });

        // DISCOVERY: ask to be notified when a lookup service in these
        // groups is found (multicast under the hood).
        LookupDiscovery discovery = new LookupDiscovery(groups);
        discovery.addDiscoveryListener(this);

        Thread.sleep(5000); // give multicast discovery time to complete
    }

    // Called automatically once a lookup service (reggie) is discovered
    public void discovered(DiscoveryEvent evt) {
        ServiceRegistrar[] registrars = evt.getRegistrars();
        for (ServiceRegistrar registrar : registrars) {
            try {
                // LOOKUP: ask reggie for anything implementing Printer.
                // We don't specify a class name - just the INTERFACE.
                ServiceTemplate template = new ServiceTemplate(
                        null, new Class[] { Printer.class }, null);
                Object found = registrar.lookup(template);
                if (found != null) {
                    // USE: "found" is a downloaded proxy. Calling print()
                    // on it transparently invokes the real method on the
                    // PrinterServer over the network.
                    Printer printer = (Printer) found;
                    System.out.println("Found Printer service, calling print()...");
                    String result = printer.print(document);
                    System.out.println("Result: " + result);
                    System.exit(0);
                }
            } catch (Exception e) {
                e.printStackTrace();
            }
        }
    }

    public void discarded(DiscoveryEvent evt) {
        // called if a previously discovered lookup service goes away
    }

    public static void main(String[] args) {
        try {
            System.setSecurityManager(new java.rmi.RMISecurityManager());
            String document = "Hello from the Jini PrinterService client!";
            new PrinterClient(args, document);
            Thread.sleep(3000);
            System.out.println("No printer service found.");
        } catch (Exception e) {
            e.printStackTrace();
        }
    }
}
EOF

echo "=== [6/6] Compiling and packaging PrinterService ==="
cd "$SRC_DIR"
javac -cp "$APACHE_RIVER/lib/jsk-platform.jar:$APACHE_RIVER/lib/jsk-lib.jar" \
    -d "$PRINTER_DIR/build" \
    Printer.java PrinterServer.java PrinterClient.java

cd "$PRINTER_DIR/build"
# printer-server.jar: full classes, used to actually RUN the server
jar cf "$PRINTER_DIR/lib/printer-server.jar" com/sun/jini/example/printer/*.class

# printer-dl.jar: ONLY what remote clients need to download to build the
# proxy (the interface + the implementation class for JRMP-style proxies).
# JINI CONCEPT: this is the "downloadable codebase" - served over plain
# HTTP by River's tiny built-in class server so any client on the network
# can fetch the proxy's bytecode on demand.
jar cf "$PRINTER_DIR/lib/printer-dl.jar" \
    com/sun/jini/example/printer/Printer.class \
    com/sun/jini/example/printer/PrinterServer.class

# Put the dl jar where the class server will serve it from
cp "$PRINTER_DIR/lib/printer-dl.jar" "$APACHE_RIVER/lib-dl/"

echo "=== Writing config files ==="
# JINI CONCEPT: River uses net.jini.config.Configuration files (a small
# declarative language) instead of hardcoding wiring in Java. Both the
# server and client configs reference the SAME multicast group name -
# that's literally how they "agree" to find each other.
cat > "$PRINTER_DIR/config/printer-server.config" << 'EOF'
import net.jini.discovery.LookupDiscovery;
import net.jini.jrmp.JrmpExporter;

com.sun.jini.example.printer.Server {
    exporter = new JrmpExporter();
    private groups = new String[] { "nonsecure.hello.example.jini.sun.com" };
    discoveryManager = new LookupDiscovery(groups, this);
}
EOF

cat > "$PRINTER_DIR/config/printer-client.config" << 'EOF'
com.sun.jini.example.printer.Client {
    groups = new String[] { "nonsecure.hello.example.jini.sun.com" };
}
EOF

echo ""
echo "============================================================"
echo " SETUP COMPLETE"
echo "============================================================"
echo "River installed at:    $APACHE_RIVER"
echo "PrinterService built:  $PRINTER_DIR"
echo ""
echo "Now copy the 4 demo scripts (01-classserver.sh, 02-reggie.sh,"
echo "03-printer-server.sh, 04-printer-client.sh) into:"
echo "   $RIVER_DIR/"
echo "and chmod +x them. You're ready for rehearsal/demo."
echo "============================================================"
