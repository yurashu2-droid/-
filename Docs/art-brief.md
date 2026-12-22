# 絵の下描き：Codexへの指示

MEZAME（起きた速さで物語の結末が変わる目覚まし）の、鳴っている画面に出る絵を描き直す。
**まず下絵を4枚だけ**作り、見てもらってから残りに進む。

## 作り方

- Codex CLI の画像生成を使う（モデルは 6.1 sol、mid）。1枚ずつ別々に生成する
- できた画像を `Docs/art-drafts/` に、下の表のファイル名で保存する
- 作業ブランチ `claude/wonderful-volta-vkvght` にコミットして push する。ほかのファイルは変えない
- 切り抜き、色の統一、アプリへの組み込みはこのあと別の作業で行うので、手を加えず生成したままでよい

## 全部に共通する見た目（プロンプトに毎回入れる）

> Bold graphic illustration for a Japanese "chunibyo" style poster. Thick confident ink outlines with varied line weight,
> flat colour only, no gradients, no soft shading, no texture. Strictly limited palette. Dramatic, slightly over-the-top,
> professional shonen manga cover quality with clean anatomy. Original character, not resembling any existing anime, manga
> or game character. No text, no letters, no logo, no frame. The subject is isolated on a plain solid magenta (#FF00FF)
> background with nothing else behind it. Portrait orientation, high resolution.

- 黒は `#0B0A10`、白は `#F4F1FA`。それに物語の色を1色だけ足す
- 文字は入れない（漢字と時計はアプリが書体で描く）
- マゼンタは切り抜き用の背景だけに使う

## 下絵4枚

| ファイル名 | 物語の色 | 描くもの |
|---|---|---|
| `dark_face.png` | 赤 `#D3122A` | 闇に呑まれかけた少年の顔から肩まで。逆立った黒髪、顔の右半分が赤い闇に侵されている。片目は赤く光り、もう片方の目にはまだ正気が残る。歯を食いしばってこちらをにらむ。画面の下半分に大きく、やや左寄り |
| `dark_fist.png` | 赤 `#D3122A` | 幼馴染の拳だけ。包帯を巻いた右の拳が、見ている側から奥へ殴りかかる強い遠近感。手首の少し下まで。指は正しく5本 |
| `isekai_goddess.png` | 緑 `#00A896` | 転生の女神の胸から上、正面。長い白髪、額に緑の宝石、背中から左右に大きく広がる白い羽。神々しいのに少し焦った、おかしみのある表情で、口を開けて呼びかけている。胸の中央は空けておく（アプリが動く心臓を重ねる） |
| `hero_sword.png` | 金 `#FFC21A` | 岩に刺さった古い剣と、切れかけた太い鎖が左右に。下から大勢の手のシルエットが剣へ伸びる。剣は画面の中央、柄が上。人の顔は描かない |
