# Oracle Cloud デプロイ 引き継ぎ書

作成日：2026年10月17日（JST）。CHUCKプロジェクトのスレッドから、Oracle Cloudの管理をこのリポジトリと専用のClaudeプロジェクトへ移した。

## 1 決まっていること

- Oracle Cloudのホームリージョン東京（ap-tokyo-1）を使う。2026-10-17、所有者が「Always Freeのみ」の制約を解除し、従量課金アカウントでA1を無料枠内で取る方針にした。有料のVM種別や他リージョンへの切り替えは、引き続き所有者の指示を待つ。
- VM 1台にCHUCKと要件ナビを相乗りさせる。2026-10-20、所有者の指示でHACS・eNMEA2000（本体のみ）・BACCHUS-SYSTEMも同じVMに載せる。HACSはログインがないのでCHUCK管理サイトと同じパスワードの後ろに置く。eNMEA2000のNMEA受信ポート（UDP 10110・TCP 10111）はVM内だけに開き、外に開けるかは所有者の判断を待つ。公開の入口はCaddy 1つで、80／443だけを開ける。
- CHUCKは公開版（UeEmon/CHUCK-public-）を誰でも使える形で公開する。管理機能は `admin.<ドメイン>` に置き、CaddyのBasic認証の後で `X-Chuck-Admin` を付ける。本家は非公開のまま、公開版は本家の履歴を含めずに公開する（所有者の指示、2026-10-17）。要件ナビは自前の `AUTH_MODE=local` を使い、`LOCAL_SETUP_TOKEN` を設定する。
- 所有者は「80/443をインターネットに公開してよい」「要件ナビも同じVMに公開してよい」と明示的に許可済み。
- 公開IPは予約済みIPを使い、URLは `<IP>.sslip.io`、`admin.<IP>.sslip.io`、`arn.<IP>.sslip.io` にする。
- 2026-10-27、所有者の指示で altpnt（UeEmon/altpnt、代替PNTシミュレータのAPI）も同じVMに載せる。ログインがないのでCHUCK管理サイトと同じパスワードの後ろに置き、別プロジェクト（`-p altpnt`）でAPIだけを動かす。LiteLLMは起動しない。
- 2026-10-31、所有者の指示でCHUCK位置ゲートウェイのNMEA 0183受信をインターネットに開ける。eNMEA2000が10110を使っているのでTCP・UDP 10120を全体に開け、局ごとの受信キーを必須にする（`overrides/chuck.yaml`）。ゲートウェイの管理画面とHTTP APIは127.0.0.1のまま。
- 2026-11-05、所有者の指示でHACS・eNMEA2000・altpntをこのVMから外し、データも消す。GitHubのリポジトリは残す。10120はNMEA機器の送信先としてそのまま使う。
- 2026-11-14、所有者の指示でNine-Gage（UeEmon/Nine-Gage-Systems、Nゲージのレイアウト設計）も同じVMに載せる。`nine-gage.<ドメイン>` に置き、CHUCK管理サイトと同じパスワードの後ろにする（所有者が選択）。AIのキーは `env/ninegage.env`。
- 2026-11-14、所有者の指示でNine-Gageにユーザーのロール（管理者・一般）を設ける。API設定とユーザー管理は管理者だけ。一般も管理者が設定したAI（サーバーのキー）で提案できる（所有者が選択）。Caddyのパスワードは外し、Nine-Gage自身のログインにする。
- 2026-11-15、所有者の指示でNine-Gageの「段階1」を行う。Nine-Gageをほかのシステムと別のDockerネットワークに分け、VMでのビルドをやめてCIのイメージ（本番は `:stable`＝タグ `v*`、ステージングは `:main`）を使い、ステージング `nine-gage-staging.<ドメイン>`（専用パスワード）とCSPなどのヘッダーを足す。専用VMと独自ドメインへの移行（段階2）は所有者の判断待ち。
- 2026-11-15、所有者の指示でNine-Gageの「段階2」を進める。独自ドメインは保留（所有者が準備できたら指示）。専用VM `ninegage-1`（A1 1 OCPU・6GB、専用サブネットとセキュリティ・リスト）に移し、データはSQLite、毎日暗号化してObject Storageへ。構成は `ninegage/`。
- 2026-11-16、所有者の指示でNine-Gageのユーザーと設定（`env/ninegage.env` を含む）を `chuck-1` から `ninegage-1` へ移し、`chuck-1` のNine-Gage（本番・ステージング）を止める。古いURLは新しいVMへ転送する。`chuck-1` の移す前のデータはボリューム `ninegage-data` に残す。
- 2026-11-16、所有者の指示で基盤を整理する。残すのは `chuck-1` のCHUCK公開版・管理サイト／試験シミュレーター・公開データ取得／位置ゲートウェイ・要件ナビ・BACCHUSと、`ninegage-1`。海日和（`ocean-data`、UeEmon/OpenWeather）とNine-Gageの旧URL転送は `chuck-1` から外してデータも消す。ペーパークラフトジェネレーターは `ninegage-1` の別コンテナへ移し、VM `papercraft-1` とそのサブネット・セキュリティ・リストは削除する。
- 2026-11-25、所有者がドメイン `senrolab.com`（Cloudflare）を取得。所有者の指示で、DNS（Aレコード: ルート・staging・terminal・share → `ninegage-1`、DNSのみ）を設定し、`ninegage-1` の `NINEGAGE_DOMAIN` を `senrolab.com` に切り替えた。古い `138-3-216-172.sslip.io` 系は新しいドメインへ転送する。CloudflareのDNS用トークンは所有者のMacの `~/.chuck-deploy/ninegage/cloudflare.env`。
- 2026-11-25、所有者の指示で `www.senrolab.com` にトップページを作り、ログイン・登録・アカウントをそこへ移す。エディタ（プラットフォーム）は `platform.senrolab.com`（所有者が選択）。`senrolab.com` は `/` を www へ、ほかを platform へ転送。登録の確認メールとパスワード再設定のメールは OCI Email Delivery で送る（所有者の指示）。DNS に `platform` のAレコードを足してから、この構成を反映する。
- 2026-12-10、CAVOKプロジェクト（航空機の運航のための天候予察）の依頼で、海日和（UeEmon/OpenWeather）に航空気象（METAR・TAF・国際SIGMET）とAIブリーフィング動画（`briefing`・`voicevox`）を足して `chuck-1` に戻す（所有者が選択）。無料枠に収めるため、動画はCHUCKの宇宙天気ブリーフィングと同じ軽い作り（SVG＋ffmpeg、音声はGemini／ChatGPTのAPI。ChromiumとVOICEVOXは載せない）にする。専用VMは作らない。
- 2026-12-23、所有者の指示でCAVOKを土台から作り直す。海日和は廃止し、飛行計画からのブリーフィング資料・動画・AI予報士・参考資料の検索だけにする。コンテナは `ocean-data` と `briefing` をやめて `cavok` の1つ、サイト全体をCHUCK管理サイトと同じパスワードの後ろに置く。
- 2026-12-24、所有者の指示でCAVOKに利用者ごとのログインを付ける。登録は本人がメールアドレスで行い、BOT対策を入れる。サイト全体のパスワードはやめ、最初の管理者を登録する `/setup` だけに残す。メールはNine-Gageと同じOCI Email Deliveryを使う。
- 2026-12-24、所有者の指示でCAVOKもGitHub Sponsorsの対象にする。CHUCKと同じページへ案内し、記録とメーターはCHUCKの1つを使う（docs/CAVOK.md の「寄付」）。
- 2026-12-25、所有者の指示で、GitHub Sponsorsの寄付額の75%を寄付した本人のAI利用枠として返す。SenroLabと同じ率にし、本人がSenroLabかCAVOKのどちらか一方を選ぶ（docs/CAVOK.md の「寄付」）。同日の夕方、所有者の指示でCAVOK側の還元を保留にする。SenroLabの還元はそのまま続ける。
- 2026-12-26、所有者がドメイン `ueemon.com` を取得。CAVOKを `cavok.ueemon.com` でも開けるようにする（docs/CAVOK.md の「アドレス」）。前からのアドレスも残す。ほかのサイトのアドレスは変えない。
- 2026-12-26、所有者の指示で、CHUCKを `chuck.ueemon.com` へ移す。DNS（Aレコード: `chuck`・`*.chuck` → `chuck-1` 168.110.7.225、DNSのみ）を設定し、`.env` の `CHUCK_DOMAIN` を `chuck.ueemon.com` に、`CHUCK_SITE_URL` を `https://chuck.ueemon.com` にした。古い `168-110-7-225.sslip.io` 系（arn を除く）は新しい名前へ転送する。要件ナビ（`ARN_DOMAIN`）は変えていない。
- 2026-12-26、所有者の指示で、CAVOKの登録確認・パスワード再設定のメールを `noreply@ueemon.com` から送る。Nine-Gageは `noreply@senrolab.com` のまま（docs/CAVOK.md の「メール」）。
- 2026-12-26、所有者の指示で、要件ナビを `arn.ueemon.com` へ移す。DNS（Aレコード: `arn` → `chuck-1` 168.110.7.225、DNSのみ）を設定し、`.env` の `ARN_DOMAIN` を `arn.ueemon.com` に、`env/arn.env` の `PUBLIC_URL` を `https://arn.ueemon.com` にした。古い `arn.168-110-7-225.sslip.io` は新しい名前へ転送する（`caddy/Caddyfile` の最後）。要件ナビには Google などの OAuth の設定がないので、戻り先URLの登録し直しは不要。
- 2026-12-29、所有者の指示で、UeEmon systems のトップページを `https://www.ueemon.com` に置く（`caddy/ueemon/` の静的ファイル）。`ueemon.com` は www へ転送する。DNSのAレコード（`www`・`@` → `chuck-1` 168.110.7.225、DNSのみ）を足してからマージする。お問い合わせ先は `contact@ueemon.com`。受信は Cloudflare Email Routing で転送する（MX 3件とDKIMは Cloudflare が管理。SPFはCAVOKの送信と共用の1行）。
- 2027-01-01、所有者の依頼「eNMEAをueemon.comで動かす」で、eNMEA2000（本体とDBだけ）を別プロジェクト（`-p enmea`）でこのVMに戻し、`https://enmea.ueemon.com` に置く。Caddyとは `edge` ネットワークでつなぐ。受信部は所有者の自宅のIntel Macに残し、そこからSSHトンネルでVMの127.0.0.1:10111（NMEA・$PADSB）と127.0.0.1:10115（ADS-BのAVR）へ送る（所有者の指示）。インターネットには新しいポートを開けず、登録した受信部だけを受け付ける（`RECEIVER_AUTH=required`、UDPは受けない）。トンネル用の鍵はVMの `authorized_keys` に転送先をこの2つに限って登録する。生データの送出とDDSのポートは公開しない（10120はCHUCKが使用中）。保存データには上限を設ける（所有者の指示）：保存期間は24時間のまま、画面でも24時間より長くできない（`RETENTION_MAX_HOURS=24`）、件数は最大300万件（`MAX_EVENTS`、約3GB）。DNSのAレコード `enmea` → 168.110.7.225（DNSのみ）は所有者がCloudflareで作る（Mac の Cloudflare トークンは senrolab.com だけ）。
- 2027-01-01、所有者の指示で、eNMEA2000をログインなしで見られるようにする（`PUBLIC_VIEW=on`）。見えるのは「模擬」で登録した受信部のデータだけで、出力・監視リスト・管理は今までどおりログインが要る。
- 2027-01-01、所有者の指示「AIS情報はCloud上のeNMEA2000から受信する」で、eNMEA2000の受信原文の出力をVMの127.0.0.1:10130に出す（コンテナの10120。VMの10120はCHUCKが使用中）。認証がないのでインターネットには開けず、SIN-ORCASの動くMacからSSHトンネルで読む。トンネル用の鍵は受信部とは別に作り、VMの `authorized_keys` に `restrict,port-forwarding,permitopen="127.0.0.1:10130",command="/bin/false"` を付けて登録する（つなげる先はこのポートだけで、コマンドは実行できない）。
- 当面は1 OCPU・6GBで作り、空きが出たら2 OCPU・12GBに戻す（所有者の指示）。
- 検証が終わったら、確認なしで後片付けまで自動で行う（既存の資源には触れない）。所有者の指示。
- パスワード、ハッシュ以外の鍵、`.env` 類はリポジトリに入れない。このリポジトリは公開。

## 2 現在の状態（2026-10-17 14:00 UTC）

| 対象 | 状態 |
|---|---|
| テナンシー | `UeEmonCloud`、従量課金（PAYG、UPGRADED を確認）、ホーム ap-tokyo-1（AD-1のみ） |
| ネットワーク | VCN `chuck-vcn` 10.0.0.0/16、公開サブネット `chuck-public` 10.0.0.0/24、インターネットゲートウェイ `chuck-igw` |
| セキュリティ・リスト `chuck-sl` | TCP 80／443・UDP 443は0.0.0.0/0、TCP 22は所有者のMacのIP（作成時 60.120.190.28/32）だけ、ICMP 3/4 |
| VM `chuck-1` | 2026-10-17 13:34 UTC作成、RUNNING。A1 1 OCPU・6GB、ブート50GB、プライベートIP 10.0.0.93 |
| 予約済み公開IP `chuck-ip` | 168.110.7.225（chuck-1に割り当て済み） |
| 公開URL | CHUCK `https://chuck.ueemon.com`、管理 `https://admin.chuck.ueemon.com`（2026-12-26まで `168-110-7-225.sslip.io` 系。古い名前は新しい名前へ転送）、要件ナビ `https://arn.ueemon.com`（2026-12-26まで `https://arn.168-110-7-225.sslip.io`。古い名前は新しい名前へ転送）。証明書はLet's Encrypt（2027-01-15まで） |
| VMの構成 | Docker公式版（Compose v5.6.0）。旧cloud-initはIP割当前で外へ出られずパッケージ導入に失敗したため、本リポジトリの `cloud-init.yaml` の手順を手で実施。本リポジトリは `~/oracle-cloud-deploy` |
| 寄付 | 有効（GitHub Sponsors、1回 $5 のTier、Webhook登録済み）。秘密の値はMacの `~/.chuck-deploy/sponsors_webhook_secret` |
| 自動更新 | `chuck-update.timer` が5分ごとにマージ済みの変更を取り込んで反映する（READMEの「自動更新」）。Macは不要 |
| 運営費 | 動的グループ `chuck-cost-reader`（chuck-1のみ）とポリシー `chuck-cost-reader`（`read usage-reports`）を作成済み。`chuck-cost.timer` が毎日請求額を寄付メーターに送る（READMEの「運営費の自動反映」） |
| 要件ナビ | 初期設定待ち（組織と最初の管理者は未作成）。所有者が `LOCAL_SETUP_TOKEN` で行う |
| ログイン | MacのOCI CLIはブラウザ・セッション（`oci session authenticate --profile-name DEFAULT --region ap-tokyo-1`）。切れたら所有者のブラウザ・ログインが必要 |

Mac（所有者のMacBook Air、arm64）に置いたもの（すべて権限600、リポジトリには入れない）：

- SSH鍵 `~/.ssh/chuck_oci`（`ssh -i ~/.ssh/chuck_oci ubuntu@168.110.7.225`）
- CHUCK管理サイトのパスワード `~/.chuck-deploy/password` とハッシュ `password.bcrypt`
- `~/.chuck-deploy/chuck_admin_secret`、`arn_master_key`、`arn_setup_token`（VMが使う値。同じフォルダの古い `master_key`・`local_setup_token` は使っていない）
- 各資源のOCID `~/.chuck-deploy/oci-ids.env`（`INST`、`PIP`、`IP` を含む）
- OCI CLI 3.95.0（Homebrew）、`OCI_CLI_AUTH=security_token`、プロファイル DEFAULT
- 再試行スクリプト `~/.chuck-deploy/bin/launch-retry.sh`（成功して終了済み）

MacにはGitHubの認証がない。GitHubへの書き込みはクラウド側のスレッドで行う。MacのClaudeでOCIの資源を作る操作は、Macの自動許可で止まるため、所有者の明示の指示が要る。

## 3 VMができた後の手順（2026-10-17、手順1～6は完了）

1. 予約済み公開IPを作り、`chuck-1` のプライマリVNICのプライベートIPに割り当てる。`cloud-init status --wait` で初期設定の完了を待つ。
2. 旧cloud-initで入るのは Ubuntu の `docker.io` と古い `docker-compose-v2`。`include` の `env_file` にはCompose 2.24以上が必要なので、`docker compose version` を確認し、足りなければDocker公式リポジトリの `docker-compose-plugin` を入れる（本リポジトリの `cloud-init.yaml` と同じ手順）。
3. `/home/ubuntu/VOCAP-COMPATIBILITY-`（旧cloud-initのクローン）は不要なので消し、本リポジトリをクローンする。
4. READMEの「初回の展開」に従う。秘密の値（パスワードのハッシュ、`MASTER_KEY`、`LOCAL_SETUP_TOKEN`）はMacで作り、控えをMacの `~/.chuck-deploy` に権限600で残す。
5. **`bin/check-config.sh` が通るまで起動しない。** 要件ナビのcomposeは `AUTH_MODE` が空だと開発用ログイン（誰でも管理者）になる。
6. READMEの「確認」をすべて行う。加えて、外部からPostgreSQL（5432）とCHUCKのゲートウェイ（18083）に届かないことを確かめる。
7. 30分おき・最長6時間で、`oci compute instance update --shape-config` により2 OCPU・12GBへの変更を試す。変更でVMが再起動したら、コンテナが戻りHTTPSが応答することを確かめる。

## 4 検証済みのこと

- CHUCKのDocker完成イメージは、Apple Silicon（arm64）のMacで検証済み（キャッシュなしビルド、両サービス起動、東京→グアム、CSV、再起動後の履歴、VOACAP比較で差0）。
- Caddyの設定は `caddy validate` を通過。ローカルでの試験で、認証なし401・認証付き200、同一オリジンの保存は通り別オリジンは403になることを確認。
- `docker compose config` で2システムの結合を確認。`bin/check-config.sh` は `AUTH_MODE=dev` のとき失敗することを確認。
- 2026-10-17、実VM上でREADMEの「確認」をすべて通過（公開200・管理API 403、ヘッダー偽装無効、管理サイト401／200、東京→グアムと再起動後の結果URL、要件ナビのトークンなし403、5432・18083ほか外から不通、Let's Encryptの実証明書）。

## 5 関連

- CHUCK公開版：https://github.com/UeEmon/CHUCK-public-（公開版。設定は `docs/PUBLIC_DEPLOYMENT.md`、寄付は `docs/SPONSORS_SETUP.md`）
- CHUCK本家：https://github.com/UeEmon/VOCAP-COMPATIBILITY-（非公開。`docs/HANDOVER.md` にアプリ側の引き継ぎ）
- 要件ナビ：https://github.com/UeEmon/ai-requirements-navigator（公開イメージ `ghcr.io/ueemon/ai-requirements-navigator` はarm64対応）
- 無料枠の上限：A1合計4 OCPU・24GB、E2.1.Micro 2台、ブロック・ストレージ合計200GB、外向き通信 月10TB
