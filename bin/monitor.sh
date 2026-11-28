#!/bin/bash
# =============================================================================
# IBM CM Migrator - Dashboard Monitor v2.1.31
# Starts a web server to serve the live status dashboard
# =============================================================================

# Ensure we are in the project root where status.html is generated
cd "$(dirname "$0")/.."

# Default port; BIND=127.0.0.1 restricts the monitor to this host
PORT=8000
BIND="0.0.0.0"
while [[ $# -gt 0 ]]; do
    case $1 in
        --port)
            PORT="$2"
            shift 2
            ;;
        --bind)
            BIND="$2"
            shift 2
            ;;
        --help|-h)
            echo "Usage: $0 [--port PORT] [--bind ADDRESS] | [PORT]"
            echo "Serves only the status/report HTML files and reports/, never conf/, data/ or logs."
            exit 0
            ;;
        *)
            if [[ "$1" =~ ^[0-9]+$ ]]; then
                PORT="$1"
                shift
            else
                shift
            fi
            ;;
    esac
done

# Display banner
echo "============================================="
echo " IBM CM Migrator - Live Dashboard"
echo "============================================="

# Get server IP
SERVER_IP=$(hostname -I 2>/dev/null | awk '{print $1}')
if [ -z "$SERVER_IP" ]; then
    SERVER_IP="localhost"
fi

echo "Starting Web Monitor on port $PORT..."
echo ""
echo "Access URLs:"
echo "  Dashboard:    http://$SERVER_IP:$PORT/status.html"
echo "  Reports:      http://$SERVER_IP:$PORT/migration_report.html"
echo "  Verification: http://$SERVER_IP:$PORT/verification_report.html"
echo ""
echo "Press Ctrl+C to stop the monitor."
echo "---------------------------------------------"

# Check if status.html exists
if [ ! -f "status.html" ]; then
    echo "WARNING: status.html not found. It will be created when migration starts."
fi

# Python detection
if command -v python3 &>/dev/null; then
    PYTHON_CMD="python3"
elif command -v python &>/dev/null; then
    PYTHON_CMD="python"
else
    echo "ERROR: Python not found! Please install Python 3."
    exit 1
fi

# Check if port is already in use
if command -v lsof &>/dev/null; then
    if lsof -i :$PORT &>/dev/null; then
        echo "WARNING: Port $PORT may already be in use."
        echo "         Use: $0 <port> to specify a different port."
    fi
fi

# Start HTTP server. Plain "http.server" would expose the whole project root
# (conf/ with credentials, data/ journals, logs), so only allow-listed paths are served.
$PYTHON_CMD - "$PORT" "$BIND" <<'PY' 2>&1
import http.server, posixpath, sys, urllib.parse

ROOT_FILES = {"status.html", "migration_report.html", "verification_report.html",
              "deletion_report.html", "migration_plan.html"}

def allowed(raw_path):
    path = posixpath.normpath(urllib.parse.unquote(urllib.parse.urlsplit(raw_path).path)).lstrip("/")
    return path in ROOT_FILES or path == "reports" or (path.startswith("reports/") and ".." not in path.split("/"))

class Handler(http.server.SimpleHTTPRequestHandler):
    def send_head(self):
        if self.path in ("", "/"):
            self.send_response(302)
            self.send_header("Location", "/status.html")
            self.end_headers()
            return None
        if not allowed(self.path):
            self.send_error(404)
            return None
        return super().send_head()

http.server.ThreadingHTTPServer((sys.argv[2], int(sys.argv[1])), Handler).serve_forever()
PY

echo ""
echo "Monitor stopped."
