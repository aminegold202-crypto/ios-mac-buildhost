#!/usr/bin/env python3
"""Upload a file to gofile.io via the current public upload endpoint.

The new endpoint (upload.gofile.io/uploadfile) creates a guest account and public
folder on the fly when no token is supplied. We retry a few times and write the
resulting download page (plus raw API response) into an optional result dir.
"""
import json
import os
import subprocess
import sys
import time

ENDPOINT = "https://upload.gofile.io/uploadfile"
UA = (
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
    "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
)


def upload(path, result_dir=None, attempts=3):
    if not os.path.isfile(path):
        print(f"missing file: {path}", file=sys.stderr)
        return 1
    size = os.path.getsize(path)
    print(f"gofile upload: {path} ({size} bytes)", flush=True)
    tmp_json = os.path.join("/tmp", f"gofile_upload_{os.getpid()}.json")
    if result_dir:
        os.makedirs(result_dir, exist_ok=True)
    max_time = os.environ.get("GOFILE_MAX_TIME", "2400")
    connect_timeout = os.environ.get("GOFILE_CONNECT_TIMEOUT", "30")
    for attempt in range(1, attempts + 1):
        print(f"attempt {attempt}/{attempts}", flush=True)
        cmd = [
            "curl", "-sS", "-m", max_time, "--connect-timeout", connect_timeout,
            "-X", "POST", ENDPOINT,
            "-H", "Origin: https://gofile.io",
            "-H", "Referer: https://gofile.io/",
            "-A", UA,
            "-F", f"file=@{path}",
            "-o", tmp_json,
            "-w", "%{http_code}",
        ]
        t0 = time.time()
        p = subprocess.run(cmd, capture_output=True, text=True)
        http = (p.stdout or "").strip()
        if p.stderr:
            print("curl stderr:", p.stderr.strip()[:1000], flush=True)
        print(f"http={http} elapsed={time.time() - t0:.1f}s", flush=True)
        try:
            raw = open(tmp_json, "r", errors="replace").read()
        except OSError:
            raw = ""
        try:
            os.remove(tmp_json)
        except OSError:
            pass
        try:
            d = json.loads(raw)
        except Exception as e:
            print(f"invalid json: {e} raw_len={len(raw)}", flush=True)
            time.sleep(5)
            continue
        status = d.get("status")
        data = d.get("data", {}) if isinstance(d.get("data"), dict) else {}
        safe = {k: v for k, v in data.items() if k not in ("guestToken", "token")}
        print(f"status={status} data={json.dumps(safe, sort_keys=True)[:1000]}", flush=True)
        if status == "ok" and data.get("downloadPage"):
            link = data["downloadPage"]
            if result_dir:
                with open(os.path.join(result_dir, "gofile_link.txt"), "w") as f:
                    f.write(link + "\n")
                with open(os.path.join(result_dir, "gofile_response.json"), "w") as f:
                    json.dump({"status": status, "data": safe}, f, indent=2, sort_keys=True)
            print(f"DOWNLOAD_PAGE={link}", flush=True)
            for k in ("id", "name", "size", "parentFolder", "parentFolderCode", "servers"):
                if k in data:
                    print(f"{k}={data[k]}", flush=True)
            return 0
        print(f"gofile status not ok: {status}", flush=True)
        time.sleep(5)
    print("gofile upload failed after retries", file=sys.stderr)
    return 1


def main():
    if len(sys.argv) < 2:
        print("usage: gofile_upload.py <file> [result_dir]", file=sys.stderr)
        return 2
    return upload(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None)


if __name__ == "__main__":
    sys.exit(main())
