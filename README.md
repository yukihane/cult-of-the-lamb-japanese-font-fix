# Cult of the Lamb の日本語フォント修正

日本語設定のとき、ゲーム同梱の **Noto Sans JP** を中国語・韓国語フォントより先に参照する BepInEx 5 用の非公式 MOD です。ゲームの翻訳や独自の英字フォントを維持し、漢字を日本語の字形で表示します。XUnity.AutoTranslator、外部フォント、Unity Editor は不要です。

動作確認環境は Steam の Windows x64 版 1.5.26.1060（Steam Build 27132732、Unity 2022.3.62f2、Mono）、BepInEx 5.4.23.6、PowerShell 7.7.1 です。

## インストール

ゲームを終了し、この README があるディレクトリーで PowerShell 7（`pwsh`）を開いて実行します。

```powershell
.\FontFix.ps1 Install
```

既定では、[Windows 版 Steam の標準ライブラリ](https://help.steampowered.com/ja/faqs/view/4BD4-4528-6B2E-8327)にあるゲームフォルダー（通常は `C:\Program Files (x86)\Steam\steamapps\common\Cult of the Lamb`）を参照します。別の場所にインストールした場合は、各コマンドの `-GameDir` にゲームの実行ファイルがあるフォルダーを指定してください。たとえば、D ドライブのライブラリを使う場合は次のように実行します。

```powershell
.\FontFix.ps1 Install -GameDir 'D:\SteamLibrary\steamapps\common\Cult of the Lamb'
```

完了したら Steam から通常どおり起動し、言語を日本語にします。毎回スクリプトを実行する必要はありません。以前の記事の方法を導入済みの場合は、フォントの強制上書きや翻訳が競合しないよう、先に XUnity.AutoTranslator を無効にしてください。スクリプトは他の MOD を削除しません。

### スクリプトが行うこと

1. 既存の BepInEx 5 を利用します。未導入の場合は [BepInEx 公式リリース](https://github.com/BepInEx/BepInEx/releases/tag/v5.4.23.6) の Windows x64 版を取得し、固定した SHA-256 と照合します。初回の取得にはネット接続が必要です。
2. Windows の .NET Framework 付属 `csc.exe` とゲーム内の DLL を使って [CotlJapaneseFont.cs](CotlJapaneseFont.cs) をビルドします。ビルド結果とダウンロードは `.cache` に置きます。
3. ゲームフォルダーの `BepInEx\plugins\CotlJapaneseFont.dll` に配置します。本スクリプトが導入したファイルとハッシュを `BepInEx\CotlJapaneseFont.json` に記録します。ゲームのアセットや `Assembly-CSharp.dll` は書き換えません。

別のローダーの `winhttp.dll` などがある場合は上書きせず停止します。ゲーム更新後は `Install` で再ビルドできます。導入済みの BepInEx 本体は自動更新しません。

## 確認と解除

| コマンド | 動作 |
| --- | --- |
| `.\FontFix.ps1 Status` | ローダー、MOD、導入記録の有無を表示。引数省略時も同じ |
| `.\FontFix.ps1 Build` | 作業フォルダー内で DLL をビルド。ゲームには配置しない |
| `.\FontFix.ps1 Baseline` | 今回の起動だけ優先順の変更を無効にして計測 |
| `.\FontFix.ps1 Verify` | 修正を有効にして計測 |
| `.\FontFix.ps1 Remove` | 本スクリプトが導入した MOD を解除 |

**計測するとき**は、Steam を起動し、ゲームは日本語設定で終了しておきます。`Baseline` と `Verify` は MOD 導入後に実行します。実際のゲームをバックグラウンドで起動し、メインメニューで集計して自動終了します。セーブデータを選択する操作は行いません。タイムアウト時はゲームが終了しているか確認してください。

`Verify` の `CHECK OK` は、日本語設定で、メニューの漢字が少なくとも一つ JP から描画され、JP に収録されているのに別フォントで描画された漢字がゼロだったことを示します。`Baseline` の `CHECK OK` は修正前の計測成功を示します。ログは `.cache\Verify.log` と `.cache\Baseline.log` に上書きされます。ログにはゲーム側のユーザー名などが含まれ得るため、共有時は `[CotlFont]` の行だけを抜き出してください。

**解除するとき**はゲームを終了して `Remove` を実行します。導入前からあった BepInEx は残ります。本スクリプトが導入した BepInEx も、他のプラグインやパッチャーの DLL がある場合、またはローダーの管理対象ファイルが変更されている場合は残ります。生成されたログ、設定、キャッシュも残ります。導入記録は解除に使うため手動で削除しないでください。

## 問題の経緯

日本語でプレイしているのに、一部の漢字が中国語の字形で表示される問題です。日本語と中国語で同じ Unicode コードポイントを使う漢字でも、地域によって標準的な字形が異なることがあります。このため、日本語訳の文字列が正しくても、描画に使うフォントによって見た目が変わります。

- **1.2.0 前後** — [Massive Monster の Discord に投稿した不具合報告](https://discord.com/channels/353179320644141057/1469376420894736394)には、比較用に 2 本の動画を挙げました。[1.1.5.230 の映像（2 分 32 秒）](https://youtu.be/YN2BBXYLkbg?t=152)では日本語の字形が表示され、[1.2.1.275 の映像（29 秒）](https://youtu.be/7-AEILkal3M?t=29)では中国語の字形が混在しています。この比較から 1.2.0 前後に表示が変わったと推測していますが、最初に発生したバージョンは未確定です。
- **1.5.20.1033（Windows PC）** — 2026 年 2 月 7 日、言語を日本語にすると「直」「復」「海」「刃」などが中国語の字形で常に表示されることを上記の Discord で報告しました。日本語設定では一貫して日本語の標準字形（JIS）を使うよう求め、[CJK フォントの技術解説](https://heistak.github.io/your-code-displays-japanese-wrong/)も紹介しました。
- **当時の回避策** — [調査記録](https://note.com/umiinujp/n/n4715e8cb0f0e)と [Steam ガイド「中華フォントBusting」](https://steamcommunity.com/sharedfiles/filedetails/?id=3670425905)で、BepInEx と XUnity.AutoTranslator を使って外部フォントを読み込む方法を紹介しました。
- **1.5.26.1060** — メインメニューで漢字ごとに描画元を調べたところ、ゲーム同梱の Noto Sans JP にある文字も中国語用フォントから描画されていました。そこで、この MOD では日本語設定のときだけ同梱フォントの参照順を変えるようにしました。

以前の手順を見直した理由は、XUnity.AutoTranslator v5.5.1 の [フォールバック追加処理](https://github.com/bbepis/XUnity.AutoTranslator/blob/v5.5.1/src/XUnity.AutoTranslator.Plugin.Core/AutoTranslationPlugin.cs#L194-L221)では、リストの末尾にフォントを追加しても先に見つかる漢字の字形を変更できないためです。また、以前の手順で正規表現を書き込んだ [`_Substitutions.txt` は正規表現に対応していません](https://github.com/bbepis/XUnity.AutoTranslator/blob/v5.5.1/README.md#substitutions)。

## 原因と検証結果

TextMesh Pro はメインフォントにない文字をフォールバックリストから順番に探します。同じ漢字が複数のフォントに収録されている場合、先に見つかった字形が使われます。今回のバージョンでは、日本語を選んでも共通リストで中国語用が日本語用に先行していました。起動ログに読み込み失敗の警告があっても、メニュー表示時には JP を含む各フォントが読み込まれていました。

| メニューでの実測 | CJK フォントの参照順 | JP から描画された漢字 | JP に収録済みなのに他から描画された漢字 |
| --- | --- | ---: | ---: |
| 修正なし | SC → TC → KR → JP | 0 / 37 | 37 |
| 修正あり | JP → SC → TC → KR | 43 / 43 | 0 |

TMP のアクティブなテキストについて、`textInfo.characterInfo` の `isVisible` が真の漢字（U+4E00～U+9FFF）を重複込みで数え、文字ごとの `fontAsset` を確認しました。別々の起動で検出した文字数は異なります。全画面や全漢字の網羅試験ではありません。

MOD は 0.5 秒ごとにゲームの言語とフォントの読み込み状況を確認し、日本語のときだけ `TMP_Settings.fallbackFontAssets` の JP を最初の SC・TC・KR の前に移します。日本語以外に切り替わったら移動前の位置へ戻します。JP にない文字は後続のフォントで補います。メインフォントや個別のフォールバックに字形がある場合はそちらが優先されます。将来のアップデートでフォント名、言語コード、シーン名が変わると修正や計測が動かなくなる可能性があります。
