# MyHeardle

Guess the song from its first seconds. Everything (audio, covers, catalogs) lives in S3;
no Redis, no containers.

## S3 layout

```
songs/<id>.mp3          128kbps audio
thumbs/<id>.jpg         cover
meta/<id>.json          { id, title, artist }
catalog/<genre>.json    [{ id, title, artist }]   <- read by the webapp (cached 5 min)
```

The browser gets short-lived presigned URLs; the bucket stays private.

## Populate / update songs

Needs `yt-dlp`, `deno` (yt-dlp uses it to solve YouTube JS challenges), `ffmpeg`, `jq`, `aws`. Downloads one song at a time with random 5-15s pauses to avoid rate limits. Playlists are in `scripts/playlists.txt`.
Idempotent: re-run whenever playlists change, only new songs are downloaded.

```
S3_BUCKET=... AWS_ACCESS_KEY_ID=... AWS_SECRET_ACCESS_KEY=... ./scripts/ingest.sh [genre...]
```

YouTube blocks datacenter IPs: run it from a home connection, or pass
`YTDLP_COOKIES=cookies.txt` (Netscape format).

## Run

```
npm install && npx next build
S3_BUCKET=... AWS_REGION=eu-west-1 npx next start --port 8000   # plus AWS credentials
```

Set `HEARDLE_CHRISTMAS=1` to swap Festivalbar for Christmas.

## Restore production (2026-12-21)

Use the `revamp-s3` branch, not main. The enabled service should start on boot
on the original VM. For a replacement, use Ubuntu 24.04, user `exedev`, system
Node 22 (recorded 22.23.4, npm 10.9.9, npx at /usr/bin/npx), Git and AWS CLI.
Keep the existing private S3 bucket in eu-west-1 and IAM role. There is no
local database. The config backup contains role settings, not live credentials.
Use an authorized AWS session to fetch it; review before sourcing. Attach the
exe.dev AWS web identity integration and ensure the role trusts the new VM.

```bash
set -e
mkdir -p ~/heardle && cd ~/heardle
git clone -b revamp-s3 https://github.com/giuscri/heardle.git repo
export BUCKET='REPLACE_WITH_PRODUCTION_BUCKET'
(umask 077; aws s3 cp "s3://$BUCKET/restore/2026-12-21/heardle.env" .env --region eu-west-1)
chmod 600 .env
cat .env
```

In a fresh shell without bootstrap AWS credentials:

```bash
set -e
cd ~/heardle/repo
set -a; . ../.env; set +a
test -r "$AWS_WEB_IDENTITY_TOKEN_FILE"
aws sts get-caller-identity
aws s3 ls "s3://$S3_BUCKET/catalog/"
npm ci
npm run build
install -m 755 deploy/run-ingest.sh ../run-ingest.sh
sudo install -m 644 deploy/heardle.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now heardle
curl --retry 10 --retry-connrefused -fsS http://localhost:8000/ >/dev/null
```

Route HTTPS to port 8000, restore any domain and sharing settings, then
play a song to check signed media access. Check `journalctl -u heardle`
if needed. Unset HEARDLE_CHRISTMAS (even '0' is truthy) and restart the
service to leave Christmas mode. No ingest is needed to serve existing songs.
For updates, install the tools above and restore the Tailscale SOCKS5 proxy
on localhost:1055 with a working exit node, or unset YTDLP_PROXY if using
a direct connection. Run `~/heardle/run-ingest.sh [genre...]` manually;
progress goes to ~/heardle/ingest.log. Ingest requires S3 list/read/write.
