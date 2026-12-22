# MEZAME — 目覚めた瞬間が、結末になる

アラームの音が物語になっている目覚ましアプリです。鳴ってから起きるまでの秒数で、その朝の結末が決まります。結末は物語ごとに4つあり、集めていくことができます。

画面デザイン（Claude Design）：https://claude.ai/artifact/W2QPrzEVVkneVwuma33NZE（「E 封印」と、その物語ごとの色）

## 遊び方

1. 夜、3つの物語から今夜の目覚めを選ぶ（選んだ物語の色にアプリ全体が変わる）
   - **闇落ちからの目覚め**：幼馴染が拳で呼び戻す
   - **異世界転生**：女神が転生の説明を始める
   - **英雄の目覚め**：巫女が祈り、民が英雄の名を呼ぶ
2. 朝、アラームの音として物語が流れる。ロック画面の「目覚める」を押すとアプリが開く
3. 物語ごとのミニゲームをクリアすると目覚める
   - 闇落ち：拳が届く瞬間にタップ（5回）
   - 転生：鼓動に合わせてタップ（5回）
   - 英雄：光るヒビを狙って連打（ヒビは動く）
   - 20秒・45秒・90秒を過ぎるたびに鎖が断たれ、「目覚めよ」の言葉が画面を横切る。90秒を過ぎると、どの物語も寝坊の紫に変わる
4. クリアした瞬間が、鳴ってから何秒目かで結末が決まる

| 鳴ってから | 結末 |
|---|---|
| 20秒未満 | ★★★（一番手に入りにくい） |
| 20〜45秒 | ★★ |
| 45〜90秒 | ★ |
| 90秒以上 | 寝坊の結末 |

- スヌーズは5分ごとに3回まで使えます。一度でもスヌーズした朝は、★までしか手に入りません
- テストで鳴らしたときは記録に入りません。設定で記録するように変えられます

## 物語の購入

| 物語 | 使い方 |
|---|---|
| 闇落ちからの目覚め | 無料 |
| 異世界転生／英雄の目覚め | 買い切り（App内課金）。買う前にアプリの中でためしに鳴らせます |

- 購入の判定ルールは `Mezame/Core/StoryAccess.swift`、StoreKitとのやりとりは `Mezame/Services/StoryStore.swift` にあります
- 設定済みのアラームは、購入を確認できないとき（通信なし、返金など）でも鳴ります
- 製品IDの登録と提出用の文章は `Docs/AppStore.md` にまとめています
- App Store Connectに製品を登録するまでは、価格の代わりに「有料」と表示され、購入はできません

## フォルダ構成

```text
Mezame/App        起動、状態管理（AppStore）
Mezame/Core       画面に依存しない部分：物語データ、結末の判定、記録、アラーム時刻（swift testでテスト）
Mezame/Services   AlarmKit／通知、アラームからの起動、音の再生、保存
Mezame/Views      画面：ホーム、物語選択、時刻設定、記録、鳴動中＋ミニゲーム、結末
Mezame/Resources  scenarios.json、ドラマ音声、結末の音声、効果音、絵と書体
Content           台本と画面の言葉（script.json）と、セリフ音声の元ファイル（voice/）
Tools             音声・絵・書体・Xcodeプロジェクトの生成、画面写真の撮影、IPAのビルドと検査
Docs              App Store提出用の文章と確認リスト
Marketing         ショート動画の元データ（short01＝23秒、short02＝1週間・約60秒。各フォルダの `make.sh` で作り直せる）、アプリの画面写真（footage）
```

## 音声を作り直す（Windows）

台本は `Content/script.json` です。書き換えたら、次の順に実行します。

```powershell
python -I Tools\make_voices.py        # CapCutでセリフを生成（既にあるファイルは飛ばす）
uv run --no-project --with numpy --with scipy --with imageio-ffmpeg python -I Tools\make_audio.py
python -I Tools\generate_project.py   # リソースを増やしたり減らしたりしたとき
```

- 効果音はすべて `make_audio.py` の中で合成しています。外部の効果音素材は使っていません
- セリフはCapCutの音声合成です。公開や配布をする前に、CapCut側の利用条件を確認してください

## 絵・書体・画面写真を作り直す

```bash
python3 Tools/make_art.py      # 結末・鳴っている画面・アイコンの絵（SVGから書き出す。名前の頭を渡すとその絵だけ）
python3 Tools/make_fonts.py    # 画面に出す文字だけを抜き出した書体。画面の文章を変えたら必ず実行する
```

- 書体はShippori Mincho B1とGrenze Gotischです（SIL Open Font License 1.1、`Mezame/Resources/OFL.txt`）
- `Marketing/footage.txt` を書き換えてpushすると、GitHubのMacがアプリを動かして画面写真を撮り、`Marketing/footage` に保存します

## iPhone用のIPAを作る

このリポジトリをGitHubに置き、**Actions → Build unsigned iOS IPA → Run workflow** を実行します。`main` か `master` にpushしたときも自動で走ります。ほかのブランチで実行した場合は、ビルドとテストだけを行い、公開中のIPAは変わりません。

成功すると、最新のIPAが次のURLに置かれます。ログインなしでダウンロードできます。iLoaderで署名してインストールしてください。

https://github.com/yurashu2-droid/-/releases/download/latest/MEZAME.ipa

（同じものが **Artifacts → MEZAME-unsigned-IPA** にも7日間残ります。こちらはダウンロードにログインが必要です）

Macがある場合は `bash Tools/build_unsigned.sh` でも作れます。Xcode 26以降が必要です。

## 確認できていること・いないこと

**確認済み**
- 音声：セリフ74本の生成、ドラマ3本・結末12本・効果音8種の書き出し
- 字幕のタイミングが台本とずれていないこと（最大0.4秒）
- Xcode 26でのビルドと、IPAの中身の検査（GitHub Actions）
- `swift test` 14件（結末の判定、アラーム時刻、記録、購入のルール、画面の言葉）

**未確認**
- 実機でのアラーム、ロック画面からの起動、音量、ミニゲームの手触り
- 物語の購入・復元（App Store Connectへの製品登録とTestFlightが必要）
- 新しい画面の実機での見た目と動きのなめらかさ（シミュレータでは確認済み）

対応OSはiOS 17以降です。iOS 26以降はAlarmKitで鳴らします。iOS 17〜18は通知で代用するため、サイレントモードや集中モードでは鳴らないことがあります。慣れるまでは、標準の時計アプリにも予備のアラームを入れておいてください。
