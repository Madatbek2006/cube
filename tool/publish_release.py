#!/usr/bin/env python3
"""Publish a Cubeway release to Google Play with an in-app update priority.

The game decides "optional or mandatory update" from the release's in-app
update priority (lib/game/app_update.dart):

    0-3  optional  - the "Update available" window, download in background
    4-5  mandatory - a full-screen "Update required" screen, cannot be skipped

Play Console's web UI has no field for this priority: it can only be set
through the Google Play Developer API, when the release is created, and it
cannot be changed later. This script does exactly that. A release created by
hand in Play Console gets priority 0, so players just see an optional update.

Setup, once (details in store/UPDATES.md):
  pip3 install google-auth requests
  service account key -> ~/.config/cubeway/play-service-account.json
                         (or --key PATH / env CUBEWAY_PLAY_KEY)

Examples:
  # optional update, whole audience
  python3 tool/publish_release.py --priority 2
  # mandatory update (e.g. a broken save fixed), 20% staged rollout
  python3 tool/publish_release.py --priority 5 --rollout 0.2
  # bundle already uploaded (e.g. to internal testing) - just release it
  python3 tool/publish_release.py --version-code 1006 --priority 4
  # check everything, change nothing
  python3 tool/publish_release.py --priority 2 --dry-run

Release notes come from the "What's new" section of store/listing/<lang>.md
(same files as tool/check_listing.py), matched to the languages of the Play
store listing.
"""
import argparse
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = 'uz.madatbek.cubeway'
API = 'https://androidpublisher.googleapis.com/androidpublisher/v3/applications'
UPLOAD = 'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications'
SCOPE = 'https://www.googleapis.com/auth/androidpublisher'
DEFAULT_KEY = Path.home() / '.config/cubeway/play-service-account.json'
DEFAULT_AAB = ROOT / 'build/app/outputs/bundle/release/app-release.aab'
MANDATORY = 4  # AppUpdates.kMandatoryPriority


def fail(msg):
    print(f'error: {msg}', file=sys.stderr)
    sys.exit(1)


def pubspec_version():
    m = re.search(r'^version:\s*([\d.]+)\+(\d+)', (ROOT / 'pubspec.yaml').read_text(), re.M)
    if not m:
        fail('cannot read version from pubspec.yaml')
    return m.group(1), int(m.group(2))


def release_notes():
    """{'ru': text, 'en': text, ...} from the last `## ` section of each listing."""
    notes = {}
    for path in sorted((ROOT / 'store/listing').glob('*.md')):
        parts = path.read_text(encoding='utf-8').split('\n## ')[1:]
        if parts and '\n' in parts[-1]:
            text = parts[-1].split('\n', 1)[1].strip()
            if text:
                if len(text) > 500:
                    fail(f'{path.name}: release notes are {len(text)} chars (max 500)')
                notes[path.stem] = text
    return notes


def check(resp, what):
    if resp.status_code >= 300:
        try:
            detail = resp.json().get('error', {}).get('message', resp.text)
        except ValueError:
            detail = resp.text
        fail(f'{what}: HTTP {resp.status_code}: {detail}')
    return resp.json() if resp.content else {}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('--priority', type=int, required=True, choices=range(6),
                    help='in-app update priority: 0-3 optional, 4-5 mandatory')
    ap.add_argument('--track', default='production',
                    help='production (default), beta, alpha, internal')
    ap.add_argument('--rollout', type=float,
                    help='staged rollout fraction 0-1 (e.g. 0.2); default: everyone')
    ap.add_argument('--aab', type=Path, default=DEFAULT_AAB, help='bundle to upload')
    ap.add_argument('--version-code', type=int,
                    help='release an already uploaded bundle instead of uploading --aab')
    ap.add_argument('--key', type=Path,
                    default=Path(os.environ.get('CUBEWAY_PLAY_KEY', DEFAULT_KEY)),
                    help=f'service account JSON (default {DEFAULT_KEY})')
    ap.add_argument('--no-review', action='store_true',
                    help="commit with changesNotSentForReview (then press 'Send for review' in Play Console)")
    ap.add_argument('--dry-run', action='store_true',
                    help='validate the edit and discard it; nothing is published')
    args = ap.parse_args()

    if args.rollout is not None and not 0 < args.rollout <= 1:
        fail('--rollout must be in (0, 1]')
    if not args.key.is_file():
        fail(f'service account key not found: {args.key} (see store/UPDATES.md)')
    if args.version_code is None and not args.aab.is_file():
        fail(f'bundle not found: {args.aab} (flutter build appbundle --release)')

    try:
        from google.auth.transport.requests import AuthorizedSession
        from google.oauth2 import service_account
    except ImportError:
        fail('missing libraries: pip3 install google-auth requests')

    name, code = pubspec_version()
    creds = service_account.Credentials.from_service_account_file(str(args.key), scopes=[SCOPE])
    http = AuthorizedSession(creds)
    app = f'{API}/{PACKAGE}'

    kind = 'MANDATORY' if args.priority >= MANDATORY else 'optional'
    print(f'{PACKAGE} {name}: track={args.track}, priority={args.priority} ({kind} update)')

    edit = check(http.post(f'{app}/edits'), 'create edit')['id']
    try:
        # 1. Bundle.
        if args.version_code is None:
            size = args.aab.stat().st_size
            print(f'uploading {args.aab.name} ({size / 1e6:.1f} MB)...')
            start = http.post(
                f'{UPLOAD}/{PACKAGE}/edits/{edit}/bundles?uploadType=resumable',
                headers={'X-Upload-Content-Type': 'application/octet-stream',
                         'X-Upload-Content-Length': str(size)})
            check(start, 'start upload')
            with args.aab.open('rb') as f:
                bundle = check(http.put(start.headers['Location'], data=f,
                                        headers={'Content-Type': 'application/octet-stream'},
                                        timeout=1800), 'upload bundle')
            version_code = int(bundle['versionCode'])
            if version_code != code:
                print(f'warning: bundle versionCode {version_code} != pubspec {code}')
        else:
            version_code = args.version_code
        print(f'versionCode {version_code}')

        # 2. Release notes in the languages of the store listing.
        listings = check(http.get(f'{app}/edits/{edit}/listings'), 'read listings')
        langs = [l['language'] for l in listings.get('listings', [])]
        notes = release_notes()
        release_notes_body = []
        for lang in langs:
            text = notes.get(lang.split('-')[0])
            if text:
                release_notes_body.append({'language': lang, 'text': text})
        print('release notes: ' + (', '.join(n['language'] for n in release_notes_body) or 'none'))

        # 3. Release on the track, with the priority.
        release = {
            'name': name,
            'versionCodes': [str(version_code)],
            'inAppUpdatePriority': args.priority,
            'releaseNotes': release_notes_body,
            'status': 'completed',
        }
        if args.rollout is not None and args.rollout < 1:
            release['status'] = 'inProgress'
            release['userFraction'] = args.rollout
        check(http.put(f'{app}/edits/{edit}/tracks/{args.track}',
                       json={'track': args.track, 'releases': [release]}), 'update track')

        # 4. Commit (or just validate).
        if args.dry_run:
            check(http.post(f'{app}/edits/{edit}:validate'), 'validate')
            print('dry run: edit is valid, discarded - nothing published')
            http.delete(f'{app}/edits/{edit}')
            return
        query = '?changesNotSentForReview=true' if args.no_review else ''
        resp = http.post(f'{app}/edits/{edit}:commit{query}')
        if resp.status_code >= 300 and 'changesNotSentForReview' in resp.text:
            fail('Play wants manual review submission: rerun with --no-review, '
                 "then press 'Send for review' in Play Console")
        check(resp, 'commit')
        print(f'done: {name} ({version_code}) -> {args.track}, '
              f'{kind} update (priority {args.priority})')
    except SystemExit:
        http.delete(f'{app}/edits/{edit}')
        raise


if __name__ == '__main__':
    main()
