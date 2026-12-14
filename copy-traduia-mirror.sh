#!/usr/bin/env bash
set -euo pipefail

# Mirror a TraduIA offline repository into a writable local directory.
# The script is designed to run as an unprivileged user and refuses to
# write inside system directories.

umask 022

DEFAULT_SOURCE="http://lliurex.net/recursos/ai/traduia"
DEFAULT_OUTPUT_NAME="traduia-mirror"
MAX_RETRIES=3

# System paths are never valid destinations, even when running as root.
PROTECTED_EXACT="/ /opt"
PROTECTED_TREES="/usr /etc /var /boot /dev /proc /sys /bin /sbin /lib /lib32 /lib64 /run /root"

usage() {
    cat <<EOF
Usage: copy-traduia-mirror.sh [options]

Mirror a TraduIA offline repository into a local directory.

Options:
  --source <url|dir>     Source repository (default: $DEFAULT_SOURCE)
  --output-dir <dir>     Destination directory (default: \$PWD/$DEFAULT_OUTPUT_NAME)
  --help, -h             Show this help and exit

The destination must be writable by the current user and must not be inside
system directories. Existing files with matching size and SHA256 are skipped.
Each file is verified while downloading and retried up to $MAX_RETRIES times.

Examples:
  curl -fsSL http://lliurex.net/recursos/ai/traduia/copy-traduia-mirror.sh | bash
  bash copy-traduia-mirror.sh --output-dir /media/user/USB/traduia
EOF
}

die() {
    printf '[ERROR] %s\n' "$*" >&2
    exit 1
}

is_protected_path() {
    local p="${1%/}" t
    [ -n "$p" ] || p="/"
    [ "$p" = "/" ] && return 0
    for t in $PROTECTED_EXACT; do
        [ -n "$t" ] || continue
        [ "$p" = "$t" ] && return 0
    done
    for t in $PROTECTED_TREES; do
        [ "$p" = "$t" ] && return 0
        case "$p" in
            "$t"/*) return 0 ;;
        esac
    done
    return 1
}

# Read prompts from the terminal even when the script is piped to bash.
INPUT_FD=0
if [ ! -t 0 ]; then
    if { exec 3</dev/tty; } 2>/dev/null; then
        INPUT_FD=3
    else
        INPUT_FD=""
    fi
fi

ask() {
    local prompt="$1" default="$2" answer=""
    if [ -n "$INPUT_FD" ]; then
        printf '%s' "$prompt" >&2
        if ! read -r -u "$INPUT_FD" answer; then
            answer=""
        fi
    fi
    printf '%s' "${answer:-$default}"
}

SOURCE=""
OUTPUT_DIR=""

while [ "$#" -gt 0 ]; do
    case "$1" in
        --source)
            [ "$#" -ge 2 ] || die "--source requires a value"
            [ -n "$2" ] || die "--source requires a value"
            SOURCE="$2"
            shift 2
            ;;
        --source=*)
            SOURCE="${1#*=}"
            [ -n "$SOURCE" ] || die "--source requires a value"
            shift
            ;;
        --output-dir)
            [ "$#" -ge 2 ] || die "--output-dir requires a value"
            [ -n "$2" ] || die "--output-dir requires a value"
            OUTPUT_DIR="$2"
            shift 2
            ;;
        --output-dir=*)
            OUTPUT_DIR="${1#*=}"
            [ -n "$OUTPUT_DIR" ] || die "--output-dir requires a value"
            shift
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            die "Unknown option: $1"
            ;;
    esac
done

if [ "$(id -u)" -eq 0 ]; then
    echo "[WARN] Running as root is not required; prefer a normal user." >&2
fi

if [ -z "$SOURCE" ]; then
    SOURCE="$(ask "Source [$DEFAULT_SOURCE]: " "$DEFAULT_SOURCE")"
fi

if [ -z "$OUTPUT_DIR" ]; then
    default_output="$PWD/$DEFAULT_OUTPUT_NAME"
    OUTPUT_DIR="$(ask "Output directory [$default_output]: " "$default_output")"
fi

case "$OUTPUT_DIR" in
    "~") OUTPUT_DIR="$HOME" ;;
    "~/"*) OUTPUT_DIR="$HOME/${OUTPUT_DIR#~/}" ;;
esac

case "$OUTPUT_DIR" in
    /*) ;;
    *) OUTPUT_DIR="$PWD/$OUTPUT_DIR" ;;
esac

OUTPUT_DIR="$(realpath -m -- "$OUTPUT_DIR" 2>/dev/null)" || die "Invalid output directory."
[ -n "$OUTPUT_DIR" ] || die "Invalid output directory."

if is_protected_path "$OUTPUT_DIR"; then
    die "Refusing to use a system directory as destination: $OUTPUT_DIR"
fi

if [ -e "$OUTPUT_DIR" ]; then
    [ -d "$OUTPUT_DIR" ] || die "Destination is not a directory: $OUTPUT_DIR"
    [ -w "$OUTPUT_DIR" ] || die "Destination is not writable: $OUTPUT_DIR"
else
    parent="$(dirname -- "$OUTPUT_DIR")"
    while [ ! -e "$parent" ]; do
        parent="$(dirname -- "$parent")"
    done
    [ -d "$parent" ] && [ -w "$parent" ] || die "Cannot create destination: $OUTPUT_DIR"
fi

command -v python3 >/dev/null 2>&1 || die "python3 is required."

python3 - "$SOURCE" "$OUTPUT_DIR" "$MAX_RETRIES" <<'PY'
import hashlib
import json
import os
import shutil
import sys
import tempfile
import urllib.request
from urllib.parse import quote

source_arg = sys.argv[1].rstrip("/")
dest_arg = sys.argv[2]
max_retries = int(sys.argv[3])

PROTECTED_EXACT = {"/", "/opt"}
PROTECTED_TREES = (
    "/usr", "/etc", "/var", "/boot", "/dev", "/proc", "/sys",
    "/bin", "/sbin", "/lib", "/lib32", "/lib64", "/run", "/root",
)
MAX_MANIFEST_BYTES = 64 * 1024 * 1024
MAX_ENTRIES = 100000
MAX_PATH = 4096


def fail(message):
    print(f"[ERROR] {message}", file=sys.stderr)
    sys.exit(1)


def is_protected(path):
    p = path.rstrip("/") or "/"
    if p in PROTECTED_EXACT:
        return True
    for tree in PROTECTED_TREES:
        if p == tree or p.startswith(tree + "/"):
            return True
    return False


def safe_rel(rel):
    if not isinstance(rel, str) or not rel or "\x00" in rel:
        return False
    if rel.startswith("/") or "\\" in rel or len(rel) > MAX_PATH:
        return False
    norm = os.path.normpath(rel)
    if norm != rel or norm in (".", "..") or norm.startswith("../"):
        return False
    return True


def real_within(root, path):
    real_root = os.path.realpath(root)
    real_path = os.path.realpath(path)
    try:
        return real_path == real_root or os.path.commonpath([real_root, real_path]) == real_root
    except ValueError:
        return False


def sha256_file(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def url_join(base, rel):
    return base.rstrip("/") + "/" + quote(rel.lstrip("/"), safe="/")


def fetch_url(url, timeout=30):
    request = urllib.request.Request(url, headers={"User-Agent": "copy-traduia-mirror"})
    return urllib.request.urlopen(request, timeout=timeout)


def read_manifest_url(base):
    with fetch_url(url_join(base, "manifest.json")) as response:
        data = response.read(MAX_MANIFEST_BYTES + 1)
    if len(data) > MAX_MANIFEST_BYTES:
        fail("manifest.json is too large")
    return data


def resolve_source():
    raw = source_arg
    if raw.startswith("file://"):
        raw = raw[7:]
    if os.path.isdir(raw):
        root = os.path.realpath(raw)
        manifest_path = os.path.join(root, "manifest.json")
        if not os.path.isfile(manifest_path):
            fail(f"manifest.json not found in source directory: {root}")
        with open(manifest_path, "rb") as handle:
            data = handle.read()
        return "dir", root, data
    if raw.startswith("http://") or raw.startswith("https://"):
        try:
            data = read_manifest_url(raw)
        except Exception as exc:
            fail(f"Cannot read manifest.json from {raw}: {exc}")
        return "url", raw.rstrip("/"), data
    for scheme in ("https", "http"):
        candidate = f"{scheme}://{raw}"
        try:
            data = read_manifest_url(candidate)
            return "url", candidate, data
        except Exception:
            continue
    fail(f"Cannot read manifest.json from source: {source_arg}")


def parse_manifest(data):
    try:
        manifest = json.loads(data.decode("utf-8"))
    except Exception as exc:
        fail(f"Invalid manifest.json: {exc}")
    if not isinstance(manifest, dict):
        fail("Invalid manifest.json: not an object")
    version = manifest.get("version")
    if version is not None and version != 1:
        fail(f"Unsupported manifest version: {version}")
    mode = manifest.get("mode")
    if mode is not None and mode not in ("ct2", "marian", "both", "none"):
        fail(f"Invalid manifest mode: {mode}")
    files = manifest.get("files")
    if not isinstance(files, list) or not files:
        fail("manifest.json contains no files")
    if len(files) > MAX_ENTRIES:
        fail("manifest.json contains too many files")
    entries = []
    seen = set()
    for entry in files:
        if not isinstance(entry, dict):
            fail("Invalid manifest entry")
        rel = entry.get("path")
        if not safe_rel(rel):
            fail(f"Unsafe path in manifest: {rel!r}")
        if rel in seen:
            fail(f"Duplicate path in manifest: {rel}")
        seen.add(rel)
        size = entry.get("size")
        if not isinstance(size, int) or isinstance(size, bool) or size < 0:
            fail(f"Invalid size for: {rel}")
        sha = entry.get("sha256")
        if not isinstance(sha, str) or len(sha) != 64 or any(c not in "0123456789abcdefABCDEF" for c in sha):
            fail(f"Invalid sha256 for: {rel}")
        entries.append((rel, size, sha.lower()))
    return entries


def download_to_temp(kind, source, rel, size, sha, target):
    parent = os.path.dirname(target)
    if not real_within(dest, parent):
        fail(f"Refusing to write outside destination: {rel}")
    os.makedirs(parent, exist_ok=True)
    if not real_within(dest, parent):
        fail(f"Refusing to write outside destination: {rel}")

    last_error = ""
    for attempt in range(1, max_retries + 2):
        fd, temp_path = tempfile.mkstemp(prefix=".copy-traduia-", dir=parent)
        os.close(fd)
        try:
            if kind == "url":
                with fetch_url(url_join(source, rel)) as response, open(temp_path, "wb") as output:
                    shutil.copyfileobj(response, output, length=1024 * 1024)
            else:
                source_path = os.path.join(source, rel)
                if not real_within(source, source_path):
                    raise RuntimeError("source path escapes source directory")
                shutil.copyfile(source_path, temp_path)
            os.chmod(temp_path, 0o644)
            actual_size = os.path.getsize(temp_path)
            if actual_size != size:
                raise RuntimeError(f"size mismatch: got {actual_size}, expected {size}")
            actual_sha = sha256_file(temp_path)
            if actual_sha != sha:
                raise RuntimeError(f"sha256 mismatch: got {actual_sha}, expected {sha}")
            os.replace(temp_path, target)
            return
        except Exception as exc:
            last_error = str(exc)
            try:
                os.unlink(temp_path)
            except OSError:
                pass
            if attempt <= max_retries:
                print(f"[retry] {rel}: {last_error} (attempt {attempt}/{max_retries + 1})")
    fail(f"Failed to fetch {rel} after {max_retries} retries: {last_error}")


kind, source, manifest_data = resolve_source()
entries = parse_manifest(manifest_data)

dest = os.path.realpath(dest_arg)
if is_protected(dest):
    fail(f"Refusing to use a system directory as destination: {dest}")
if os.path.exists(dest) and not os.path.isdir(dest):
    fail(f"Destination is not a directory: {dest}")
try:
    os.makedirs(dest, exist_ok=True)
except OSError as exc:
    fail(f"Cannot create destination {dest}: {exc}")
dest = os.path.realpath(dest)
if is_protected(dest):
    fail(f"Refusing to use a system directory as destination: {dest}")
if not os.access(dest, os.W_OK | os.X_OK):
    fail(f"Destination is not writable: {dest}")

if kind == "dir":
    source_real = os.path.realpath(source)
    if dest == source_real or dest.startswith(source_real + os.sep) or source_real.startswith(dest + os.sep):
        fail("Source and destination directories overlap")

actions = []
needed = 0
for rel, size, sha in entries:
    target = os.path.join(dest, rel)
    if not real_within(dest, target):
        fail(f"Refusing to write outside destination: {rel}")
    if os.path.exists(target) and not os.path.isfile(target):
        fail(f"Destination path exists and is not a regular file: {rel}")
    if os.path.isfile(target) and os.path.getsize(target) == size and sha256_file(target) == sha:
        actions.append((rel, size, sha, True))
    else:
        actions.append((rel, size, sha, False))
        needed += size

free_space = shutil.disk_usage(dest).free
if needed > free_space:
    fail(f"Not enough free space: need {needed} bytes, available {free_space}")

print(f"[mirror] Source: {source} ({'directory' if kind == 'dir' else 'URL'})")
print(f"[mirror] Destination: {dest}")
print(f"[mirror] Files: {len(actions)}")

downloaded = 0
skipped = 0
for rel, size, sha, up_to_date in actions:
    target = os.path.join(dest, rel)
    if up_to_date:
        print(f"[skip] {rel}")
        skipped += 1
        continue
    print(f"[{'download' if kind == 'url' else 'copy'}] {rel}")
    download_to_temp(kind, source, rel, size, sha, target)
    downloaded += 1

manifest_target = os.path.join(dest, "manifest.json")
if not real_within(dest, manifest_target):
    fail("Refusing to write manifest outside destination")
fd, temp_manifest = tempfile.mkstemp(prefix=".manifest-", dir=dest)
os.close(fd)
try:
    with open(temp_manifest, "wb") as handle:
        handle.write(manifest_data)
    os.chmod(temp_manifest, 0o644)
    os.replace(temp_manifest, manifest_target)
except Exception:
    try:
        os.unlink(temp_manifest)
    except OSError:
        pass
    raise

for root, dirs, files in os.walk(dest):
    dirs[:] = [d for d in dirs if not os.path.islink(os.path.join(root, d))]
    try:
        os.chmod(root, 0o755)
    except OSError:
        pass
    for name in files:
        path = os.path.join(root, name)
        if os.path.islink(path):
            continue
        mode = 0o755 if (root == dest and name in ("install-offline.sh", "verify-models.py", "copy-traduia-mirror.sh")) else 0o644
        try:
            os.chmod(path, mode)
        except OSError:
            pass

print(f"[mirror] Downloaded: {downloaded}, skipped: {skipped}")
print("[mirror] All files verified with SHA256.")
print(f"[mirror] Repository ready: {dest}")
PY
