"""Read-only recursive file inventory. No third-party dependencies."""

import argparse
import csv
import hashlib
import json
import os
import stat
import sys
from contextlib import ExitStack
from pathlib import Path


CHUNK_SIZE = 1024 * 1024
FIELDS = ("relative_path", "size_bytes", "extension", "sha256")
REPORTS = ("inventory.csv", "inventory.json", "summary.json")


def is_link(info):
    return stat.S_ISLNK(info.st_mode) or bool(
        getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT
    )


def snapshot(info):
    return info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns


def sha256_file(path, expected):
    digest = hashlib.sha256()
    flags = os.O_RDONLY | getattr(os, "O_BINARY", 0)
    flags |= getattr(os, "O_NOFOLLOW", 0) | getattr(os, "O_NONBLOCK", 0)
    with open(path, "rb", opener=lambda name, _: os.open(name, flags)) as stream:
        opened = os.fstat(stream.fileno())
        if not stat.S_ISREG(opened.st_mode) or snapshot(opened) != snapshot(expected):
            raise OSError("file changed before hashing")
        remaining = expected.st_size
        while remaining:
            chunk = stream.read(min(CHUNK_SIZE, remaining))
            if not chunk:
                raise OSError("file ended before its recorded size")
            digest.update(chunk)
            remaining -= len(chunk)
        current = path.lstat()
        if (is_link(current) or snapshot(current) != snapshot(expected)
                or current.st_ctime_ns != expected.st_ctime_ns):
            raise OSError("file changed while hashing")
    return digest.hexdigest()


def scan(source):
    rows, errors, skipped, top_level = [], [], [], []

    def report_error(path, operation, exc):
        error = {"relative_path": path, "operation": operation,
                 "message": exc.strerror or str(exc)}
        errors.append(error)
        print(f"{operation} {path!r}: {error['message']}", file=sys.stderr)

    pending = [source]
    while pending:
        directory = pending.pop()
        try:
            info = directory.lstat()
            if is_link(info) or not stat.S_ISDIR(info.st_mode):
                raise OSError("directory changed before listing")
            with os.scandir(directory) as entries:
                for entry in entries:
                    path = directory / entry.name
                    relative = path.relative_to(source).as_posix()
                    if directory == source:
                        top_level.append(relative)
                    try:
                        info = path.lstat()
                    except OSError as exc:
                        report_error(relative, "stat", exc)
                        continue
                    if is_link(info):
                        skipped.append({"relative_path": relative, "reason": "link_or_reparse_point"})
                    elif stat.S_ISDIR(info.st_mode):
                        pending.append(path)
                    elif stat.S_ISREG(info.st_mode):
                        digest = None
                        try:
                            digest = sha256_file(path, info)
                        except OSError as exc:
                            report_error(relative, "hash", exc)
                        rows.append({"relative_path": relative, "size_bytes": info.st_size,
                                     "extension": path.suffix.lower(), "sha256": digest})
                    else:
                        skipped.append({"relative_path": relative, "reason": "not_a_regular_file"})
        except OSError as exc:
            report_error(directory.relative_to(source).as_posix(), "list", exc)

    rows.sort(key=lambda row: row["relative_path"])
    extensions = {}
    for row in rows:
        totals = extensions.setdefault(row["extension"], {"file_count": 0, "total_bytes": 0})
        totals["file_count"] += 1
        totals["total_bytes"] += row["size_bytes"]
    summary = {
        "status": "partial" if errors else "complete",
        "file_count": len(rows),
        "hashed_file_count": sum(row["sha256"] is not None for row in rows),
        "total_bytes": sum(row["size_bytes"] for row in rows),
        "extensions": dict(sorted(extensions.items())),
        "top_level_entries": sorted(top_level),
        "errors": sorted(errors, key=lambda error: error["relative_path"]),
        "skipped": sorted(skipped, key=lambda item: item["relative_path"]),
    }
    return rows, summary


def write_reports(output, rows, summary):
    output.mkdir(parents=True, exist_ok=True)
    created = []
    try:
        with ExitStack() as stack:
            streams = []
            for name in REPORTS:
                path = output / name
                stream = stack.enter_context(path.open("x", encoding="utf-8", newline=""))
                created.append(path)
                streams.append(stream)
            csv_file, json_file, summary_file = streams
            writer = csv.DictWriter(csv_file, fieldnames=FIELDS)
            writer.writeheader()
            writer.writerows(rows)
            for stream, data in ((json_file, rows), (summary_file, summary)):
                json.dump(data, stream, indent=2)
                stream.write("\n")
    except (OSError, UnicodeError):
        for path in created:
            try:
                path.unlink()
            except OSError as exc:
                print(f"Could not remove incomplete report {path}: {exc}", file=sys.stderr)
        raise


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, type=Path, help="directory to read")
    parser.add_argument("--output", required=True, type=Path, help="directory for new reports")
    args = parser.parse_args(argv)
    try:
        if is_link(args.source.lstat()):
            raise ValueError("source must not be a symlink or reparse point")
        source = args.source.resolve(strict=True)
        if not source.is_dir():
            raise ValueError("source must be a directory")
        output = args.output.resolve()
        if output.is_relative_to(source):
            raise ValueError("output must be outside the source directory")
        for name in REPORTS:
            if os.path.lexists(output / name):
                raise FileExistsError(f"report already exists: {output / name}")
        rows, summary = scan(source)
        write_reports(output, rows, summary)
    except (OSError, ValueError, RuntimeError) as exc:
        print(f"Inventory failed: {exc}", file=sys.stderr)
        return 2
    print(f"{summary['status']}: {summary['hashed_file_count']}/{len(rows)} files hashed; "
          f"{len(summary['skipped'])} skipped; {len(summary['errors'])} errors. Reports: {output}")
    return 1 if summary["errors"] else 0


if __name__ == "__main__":
    sys.exit(main())
