# CAVOK 専用VM（海日和・航空気象・AIブリーフィング動画）

CAVOK（航空機の運航のための天候予察）で使う 海日和（UeEmon/OpenWeather）を、CHUCKのVMやNine-GageのVMとは別のVM（`cavok-1`）で動かす構成です。共通収集コンテナ（海象・気象と、航空気象のMETAR・TAF・国際SIGMET）と、AIブリーフィング動画（MP4）の作成サービスを載せます。

| サイト | URL | ログイン |
|---|---|---|
| 海日和（閲覧） | `https://<CAVOK_DOMAIN>/` | なし |
| 収集設定 | `https://<CAVOK_DOMAIN>/collector/` | Caddyのパスワード（`env/admin-auth.env`、ユーザー名 `admin`） |
| AIブリーフィング動画 | `https://<CAVOK_DOMAIN>/briefing/` | 同上（AIの利用料がかかるため） |

`CAVOK_DOMAIN` は、独自ドメインがなければこのVMの予約済み公開IPのドットをハイフンにした `<IP>.sslip.io` です。

## コンテナ

| サービス | 中身 | メモリ・CPUの上限 | ネットワーク |
|---|---|---|---|
| `ocean-data` | OpenWeatherの `collector/` をVMでビルド。航空気象（`/api/v1/aviation-metar`・`-taf`・`-isigmet`）はインターネットに出さず、`briefing` だけが読む | 256MB・0.5 | `edge` |
| `briefing` | OpenWeatherの `briefing/` をVMでビルド（Playwright公式イメージ、Chromium・ffmpeg） | 2GB・1.0 | `edge`、`voice` |
| `voicevox` | `voicevox/voicevox_engine:cpu-0.26.0`（amd64・arm64） | 2GB・1.0 | `voice`（`internal`。外に出られない） |
| `https-proxy` | Caddy 2.8.4。80／443だけを公開 | 256MB | `edge` |

OpenWeatherはCIのイメージを出していないので、`bin/fetch-apps.sh` が `apps/OpenWeather` にクローンし、`bin/up.sh` がVMでビルドします。Caddyのルートは、OpenWeatherの `collector/Caddyfile.dev` と同じです。

`bin/check-config.sh` が、OpenWeatherのファイルの不足（航空気象と動画のPRがmainに入っていない）、余分なサービス、ポートの公開、ネットワークの共有、管理パスワードの欠落を止めます。

## 無料枠とシェイプ

`chuck-1`（1 OCPU・6GB）と `ninegage-1`（1 OCPU・6GB）で、A1は合計2 OCPU・12GBを使っています。2026年6月から、A1のAlways Freeは2 OCPU・12GBに半減したと報じられています（従量課金アカウントに適用されるかは情報が分かれる）。半減後の枠なら、このVMの分は課金されます（1 OCPU・6GBで月およそ$14）。作る前に、OCIコンソールの「制限、割当て、使用状況」でA1のAlways Freeの上限を確かめてください。ブロック・ストレージはブート50GBを足して合計150GB（無料枠200GB）です。

1 OCPU・6GBでは `BRIEFING_FPS=8`（`.env`）にしています。2 OCPU以上なら10に戻せます。

## Oracle Cloudで作るもの（所有者の操作、または所有者の指示でMacから）

| 資源 | 内容 |
|---|---|
| サブネット `cavok-public` | VCN `chuck-vcn` の 10.0.2.0/24、公開、ルート表は既存（インターネットゲートウェイ） |
| セキュリティ・リスト `cavok-sl` | 受信: TCP 80／443・UDP 443 は 0.0.0.0/0、TCP 22 は所有者のIP/32 だけ、ICMP 3/4。送信: すべて（AIのAPI、国土地理院タイル、aviationweather.gov などの取得元） |
| VM `cavok-1` | `VM.Standard.A1.Flex` 1 OCPU・6GB、Ubuntu 24.04 aarch64、ブート50GB、SSH鍵は `~/.ssh/chuck_oci`、ユーザーデータはこのリポジトリの `cloud-init.yaml` |
| 予約済み公開IP `cavok-ip` | `cavok-1` に割り当てる |
| 動的グループ `cavok-backup` | `cavok-1` だけ（`instance.id = '<OCID>'`） |
| ポリシー `cavok-backup` | `Allow dynamic-group cavok-backup to manage objects in tenancy where target.bucket.name='chuck-backups'` |

## 初回の展開（VMで）

先に OpenWeather の航空気象（PR #1）と動画（PR #2）を main にマージしてください。入っていないと `bin/check-config.sh` が止めます。

```sh
cd ~/oracle-cloud-deploy/cavok
cp env.example .env              # CAVOK_DOMAIN=<IPのハイフン区切り>.sslip.io
bin/fetch-apps.sh                # OpenWeatherを取得し、env/admin-auth.env と env/briefing.env を作る
vi env/briefing.env              # 使うAIのキー（ANTHROPIC_API_KEY・OPENAI_API_KEY・GEMINI_API_KEY）。空のAIは選択肢に出ない
bin/check-config.sh
bin/up.sh
sudo cp systemd/cavok-* /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable --now cavok-update.timer cavok-backup.timer
```

管理パスワードは `grep password env/admin-auth.env` で読めます。`env/` の2つのファイルは、所有者のMacの `~/.chuck-deploy/cavok/` に権限600で控えます。AIのキーはこのリポジトリにもOpenWeatherにも入れません。キーを変えたら `docker compose up -d briefing` で読み直します。

## 確かめ方

- `https://<CAVOK_DOMAIN>/` で海日和が開き、`/api/v1/status` が200
- `/collector/` と `/briefing/` が認証なしで401、パスワード付きで200
- `/api/v1/aviation-metar` が外から404（内部専用）
- `/briefing/` で便を選んで動画を作り、MP4が再生できる（初回はVOICEVOXの起動に1分ほどかかる）
- 外から 8080・8090・50021 に届かない

## 更新

`cavok-update.timer` が5分ごとに、このリポジトリの `git pull`、OpenWeatherの取得、VOICEVOXとCaddyのイメージの取得を行い、何か変わっていれば `bin/check-config.sh` のあとに `bin/up.sh`（VMでビルド）します。briefingのイメージのビルドは初回に10分ほどかかります。OpenWeatherのブランチやタグで試すときは `.env` の `OPENWEATHER_REF` を変えます。

## バックアップ

`cavok-backup.timer` が毎日4:00（JST）ごろに `bin/backup.sh` を動かし、収集データ（`ocean.sqlite3`、公開の地点キャッシュは除く）を `chuck-backups/cavok/<日時>/ocean-data.tar.gz` に置きます。`BACKUP_KEEP_DAYS`（既定14日）より古いものは消えます。動画は収集データから作り直せるうえ新しい30件しか残さないので、対象外です。

戻すときは、`ocean-data` を止めて、ボリューム `cavok_ocean-data` の中身を `tar xzf` で置き換え、起動後に `/ready` を確かめます。足りない期間は再収集されます。

## 利用条件

航空気象の電文の原報は気象庁、VOICEVOXは話者ごとの規約（クレジット表記が必要）に従い、非商用でのみ運用します（OpenWeatherの `collector/LEGAL_REVIEW.md`、`briefing/README.md`）。動画は参考情報で、正式な航空気象情報・NOTAM・航行警報の代わりにはなりません。
