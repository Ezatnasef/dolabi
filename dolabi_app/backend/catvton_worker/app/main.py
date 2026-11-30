from __future__ import annotations

import json
import logging
import signal
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from app.errors import WorkerError
from app.settings import Settings
from app.worker import Worker


logging.basicConfig(level=logging.INFO, format="%(message)s")


class HealthState:
    ready = False
    status_code = "MODEL_LOAD_FAILED"


shutdown_event = threading.Event()
current_worker: Worker | None = None


class HealthHandler(BaseHTTPRequestHandler):
    def do_GET(self) -> None:
        if self.path == "/health/live":
            self._respond(200, {"status": "live"})
        elif self.path == "/health/ready":
            code = 200 if HealthState.ready else 503
            body = {"status": "ready"} if HealthState.ready else {"status": "not_ready", "error_code": HealthState.status_code}
            self._respond(code, body)
        else:
            self._respond(404, {"error": "not_found"})

    def log_message(self, _format: str, *_args: object) -> None:
        return

    def _respond(self, status: int, body: dict[str, str]) -> None:
        content = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)


def main() -> None:
    global current_worker
    server = ThreadingHTTPServer(("0.0.0.0", 8080), HealthHandler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()

    def request_shutdown(_signal: int, _frame: object) -> None:
        shutdown_event.set()
        if current_worker is not None:
            current_worker.stop()

    signal.signal(signal.SIGTERM, request_shutdown)
    signal.signal(signal.SIGINT, request_shutdown)
    try:
        settings = Settings.from_env()
        worker = Worker(settings)
        current_worker = worker
        load_started = time.perf_counter()
        try:
            worker.initialize()
        except WorkerError as error:
            HealthState.status_code = error.code.value
            logging.error(json.dumps({"event": "worker_not_ready", "error_code": error.code.value}))
            shutdown_event.wait()
        else:
            HealthState.ready = True
            logging.info(json.dumps({
                "event": "worker_ready",
                "model_load_seconds": round(time.perf_counter() - load_started, 3),
            }))
            try:
                worker.run()
            finally:
                HealthState.ready = False
    except ValueError:
        logging.error(json.dumps({"event": "worker_not_configured", "error_code": "INVALID_CONFIGURATION"}))
        shutdown_event.wait()
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    main()
