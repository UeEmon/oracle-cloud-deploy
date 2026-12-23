# CAVOK（航空気象ブリーフィング）

CAVOK（UeEmon/OpenWeather）は、飛行計画から気象図・電文・参考資料を集め、解析と解説を加えたブリーフィング資料と動画を作り、AI予報士が質問に答えるアプリです。2026-12-23の作り直しで、海日和（洋上気象）は所有者の指示で廃止しました。

| URL | 内容 | ログイン |
|---|---|---|
| `https://weather.<CHUCK_DOMAIN>/` | 全ての画面 | CHUCK管理サイトと同じパスワード（電文を公開しないためと、AIの利用料がかかるため） |

## コンテナ

`cavok` の1つだけです（768MB・0.75 CPU）。収集、参考資料の検索、資料・動画の作成、AI予報士を1つのプロセスで動かします。ホストのポートは開けず、Caddyからだけ届きます。`bin/fetch-apps.sh` が `apps/OpenWeather` に取得し、`bin/up.sh` がVMでビルドします。ブラウザとVOICEVOXは載せません（`bin/check-config.sh` が止めます）。

データはボリューム `briefing-data` に置きます。名前は前の版のままです。画面で保存したAIのキー（`settings/keys.json`）を引き継ぐためです。「気象図」の画面の図（`atlas/`、100MB前後）は提供元から取り直せるので、バックアップに入れません。

外へ出る通信: aviationweather.gov、www.jma.go.jp、www.data.jma.go.jp、www.mlit.go.jp、www.faa.gov、laws.e-gov.go.jp（法令の条文）、safetyp.cab.mlit.go.jp（航空局の通達）、api.open-meteo.com、cyberjapandata.gsi.go.jp、msearch.gsi.go.jp（場外離着陸場の住所検索を押したときだけ）、選んだAIのAPI。

## 作り直した版を出す順番

1. **先に、このリポジトリのPRをマージする。** OpenWeatherがまだ古いので `bin/check-config.sh` が止め、今のサイトはそのまま動き続けます。この間は、CHUCK・要件ナビ・BACCHUSの自動更新も待ちになります。
2. **続けて、OpenWeatherのPRをマージする。** 5分以内の自動更新がビルドして切り替えます。最初のビルドは数分かかります。
3. 起動して数分で、参考資料45件の取得が終わります。「資料」画面で件数を確かめます。

逆の順にすると、古いサイトの画面のファイルが先に消え、このリポジトリをマージするまでサイトが開けなくなります。

前の版の海日和のデータ（ボリューム `ocean-data`）と、前の版の動画（`briefing-data` の `briefings/`）は自動では消えません。要らなければ、所有者の確認のあとに消します。

`env/cavok.env` の `BRIEFING_WRITER`・`BRIEFING_CHECKER`・`BRIEFING_TTS` は、`CAVOK_WRITER`・`CAVOK_CHECKER`・`CAVOK_VOICE` に変わりました。空のまま使っていれば、直すものはありません。

## 確かめ方

- `https://weather.<CHUCK_DOMAIN>/` が、パスワードなしで401、ありで200
- 飛行計画から資料を作り、気象図が並ぶ
- AI予報士に質問し、図と解説が順に出る
- 動画を作り、再生できる
- その間も `https://<CHUCK_DOMAIN>/` と要件ナビが応答し、`docker stats` でメモリに余裕がある

## バックアップ

毎日の `bin/backup.sh` が、収集データ・設定・参考資料の索引（自分で追加した資料を含む）を `cavok-data.tar.gz` に置きます。保存したAIのキー、資料、動画は入れません。資料は新しい30件だけを残す作りで、飛行計画から作り直せます。

## 利用条件

非商用でのみ運用します。提供元ごとの条件は、OpenWeatherの `docs/LEGAL_REVIEW.md` にあります。資料と動画は参考情報で、正式な航空気象情報・NOTAM・航行警報の代わりにはなりません。
