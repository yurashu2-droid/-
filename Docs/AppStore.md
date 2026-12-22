# App Store 提出用メモ

App Store Connectにそのまま貼れる形でまとめています。数字は文字数の上限です。

## アプリ情報

| 項目 | 内容 |
|---|---|
| 名前（30） | MEZAME - 物語で起きる目覚まし |
| サブタイトル（30） | 起きた秒数で、朝の結末が変わる |
| カテゴリ | ライフスタイル／エンターテインメント |
| Bundle ID | `com.raitoworks.mezame.wake` |
| 価格 | 無料（App内課金あり） |

**キーワード（100）**

```text
目覚まし,アラーム,起きる,寝坊,二度寝,防止,ボイス,アニメ,異世界,転生,ミッション,幼馴染,朝,早起き,目覚まし時計,物語
```

**説明文（4000）**

```text
起きないと、幼馴染に殴られる目覚まし。

MEZAMEは、アラームの音が物語になっている目覚ましアプリです。
鳴ってから起きるまでの秒数で、その朝の結末が決まります。

■ 鳴ってから、何秒で起きる？
・20秒未満 … ★★★ 一番手に入りにくい結末
・20〜45秒 … ★★
・45〜90秒 … ★
・90秒以上 … 寝坊の結末

■ 選べる3つの目覚め
・闇落ちからの目覚め（無料）
　闇に呑まれたあなたを、幼馴染が拳で呼び戻す。
・異世界転生
　止まった心臓。女神の声。早く起きるほど、いい人生に。
・英雄の目覚め
　千年の封印。祈る巫女と、名を叫ぶ民。

どの物語も、買う前にアプリの中でためしに鳴らせます。

■ 二度寝をさせない
物語ごとのミニゲームをクリアすると目覚めます。
スヌーズは5分ごとに3回まで。使った朝は、★までしか手に入りません。

■ 集める
全12の結末を集めて、カードにして共有できます。

■ ご注意
iOS 26以降では、システムのアラームとして鳴ります。
iOS 17〜18では通知で鳴らすため、サイレントモードや集中モードでは鳴らないことがあります。
慣れるまでは、標準の時計アプリにも予備のアラームを入れておいてください。
```

## App内課金（どちらも「非消耗型」）

| 製品ID | 表示名 | 説明 | 価格の案 |
|---|---|---|---|
| `com.raitoworks.mezame.wake.story.isekai` | 異世界転生 | 女神の声で目覚める物語 | 300円 |
| `com.raitoworks.mezame.wake.story.hero` | 英雄の目覚め | 巫女と民の声で目覚める物語 | 300円 |

価格はApp Store Connectで決めます。アプリには登録した価格がそのまま表示されます。

## プライバシー

- 「データの収集」は **収集しない** を選びます。アカウント、解析、広告は入っていません。
- プライバシーポリシーのURLが必要です。次の文章をWebページとして公開してください。

```text
MEZAMEは、アカウントや個人情報を集めません。
アラームの時刻と目覚めの記録は、お使いのiPhoneの中だけに保存されます。
App内課金の手続きはAppleが行い、開発者が支払い情報を受け取ることはありません。
```

## 審査メモ（Review Notes）

```text
MEZAME is an alarm app. To test without waiting for an alarm:
1. Open the app and tap 「ためしに鳴らす」 (the large button at the bottom of the home screen). The alarm story starts immediately.
2. Tap the large button at the bottom each time the two bars along its lower edge meet, 5 times, to clear the mini-game and see the ending.
3. Settings (gear) > 「10秒後にシステムのアラームを鳴らす」 schedules a real AlarmKit alarm 10 seconds later.
In-app purchases: Home > tap a locked story, then use the button at the bottom. Restore is in Settings.
No account is needed.
```

## 出す前に確認すること

- [ ] 音声の権利：CapCutの合成音声を、有料アプリに入れて配布してよいか。だめなら `Content/voice` を差し替えて `Tools/make_audio.py` を実行
- [ ] 実機での確認：ロック画面からの起動、音量、サイレントモード、ミニゲーム
- [ ] 購入の確認：TestFlightで購入、キャンセル、復元
- [ ] リポジトリと「latest」リリースを非公開にする（今は誰でもソースとアプリを入手できる）
- [ ] スクリーンショット（6.9インチ）
- [ ] プライバシーポリシーとサポート用のURL
