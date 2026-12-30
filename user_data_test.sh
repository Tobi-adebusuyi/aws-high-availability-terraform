#!/bin/bash
set -euxo pipefail

mkdir -p /opt/project-1

cat > /opt/project-1/app.py <<'PYTHON'
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import socket

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/health":
            message = "OK\n"
        else:
            message = (
                "Project 1 - AWS Cloud Infrastructure\n"
                f"Served by: {socket.gethostname()}\n"
            )

        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.end_headers()
        self.wfile.write(message.encode())

ThreadingHTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
PYTHON

cat > /etc/systemd/system/project1-app.service <<'SERVICE'
[Unit]
Description=Project 1 Web Application
After=network.target

[Service]
ExecStart=/usr/bin/python3 /opt/project-1/app.py
DynamicUser=yes
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
SERVICE

systemctl daemon-reload
systemctl enable --now project1-app.service

# Temporary CPU load test
systemd-run \
  --unit=project1-cpu-test \
  --on-active=3min \
  --property=CPUQuota=160% \
  --property=RuntimeMaxSec=13min \
  /bin/bash -c '
    timeout 12m yes > /dev/null &
    timeout 12m yes > /dev/null &
    wait
  '