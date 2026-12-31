# BloodCue Local をビルドする

Windows x64 が対象です。Linux x86-64 から Blood 0.0.28 と Zig 0.14.1 でクロスビルドします。Docker や Go は不要です。必要なツールと照合値は [対応する Core のビルドガイド](https://github.com/sh4869221b/bloodcue-core/blob/82566a31718c857ef973f5798a9117f7b8eb355e/docs/BUILD.md) にあります。

この例では `main` を取得します。PR の検証時は実行前に `BLOODCUE_REF` に対象のブランチ名を設定します。公開済みの版を再現するときは版タグを指定し、その版のビルドガイドと固定ツールを使ってください。

~~~bash
set -euo pipefail
git clone --recurse-submodules --branch "${BLOODCUE_REF:-main}" https://github.com/sh4869221b/bloodcue-local.git
cd bloodcue-local
git rev-parse HEAD
git ls-tree HEAD bloodcue-core
python3 bloodcue-core/tools/pin.py
export RUNNER_TEMP="$(mktemp -d)"
export GITHUB_ENV="$RUNNER_TEMP/tool-paths"
bloodcue-core/tools/ci-toolchain.sh
while IFS= read -r entry; do export "$entry"; done < "$GITHUB_ENV"
bloodcue-core/tools/ci-player.sh
(cd dist && sha256sum --check SHA256SUMS.txt)
sha256sum dist/BloodCueLocalProbe.exe
~~~

`dist/BloodCue-Local-win-x64.zip` が通常の入口を持つ未署名の配布用ファイルです。`dist/BloodCueLocalProbe.exe` は検査専用です。既存クローンでサブモジュールがない場合は `git submodule update --init` を実行します。Core の固定コミットは `82566a31718c857ef973f5798a9117f7b8eb355e` です。`--remote` を使うと別のコミットになり、照合が失敗する場合があります。

## Windows 検査

同じコミットと Core を取得した専用の Windows x64 検証用ディレクトリに Linux で作った `dist` を移します。PowerShell 7 の `$zipHash` と `$probeHash` には Linux で確認した SHA-256 を小文字で渡します。

~~~powershell
$ErrorActionPreference = 'Stop'
./bloodcue-core/tests/windows-smoke.ps1 -Sha256 $zipHash
./bloodcue-core/tests/family-probe.ps1 -Product Local -Sha256 $probeHash
./tests/native-probe.ps1 -Sha256 $probeHash -ZipSha256 $zipHash -SaveFrames
~~~

Local のファイル操作はテストが生成した一時ディレクトリ内の使い捨てファイルだけで検査します。実アカウントを使う必要はありません。音声出力のある実機では 2 行目のプローブに `-RequireVoice` を指定できます。

PR で 1080p60 の 1 倍・2 倍を配布版と比較する手順と、[NUCBOX での確認方法](https://github.com/sh4869221b/bloodcue-core/blob/82566a31718c857ef973f5798a9117f7b8eb355e/docs/PERFORMANCE.md#nucbox) は Core の [性能測定記録](https://github.com/sh4869221b/bloodcue-core/blob/82566a31718c857ef973f5798a9117f7b8eb355e/docs/PERFORMANCE.md) を参照してください。

画面と描画処理は、視聴状態アイコンを導入した v0.2.8 の検査用 EXE と比較します。100% と 150% の画像はそれぞれ完全一致を確認します。通常版 ZIP の再生比較は引き続き v0.2.2 が基準です。

同じリポジトリの PR で `[daily-performance]` を指定した場合、全検査を通過した通常版の ZIP と SHA256SUMS.txt を `local-diagnostics-<PR の head SHA>` として 7 日間保存します。比較用の実行ファイルや追加のテスト動画は含みません。

Windows の目視確認には [確認票](https://github.com/sh4869221b/bloodcue-core/blob/82566a31718c857ef973f5798a9117f7b8eb355e/docs/NUCBOX.md) を使います。main の Windows ジョブは通常版の検査成功後に `local-windows-<commit>` を 1 日間保存します。公開するときは対象の main と Core の CI 成功、レビュー、バージョンと既存タグを確認します。検査済みの ZIP と SHA256SUMS.txt のみを取り出し、アプリと Core のコミットおよび SHA-256 を再確認します。main と同一のコミットに未使用の版タグを作成し、その版のリリースノート（[v0.2.10 の例](releases/v0.2.10.md)）とこの 2 ファイルを GitHub Release に使います。公開時に再ビルドしません。Scoop は公開後に別途更新します。
