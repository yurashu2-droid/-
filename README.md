# MEZAME — 目覚めた瞬間が、結末になる

アラームの音が物語になっている目覚ましアプリです。鳴ってから起きるまでの秒数で、その朝の結末が決まります。結末は物語ごとに4つあり、集めていくことができます。

画面デザイン（Claude Design）：https://claude.ai/artifact/L8jYh7syTCF6YJGMucvXCq

## 遊び方

1. 夜、3つの物語から今夜の目覚めを選ぶ
   - **闇落ちからの目覚め**：幼馴染が拳で呼び戻す
   - **異世界転生**：女神が転生の説明を始める
   - **英雄の目覚め**：巫女が祈り、民が英雄の名を呼ぶ
2. 朝、アラームの音として物語が流れる。ロック画面の「目覚める」を押すとアプリが開く
3. 物語ごとのミニゲームをクリアすると目覚める
   - 闇落ち：拳が届く瞬間にタップ（5回）
   - 転生：鼓動に合わせてタップ（5回）
   - 英雄：光るヒビを狙って連打（ヒビは動く）
4. クリアした瞬間が、鳴ってから何秒目かで結末が決まる

| 鳴ってから | 結末 |
|---|---|
| 20秒未満 | ★★★（一番手に入りにくい） |
| 20〜45秒 | ★★ |
| 45〜90秒 | ★ |
| 90秒以上 | 寝坊の結末 |

- スヌーズは5分ごとに3回まで使えます。一度でもスヌーズした朝は、★までしか手に入りません
- テストで鳴らしたときは記録に入りません。設定で記録するように変えられます

## フォルダ構成

```text
Mezame/App        起動、状態管理（AppStore）
Mezame/Core       画面に依存しない部分：物語データ、結末の判定、記録、アラーム時刻（swift testでテスト）
Mezame/Services   AlarmKit／通知、アラームからの起動、音の再生、保存
Mezame/Views      画面：ホーム、物語選択、時刻設定、記録、鳴動中＋ミニゲーム、結末
Mezame/Resources  scenarios.json、ドラマ音声、結末の音声、効果音、アイコン
Content           台本（script.json）と、セリフ音声の元ファイル（voice/）
Tools             音声・アイコン・Xcodeプロジェクトの生成、IPAのビルドと検査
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

## iPhone用のIPAを作る

このリポジトリをGitHubに置き、**Actions → Build unsigned iOS IPA → Run workflow** を実行します。`main` か `master` にpushしたときも自動で走ります。

成功すると、最新のIPAが次のURLに置かれます。ログインなしでダウンロードできます。iLoaderで署名してインストールしてください。

https://github.com/yurashu2-droid/-/releases/download/latest/MEZAME.ipa

（同じものが **Artifacts → MEZAME-unsigned-IPA** にも7日間残ります。こちらはダウンロードにログインが必要です）

Macがある場合は `bash Tools/build_unsigned.sh` でも作れます。Xcode 26以降が必要です。

## 確認できていること・いないこと

**確認済み（Windows上）**
- 音声：セリフ74本の生成、ドラマ3本・結末12本・効果音8種の書き出し
- 字幕のタイミングが台本とずれていないこと（最大0.4秒）
- Xcodeプロジェクトの生成と、Swiftファイルの括弧の対応

**未確認**
- **Swiftのコンパイル**（このPCにXcodeがないため）。最初のビルドで直しが必要になる可能性があります
- `swift test`
- 実機でのアラーム、ロック画面からの起動、音量、ミニゲームの手触り

対応OSはiOS 17以降です。iOS 26以降はAlarmKitで鳴らします。iOS 17〜18は通知で代用するため、サイレントモードや集中モードでは鳴らないことがあります。慣れるまでは、標準の時計アプリにも予備のアラームを入れておいてください。
