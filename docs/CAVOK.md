# CAVOK（航空気象ブリーフィング）

CAVOK（UeEmon/OpenWeather）は、飛行計画から気象図・電文・参考資料を集め、解析と解説を加えたブリーフィング資料と動画を作り、資料ごとに決まる担当のAIのキャラクターが質問に答えるアプリです。2026-12-23の作り直しで、海日和（洋上気象）は所有者の指示で廃止しました。

| URL | 内容 | ログイン |
|---|---|---|
| `https://<CAVOK_DOMAIN>/` | 全ての画面 | CAVOKの利用者ごとのログイン |
| `https://<CAVOK_DOMAIN>/setup` | 最初の管理者の登録（1回だけ） | CHUCK管理サイトと同じパスワード（知らない人が先に管理者にならないため） |

### アドレス（2026-12-26）

`CAVOK_DOMAIN` は、`.env` に書かなければ `cavok.ueemon.com` です。それまでの `https://weather.<CHUCK_DOMAIN>/` でも同じサイトが開きます。確認メールとパスワード再設定のメールのリンクは `CAVOK_DOMAIN` になります。

- **先に、DNSのAレコード（`cavok` → `chuck-1` の公開IP）を入れる。** そのあとでこの設定を反映します。逆にすると、証明書が取れるまで新しいアドレスは開かず、メールのリンクも使えません。前からのアドレスは、その間も開きます。
- Cloudflareの場合、プロキシは使わず「DNSのみ」にします（`senrolab.com` と同じ）。
- ログインはアドレスごとなので、新しいアドレスでは一度ログインし直します。利用者とデータは同じです。

## コンテナ

`cavok`（768MB・0.75 CPU）と、予備の音声の `voicevox`（上限1.2GB・0.75 CPU）です。収集、参考資料の検索、資料・動画の作成、質問への回答を1つのプロセスで動かします。ホストのポートは開けず、Caddyからだけ届きます。`bin/fetch-apps.sh` が `apps/OpenWeather` に取得し、`bin/up.sh` がVMでビルドします。ブラウザは載せません（`bin/check-config.sh` が止めます）。

`voicevox` は公式のイメージ `voicevox/voicevox_engine:cpu-0.26.2`（arm64、ディスク約4.5GB）です。Geminiの音声が使えないときだけ、動画をBOTの声で読みます。メモリはふだん約100MB、一度読むと約600MBになり、再起動するまで残ります（クラウドのx86で測った値）。`cavok` からだけ届き、外へは出られません。止めるときは `compose.yaml` の `CAVOK_VOICEVOX_URL` を空にして `voicevox` を外し、`bin/check-config.sh` の確認も外します。

既にあるVMの中で動くので、無料枠に数えられるOCPU・メモリ・ディスクの割り当ては増えません。このためにVMを足したり大きくしたりしないでください。

データはボリューム `briefing-data` に置きます。名前は前の版のままです。画面で保存したAIのキー（`settings/`、利用者ごと）を引き継ぐためです。「気象図」の画面の図（`atlas/`、100MB前後）は提供元から取り直せるので、バックアップに入れません。

外へ出る通信: aviationweather.gov、www.jma.go.jp、www.data.jma.go.jp、www.mlit.go.jp、www.faa.gov、laws.e-gov.go.jp（法令の条文）、safetyp.cab.mlit.go.jp（航空局の通達）、api.open-meteo.com、cyberjapandata.gsi.go.jp、msearch.gsi.go.jp（場外離着陸場の住所検索を押したときだけ）、選んだAIのAPI、smtp.email.ap-tokyo-1.oci.oraclecloud.com（確認メール）。

## 利用者ごとのログインに切り替える順番（2026-12-24）

1. **先に、OpenWeatherのPRをマージする。** 5分以内の自動更新で切り替わります。この時点では、今までのパスワードも残っています。
2. `https://weather.<CHUCK_DOMAIN>/setup` で、最初の管理者を登録する。
3. **次に、このリポジトリのPRをマージする。** 今までのパスワードが `/setup` だけになります。先にマージしても、ログインのない版は `bin/check-config.sh` が止めるので公開されません（その間、ほかのアプリの自動更新も待ちになります）。
4. 下のメールの設定を入れる。入れるまでは、管理者だけが使え、新しい登録は受け付けません。

### メール（OCI Email Delivery）

差出人は `noreply@ueemon.com` です（2026-12-26に `noreply@senrolab.com` から変更）。送信の仕組みとSMTP資格情報はNine-Gageと同じものを使います（[ninegage/README.md](../ninegage/README.md) の「メール」）。`env/cavok.env` に次の2行を足し、`bin/up.sh` を動かします。`CAVOK_SMTP_URL` の値は、`ninegage-1` の `env/ninegage.env` にある `NINEGAGE_SMTP_URL` と同じです。

```
CAVOK_SMTP_URL=smtp://<SMTPユーザー名>:<SMTPパスワード>@smtp.email.ap-tokyo-1.oci.oraclecloud.com:587
CAVOK_MAIL_FROM=CAVOK <noreply@ueemon.com>
```

差出人のドメインを変えるときは、先にOCI Email Delivery（東京）でメールドメイン・DKIM・承認済み送信者を作り、DNSに次の3つを足します（どれも「DNSのみ」）。DKIMが有効（ACTIVE）になってから `CAVOK_MAIL_FROM` を変えます。

| 種類 | 名前 | 値 |
|---|---|---|
| CNAME | `<セレクター>._domainkey`（今は `ueemon-tokyo-20261226`） | OCIの画面に出る値 |
| TXT（SPF） | `@` | `v=spf1 include:ap.rp.oracleemaildelivery.com ~all` |
| TXT（DMARC） | `_dmarc` | `v=DMARC1; p=none` |

### ログインできなくなったとき

メールが使えないときは、VMで次を実行し、出たリンクを1時間以内に開いてパスワードを決め直します。

```sh
docker compose exec cavok python -m cavok.users link メールアドレス
```

## 寄付（GitHub Sponsors）

CHUCKと同じページ（`.env` の `CHUCK_DONATION_URL`）への案内を、CAVOKの各画面の一番下と「設定」画面に出します。空にすると、両方のサイトで案内が消えます。

- GitHub Sponsorsの寄付はアカウントに届き、どのサイトからの寄付かは分かりません。記録と、運営費に対するメーターは、これまでどおりCHUCKに1つだけ置きます。同じVMの請求額を使うので、CAVOKの分も含みます。
- 寄付額の一部（既定75%）を寄付した本人のAI利用枠として返す機能は、2026-12-25から保留中です。今は寄付に対価は付けません。再開すると、寄付した人は、CAVOKの「設定」画面で、SenroLabとCAVOKのどちらか一方を選べます。再開の前に確かめることは、OpenWeatherの `docs/LEGAL_REVIEW.md` にあります。
- 再開に要る秘密の値は `env/cavok.env` の `CAVOK_SPONSORS_WEBHOOK_SECRET`（GitHub Sponsorsに登録するWebhook `https://weather.<CHUCK_DOMAIN>/api/sponsors/webhook` のSecret）と、`CAVOK_SENROLAB_SECRET`（`ninegage-1` の `env/ninegage.env` の `NINEGAGE_CAVOK_SECRET` と同じ値）です。控えは所有者のMacの `~/.chuck-deploy/` にあります。両方のファイルで行をコメントにしてあります。再開は、コメントを外して両方のVMで `bin/up.sh` を動かします。
- GitHub Sponsorsの紹介文に、CAVOKの運営費にも充てることを書いておきます（所有者がGitHubの画面で直します）。

## 作り直した版を出す順番

1. **先に、このリポジトリのPRをマージする。** OpenWeatherがまだ古いので `bin/check-config.sh` が止め、今のサイトはそのまま動き続けます。この間は、CHUCK・要件ナビ・BACCHUSの自動更新も待ちになります。
2. **続けて、OpenWeatherのPRをマージする。** 5分以内の自動更新がビルドして切り替えます。最初のビルドは数分かかります。
3. 起動して数分で、参考資料45件の取得が終わります。「資料」画面で件数を確かめます。

逆の順にすると、古いサイトの画面のファイルが先に消え、このリポジトリをマージするまでサイトが開けなくなります。

前の版の海日和のデータ（ボリューム `ocean-data`）と、前の版の動画（`briefing-data` の `briefings/`）は自動では消えません。要らなければ、所有者の確認のあとに消します。

`env/cavok.env` の `BRIEFING_WRITER`・`BRIEFING_CHECKER`・`BRIEFING_TTS` は、`CAVOK_WRITER`・`CAVOK_CHECKER`・`CAVOK_VOICE` に変わりました。空のまま使っていれば、直すものはありません。

## 確かめ方

- ログインしないで `https://weather.<CHUCK_DOMAIN>/` を開くと、ログイン画面に移る。`/api/documents` は401
- `/setup` は、CHUCK管理サイトのパスワードなしで401
- 別のメールアドレスで登録し、確認メールが届き、承認すると使える
- 飛行計画から資料を作り、気象図が並ぶ
- 資料の担当に質問し、図と解説が順に出る
- 動画を作り、再生できる
- その間も `https://<CHUCK_DOMAIN>/` と要件ナビが応答し、`docker stats` でメモリに余裕がある

## バックアップ

毎日の `bin/backup.sh` が、利用者（メールアドレスとパスワードのハッシュ）・収集データ・設定・参考資料の索引（自分で追加した資料を含む）を `cavok-data.tar.gz` に置きます。保存したAIのキー、資料、動画は入れません。資料は利用者ごとに新しい30件だけを残す作りで、飛行計画から作り直せます。

## 利用条件

非商用でのみ運用します。提供元ごとの条件は、OpenWeatherの `docs/LEGAL_REVIEW.md` にあります。資料と動画は参考情報で、正式な航空気象情報・NOTAM・航行警報の代わりにはなりません。
