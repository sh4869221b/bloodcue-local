# BloodCue Local

[**Windows x64 v0.2.8**](https://github.com/sh4869221b/bloodcue-local/releases/tag/v0.2.8) ・ [更新内容](docs/releases/v0.2.8.md) ・ [Windows CI](https://github.com/sh4869221b/bloodcue-local/actions/workflows/windows.yml) ・ [機能対照表](docs/PARITY.md) ・ [ビルド](docs/BUILD.md)

手元の動画とニコニコのコメントを一緒に再生する Windows x64 プレイヤーです。以前の **Niconeon Blood** の履歴とタグをこのリポジトリで引き継ぎます。

![Local で合成動画と弾幕を再生する画面](https://raw.githubusercontent.com/sh4869221b/bloodcue-core/9221725197fd8ce1bfd8b327c06caa4583a962d8/docs/screenshots/local-library.png)

`Ctrl+O` で動画を選ぶか、ファイルやフォルダーをドロップします。左の一覧は検索、並び替え、列幅、サムネイル表示を変更できます。動画の隣の `本編.comments.json` を優先します。`Ctrl+L` で一覧、`C` で弾幕表示を切り替えます。

従来の保存先 `%LOCALAPPDATA%\NiconeonBlood` を維持します。旧ログインの引き継ぎは明示操作が必要です。既存のタグと Scoop の `niconeon-blood` は旧版を指します。旧バージョンの手順は [v0.1.1 の文書](docs/v0.1.1/README.md) にあります。

## 通常コメント

ログイン確認済みならそのアカウントで、未ログインや失効時には公開分を自動で取得します。同名のコメントファイルがない場合は、ファイル名から判別した動画 ID を使います。自動取得のためにログイン画面を開くことはありません。

認証済みの現在コメントは表示専用です。保存する場合は **公開コメントを再取得** で公開分を取得できます。過去分の目標は初期状態で 0 件です。有効にした場合は別に確認した公開分を起点に、過去分を同じログインでだけ読める保護ファイルへ保存します。

## 実験ブランチの D3D12

この PR の Windows x64 成果物で試せます。既定は **D3D11** です。**Ctrl+, → 一般 → 描画方式** で **D3D11（既定）**、**D3D12 混合**、**D3D12 ネイティブ** のいずれかを選び、同じ保存先で再起動します。下端の「使用中」が実際の方式です。初期化や描画に失敗した場合は D3D11 に自動で戻ります。

混合は従来の Media Foundation / D3D11 または CPU と Direct2D を使い、最終描画と提示を D3D12 にします。ネイティブは対応 GPU でプログレッシブ H.264（8 ビット 4:2:0 SDR）のデコード、色変換、拡大縮小、コメントと UI の合成、提示を D3D12 にします。非対応の動画や環境では D3D11 に自動で戻ります。[実機での比較とログ採取](https://github.com/sh4869221b/bloodcue-core/blob/9221725197fd8ce1bfd8b327c06caa4583a962d8/docs/NUCBOX.md) では、普段の設定と分けて同じ動画を 3 方式で確認できます。

## 再生とコメントの設定

- **一般** で、設定・概要欄・コメント一覧などを開いている間の一時停止を選べます。初期状態では移動・サイズ変更中も再生を続けます。
- **過去・ログイン** で、過去分の取得間隔を 30～300 秒（既定 60 秒）に変更できます。サーバーの待機指定が優先されます。
- **コメント → 共有NG** は既定で無効です。弱・中・強を切り替えると、再取得せずに弾幕・一覧・密度へ反映します。

## インストール

[配布ページ](https://github.com/sh4869221b/bloodcue-local/releases/tag/v0.2.8) の `BloodCue-Local-win-x64.zip` と `SHA256SUMS.txt` を照合して新しいフォルダーに展開します。[Scoop バケット](https://github.com/sh4869221b/scoop-bucket) に登録後は `scoop install sh4869221b/bloodcue-local` でも導入できます。旧 Niconeon Blood は先に終了します。旧版のデータを削除する必要はありません。

実行ファイルは未署名です。Windows 10 / 11 x64、AVX2、Media Foundation、Direct3D 11 と音声出力を使います。WebView2 は利用者が明示的に公式ログインを開いたときだけ必要です。認証済みセッションの再利用には Windows のユーザー保護を使用します。

[検証範囲](https://github.com/sh4869221b/bloodcue-core/blob/9221725197fd8ce1bfd8b327c06caa4583a962d8/docs/VERIFICATION.md) を確認し、別の検証用フォルダーへ展開します。PowerShell で次を実行すると、既存の保存先を使わずに 16 秒の合成デモを試せます。あらかじめ音量を下げてください。

~~~powershell
$trial = Join-Path $env:LOCALAPPDATA ('BloodCue-Trial-Local-' + [guid]::NewGuid().ToString('N'))
.\BloodCueLocal.exe --profile-dir $trial --demo
~~~

## 開発

[BloodCue Core](https://github.com/sh4869221b/bloodcue-core/blob/9221725197fd8ce1bfd8b327c06caa4583a962d8/README.md) のコミット `9221725197fd8ce1bfd8b327c06caa4583a962d8` をサブモジュールとして固定しています。両製品が共通の再生経路、音程保持、UI、テーマ、コメント管理と認証処理を使います。Blood 0.0.26 と Zig 0.14.1 でビルドします。実環境でのログイン、実配信・過去コメント、聴感、IME、実際のごみ箱の動作は自動検査の保証外です。

[操作ガイド](https://github.com/sh4869221b/bloodcue-core/blob/9221725197fd8ce1bfd8b327c06caa4583a962d8/GUIDE.md) · [設計](https://github.com/sh4869221b/bloodcue-core/blob/9221725197fd8ce1bfd8b327c06caa4583a962d8/docs/BLOOD.md) · [性能測定・比較手順](https://github.com/sh4869221b/bloodcue-core/blob/9221725197fd8ce1bfd8b327c06caa4583a962d8/docs/PERFORMANCE.md) · [実機確認票](https://github.com/sh4869221b/bloodcue-core/blob/9221725197fd8ce1bfd8b327c06caa4583a962d8/docs/NUCBOX.md) · [利用条件](LICENSE.md) · [第三者表記](NOTICES.md) · [BloodCue Stream](https://github.com/sh4869221b/bloodcue-stream)
