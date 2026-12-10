# CAVOK（海日和・航空気象・AIブリーフィング動画）

CAVOK（航空機の運航のための天候予察）は、海日和（UeEmon/OpenWeather）に航空気象とAIブリーフィング動画を足したものです。2026-11-16にこのVM（`chuck-1`）から外した海日和を、2026-12-10に所有者の選択で戻しました。

| URL | 内容 | ログイン |
|---|---|---|
| `https://weather.<CHUCK_DOMAIN>/` | 海日和（洋上気象・海象） | なし |
| `https://weather.<CHUCK_DOMAIN>/collector/` | 収集設定 | CHUCK管理サイトと同じパスワード |
| `https://weather.<CHUCK_DOMAIN>/briefing/` | AIブリーフィング動画（MP4） | 同上（AIの利用料がかかるため） |

## コンテナ

| サービス | 中身 | 上限 |
|---|---|---|
| `ocean-data` | OpenWeatherの `collector/`。海象・気象と、航空気象（METAR・TAF・国際SIGMET、aviationweather.gov）。航空気象のAPI（`/api/v1/aviation-*`）はインターネットに出さず、`briefing` だけが読む | 256MB・0.5 CPU |
| `briefing` | OpenWeatherの `briefing/`。原稿・事実確認はClaude／ChatGPT／Gemini、音声はGemini／ChatGPTのAPI、動画はSVGのスライドとffmpeg | 768MB・0.75 CPU |

どちらもホストのポートを開けず、Caddyからだけ届きます。OpenWeatherはCIのイメージを出していないので、`bin/fetch-apps.sh` が `apps/OpenWeather` に取得し、`bin/up.sh` がVMでビルドします。

## 無料枠に収めるための作り

A1の無料枠は2026年6月から2 OCPU・12GBに半減したと報じられていて、`chuck-1`（1 OCPU・6GB）と `ninegage-1`（1 OCPU・6GB）で使い切っています。そのため専用VMは作らず、`chuck-1` に載せます。

1 OCPU・6GBにCHUCK・要件ナビ・BACCHUSと相乗りするため、動画はCHUCKの宇宙天気ブリーフィング（CHUCK-public- の `app/briefing.py`）と同じ軽い作りにします。ヘッドレスブラウザ（Chromium・Cesium）とVOICEVOXは載せません（`bin/check-config.sh` が止めます）。増えるメモリは上限で合計約1GBです。ブロック・ストレージは増えません。

## 初めて出すときの順番

1. OpenWeatherの航空気象（PR #1）と、軽い作りにした動画（PR #2）をmainにマージする。入っていないうちにこの構成をマージすると、`bin/check-config.sh` が止めるため、自動更新はCHUCK・要件ナビ・BACCHUSを含めて何も反映しなくなります（動いているものはそのまま動き続ける）。必ずOpenWeather側を先にマージしてください。
2. この構成をマージする。自動更新が `apps/OpenWeather` を取得し、`env/cavok.env` を作り、ビルドして起動します。Caddyが `weather.` の証明書を取ります。
3. VMで `env/cavok.env` に使うAIのキーを入れ、`docker compose up -d briefing` で読み直す。キーは所有者のMacの `~/.chuck-deploy/` にも控えます。キーがないうちは、定型文の原稿と字幕だけの動画になります。

## 確かめ方

- `https://weather.<CHUCK_DOMAIN>/` で海日和が開き、`/api/v1/status` が200
- `/collector/` と `/briefing/` が認証なしで401、パスワード付きで200
- `/api/v1/aviation-metar` が外から404（内部専用）
- `/briefing/` で便を選んで動画を作り、MP4が再生できる
- 動画を作っている間も `https://<CHUCK_DOMAIN>/` と要件ナビが応答し、`docker stats` でメモリに余裕がある

## バックアップ

毎日の `bin/backup.sh` が、`ocean-data` ボリュームを `ocean-data.tar.gz` として置きます（SQLiteはバックアップAPIで写し、公開の地点キャッシュは除く）。動画は収集データから作り直せるので含めません。

## 利用条件

航空気象の電文の原報は気象庁です。非商用でのみ運用します（OpenWeatherの `collector/LEGAL_REVIEW.md`）。動画は参考情報で、正式な航空気象情報・NOTAM・航行警報の代わりにはなりません。
