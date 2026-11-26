#!/bin/bash
# Development proxy script
# Starts nginx proxy to unify frontend and backend under single origin
#
# Usage: ./dev-proxy.sh [start|stop|restart|status] [--lan]

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
NGINX_CONF="$PROJECT_ROOT/gateway/nginx.dev.conf"
LOGS_DIR="$PROJECT_ROOT/logs"
PID_FILE="$LOGS_DIR/nginx-dev.pid"
ACCESS_LOG="$LOGS_DIR/nginx-dev-access.log"
ERROR_LOG="$LOGS_DIR/nginx-dev-error.log"
MAX_LOG_SIZE_MB=10
LAN=false
if [[ "${2:-}" == "--lan" && ( "${1:-start}" == "start" || "${1:-start}" == "restart" ) && $# -eq 2 ]]; then
    LAN=true
elif [[ $# -gt 1 ]]; then
    echo "Usage: $0 {start|stop|restart|status|clean} [--lan]" >&2
    exit 1
fi

# Ensure logs directory exists
mkdir -p "$LOGS_DIR"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

print_info() {
    echo -e "${GREEN}ℹ${NC} $1"
}

print_warn() {
    echo -e "${YELLOW}⚠${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

check_nginx() {
    if ! command -v nginx &> /dev/null; then
        print_error "nginx is not installed!"
        echo ""
        echo "Install nginx:"
        echo "  - Ubuntu/Debian: sudo apt install nginx"
        echo "  - macOS: brew install nginx"
        echo "  - Fedora: sudo dnf install nginx"
        echo "  - Arch: sudo pacman -S nginx"
        exit 1
    fi
}

check_ports() {
    # Check if port 9090 is already in use
    if lsof -Pi :9090 -sTCP:LISTEN -t >/dev/null 2>&1; then
        print_warn "Port 9090 is already in use by:"
        lsof -Pi :9090 -sTCP:LISTEN | grep LISTEN
        echo ""
        read -p "Continue anyway? (y/N) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi
}

rotate_logs() {
    # Rotate logs if they exceed MAX_LOG_SIZE_MB
    for log_file in "$ACCESS_LOG" "$ERROR_LOG"; do
        if [ -f "$log_file" ]; then
            size_mb=$(du -m "$log_file" | cut -f1)
            if [ "$size_mb" -gt "$MAX_LOG_SIZE_MB" ]; then
                timestamp=$(date +%Y%m%d-%H%M%S)
                backup="${log_file}.${timestamp}"
                mv "$log_file" "$backup"
                print_info "Rotated $(basename $log_file) (${size_mb}MB) to $(basename $backup)"
                # Keep only last 3 rotated logs
                ls -t "${log_file}".* 2>/dev/null | tail -n +4 | xargs rm -f 2>/dev/null || true
            fi
        fi
    done
}

start_nginx() {
    check_nginx
    if [ -f "$PID_FILE" ]; then
        PID=$(cat "$PID_FILE")
        if ps -p "$PID" > /dev/null 2>&1; then
            print_error "nginx is already running (PID: $PID). Stop it before changing network mode."
            exit 1
        else
            print_warn "Stale PID file found, removing..."
            rm -f "$PID_FILE"
        fi
    fi

    check_ports
    rotate_logs

    if $LAN; then
        local lan_conf="$LOGS_DIR/nginx-dev.conf"
        sed 's/listen 127.0.0.1:9090;/listen 0.0.0.0:9090;/' "$NGINX_CONF" >"$lan_conf"
        NGINX_CONF="$lan_conf"
    fi

    print_info "Starting nginx development proxy..."
    nginx -c "$NGINX_CONF" -p "$PROJECT_ROOT" -g "pid $PID_FILE;"
    
    # Wait a moment and check if it started successfully
    sleep 1
    if [ -f "$PID_FILE" ]; then
        PID=$(cat "$PID_FILE")
        if ps -p "$PID" > /dev/null 2>&1; then
            print_info "nginx started successfully (PID: $PID)"
            echo ""
            print_info "Development proxy running at: http://localhost:9090"
            if $LAN; then
                print_warn "LAN access enabled on all IPv4 interfaces (port 9090). Use a trusted network only."
            fi
            print_info "  - Frontend:  http://localhost:9090/"
            print_info "  - GraphQL:   http://localhost:9090/graphql"
            print_info "  - GraphiQL:  http://localhost:9090/graphiql"
            print_info "  - Auth API:  http://localhost:9090/api/auth/"
            echo ""
            print_warn "Make sure your frontend and backend are running:"
            print_warn "  Backend:  cd itemize-graphql && pnpm dev"
            print_warn "  Frontend: cd itemize-web && pnpm dev"
        else
            print_error "nginx failed to start"
            exit 1
        fi
    else
        print_error "nginx failed to start (no PID file created)"
        exit 1
    fi
}

stop_nginx() {
    if [ ! -f "$PID_FILE" ]; then
        print_warn "nginx is not running (no PID file)"
        exit 0
    fi

    PID=$(cat "$PID_FILE")
    if ! ps -p "$PID" > /dev/null 2>&1; then
        print_warn "nginx is not running (stale PID file)"
        rm -f "$PID_FILE"
        exit 0
    fi

    print_info "Stopping nginx (PID: $PID)..."
    nginx -s stop -c "$NGINX_CONF" -p "$PROJECT_ROOT" -g "pid $PID_FILE;"
    
    # Wait for process to stop
    for i in {1..10}; do
        if ! ps -p "$PID" > /dev/null 2>&1; then
            rm -f "$PID_FILE"
            print_info "nginx stopped successfully"
            exit 0
        fi
        sleep 0.5
    done

    # Force kill if still running
    print_warn "nginx didn't stop gracefully, force killing..."
    kill -9 "$PID" 2>/dev/null || true
    rm -f "$PID_FILE"
    print_info "nginx stopped"
}

restart_nginx() {
    print_info "Restarting nginx..."
    (stop_nginx)
    sleep 1
    start_nginx
}

status_nginx() {
    if [ ! -f "$PID_FILE" ]; then
        print_warn "nginx is not running"
        exit 1
    fi

    PID=$(cat "$PID_FILE")
    if ps -p "$PID" > /dev/null 2>&1; then
        print_info "nginx is running (PID: $PID)"
        print_info "Development proxy: http://localhost:9090"
        echo ""
        # Show log sizes
        if [ -f "$ACCESS_LOG" ]; then
            access_size=$(du -h "$ACCESS_LOG" | cut -f1)
            print_info "Access log: $access_size (logs/nginx-dev-access.log)"
        fi
        if [ -f "$ERROR_LOG" ]; then
            error_size=$(du -h "$ERROR_LOG" | cut -f1)
            print_info "Error log: $error_size (logs/nginx-dev-error.log)"
        fi
    else
        print_warn "nginx is not running (stale PID file)"
        rm -f "$PID_FILE"
        exit 1
    fi
}

clean_logs() {
    print_info "Cleaning nginx development logs..."
    
    # Truncate current logs
    if [ -f "$ACCESS_LOG" ]; then
        > "$ACCESS_LOG"
        print_info "Cleared access log"
    fi
    if [ -f "$ERROR_LOG" ]; then
        > "$ERROR_LOG"
        print_info "Cleared error log"
    fi
    
    # Remove rotated logs
    rotated_count=$(ls -1 "$LOGS_DIR"/nginx-dev-*.log.* 2>/dev/null | wc -l)
    if [ "$rotated_count" -gt 0 ]; then
        rm -f "$LOGS_DIR"/nginx-dev-*.log.*
        print_info "Removed $rotated_count rotated log file(s)"
    fi
    
    print_info "Log cleanup complete"
}

case "${1:-start}" in
    start)
        start_nginx
        ;;
    stop)
        stop_nginx
        ;;
    restart)
        restart_nginx
        ;;
    status)
        status_nginx
        ;;
    clean)
        clean_logs
        ;;
    *)
        echo "Usage: $0 {start|stop|restart|status|clean}"
        echo ""
        echo "Commands:"
        echo "  start   - Start the nginx development proxy"
        echo "  stop    - Stop the nginx development proxy"
        echo "  restart - Restart the nginx development proxy"
        echo "  status  - Check if nginx is running"
        echo "  clean   - Clean/truncate all nginx log files"
        exit 1
        ;;
esac
