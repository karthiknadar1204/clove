#!/usr/bin/env python3
import argparse
import hashlib
import io
import json
import os
import signal
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET
import zipfile
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from urllib.parse import urlsplit

from verify_phase11_artifact import BUNDLE, ROOT, extract, feed_kind, require, verify, verify_app

BUILD = ROOT / 'build/phase11'
ACCOUNT = 'com.karthiknadar.clove.updates'
SPARKLE = '{http://www.andymatuschak.org/xml-namespaces/sparkle}'


def verify_local_preview(archive, sha256, expected_feed):
    feed = feed_kind(expected_feed)
    require(feed in ('disabled', 'loopback'), 'private-feed')
    BUILD.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=BUILD) as staging:
        app, digest = extract(archive, Path(staging), sha256)
        version, build = verify_app(app, expected_feed)
    return {'passed': True, 'scope': 'local-preview', 'zip_sha256': digest,
            'version': version, 'build': build, 'developer_id': True,
            'notarization': 'unchecked', 'gatekeeper': 'unchecked', 'feed': feed, 'dodo': 'test'}


def sparkle_bin():
    for directory in (BUILD / 'dd', ROOT / 'build/DerivedData'):
        bin_dir = directory / 'SourcePackages/artifacts/sparkle/Sparkle/bin'
        if all(os.access(bin_dir / tool_name, os.X_OK) for tool_name in ('generate_appcast', 'sign_update')):
            return bin_dir
    raise SystemExit('Resolve the pinned Sparkle tools before testing updates.')


def tool(name, *args):
    subprocess.run([sparkle_bin() / name, '--account', ACCOUNT, *args], check=True)


def sign(package, sha256, directory, prefix, bundle_id, run_tool):
    archive = directory / 'Morrow.zip'
    shutil.copyfile(package, archive)
    require(hashlib.sha256(archive.read_bytes()).hexdigest() == sha256.lower(), 'staged-archive')
    notes = archive.with_suffix('.txt')
    notes.write_text('Morrow verifies signed updates before installation. This private preview uses test licenses only.')
    run_tool('generate_appcast', '--maximum-deltas', '0', '--embed-release-notes', '--download-url-prefix', prefix, directory)
    feed = directory / 'appcast.xml'
    run_tool('sign_update', '--verify', feed)
    channel = ET.parse(feed).find('channel')
    require(channel.findtext(SPARKLE + 'bundleIdentifier') == bundle_id, 'feed-identity')
    require(len(channel.findall('item')) == 1, 'feed-version-count')
    enclosure = channel.find('item/enclosure')
    require(enclosure.get('url') == prefix + archive.name, 'feed-download')
    require(int(enclosure.get('length')) == archive.stat().st_size, 'feed-length')
    signature = enclosure.attrib[SPARKLE + 'edSignature']
    run_tool('sign_update', '--verify', archive, signature)
    return feed, archive


def handler(feed, archive, mode):
    remaining = ['/appcast.xml', '/Morrow.zip'] if mode == 'sequence' else []

    class PrivateUpdate(BaseHTTPRequestHandler):
        def do_GET(self):
            route = urlsplit(self.path).path
            tamper = remaining and remaining[0] == route
            if route == '/appcast.xml':
                payload = feed.read_bytes()
                if tamper or mode == 'invalid-feed':
                    require(b'<title>' in payload, 'feed-title')
                    payload = payload.replace(b'<title>', b'<title>Changed ', 1)
                content_type = 'application/xml'
            elif route == '/Morrow.zip':
                payload = archive.read_bytes()
                if tamper or mode == 'invalid-archive':
                    require(payload.startswith(b'PK\x03\x04'), 'zip-local-header')
                    payload = payload[:10] + bytes([payload[10] ^ 1]) + payload[11:]
                    with zipfile.ZipFile(io.BytesIO(payload)) as modified:
                        require(modified.testzip() is None, 'zip-structure')
                content_type = 'application/zip'
            else:
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header('Content-Type', content_type)
            self.send_header('Cache-Control', 'no-store')
            self.send_header('Content-Length', str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)
            if tamper:
                remaining.pop(0)
            print('Served', route, hashlib.sha256(payload).hexdigest(), flush=True)

        def log_message(self, format, *args):
            print(self.command, urlsplit(self.path).path, flush=True)
    return PrivateUpdate


def main():
    parser = argparse.ArgumentParser(allow_abbrev=False)
    parser.add_argument('archive', type=Path)
    parser.add_argument('--sha256', required=True)
    parser.add_argument('--port', type=int, required=True)
    parser.add_argument('--mode', choices=('valid', 'invalid-feed', 'invalid-archive', 'sequence'), required=True)
    parser.add_argument('--local-preview', action='store_true',
                        help='Use a private Developer ID ZIP on loopback without checking notarization or Gatekeeper.')
    args = parser.parse_args()
    require(1024 <= args.port <= 65535, 'port')
    args.expected_feed = ''
    report = verify_local_preview(args.archive, args.sha256, args.expected_feed) if args.local_preview else verify(args)
    print(json.dumps(report), flush=True)
    prefix = f'http://127.0.0.1:{args.port}/'
    with tempfile.TemporaryDirectory(dir=BUILD) as staging:
        feed, zip_file = sign(args.archive, args.sha256, Path(staging), prefix, BUNDLE, tool)
        with HTTPServer(('127.0.0.1', args.port), handler(feed, zip_file, args.mode)) as server:
            print(f'Serving {args.mode} on {prefix}', flush=True)
            try:
                server.serve_forever()
            except KeyboardInterrupt:
                pass


if __name__ == '__main__':
    os.umask(0o077)
    signal.signal(signal.SIGTERM, signal.default_int_handler)
    main()
