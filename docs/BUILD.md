# BloodCue Local をビルドする

Windows x64 が対象です。Linux x86-64 から Blood 0.0.30 と Zig 0.14.1 でクロスビルドします。Docker や Go は不要です。必要なツールと照合値は [対応する Core のビルドガイド](https://github.com/sh4869221b/bloodcue-core/blob/135da99b287e72d46b9ef790be105115b8f0f84d/docs/BUILD.md) にあります。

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

`dist/BloodCue-Local-win-x64.zip` が通常の入口を持つ未署名の配布用ファイルです。`dist/BloodCueLocalProbe.exe` は検査専用です。既存クローンでサブモジュールがない場合は `git submodule update --init` を実行します。Core の固定コミットは `135da99b287e72d46b9ef790be105115b8f0f84d` です。`--remote` を使うと別のコミットになり、照合が失敗する場合があります。

## Linux での早期検査

通常の CI ではビルドと並行して、次のコマンドで設定と成果物の受け渡し、ログイン画面の利用条件、計測コマンドの動作を確認します。Ubuntu 24.04 で `python3-yaml`、Node.js、PowerShell 7.3 以降を使います。

~~~bash
/usr/bin/python3 bloodcue-core/tools/ci_contracts.py Local
BLOODCUE_PRODUCT=Local node --test bloodcue-core/tests/official-page.test.mjs
pwsh -NoProfile -NonInteractive -File tests/measure.test.ps1
~~~

`Measure.ps1` は子プロセスから合成ログを受け取り、ファイルとデモの集計、音声なし・バッファー不足・終了記録欠落の拒否を検査します。Windows PowerShell 5.1 固有の挙動や実際の音声出力は対象外です。

## Windows 検査

配布版を 1 回、共通検査で検査版を 4 回、Local 固有の検査で 2 回起動します。ファイル操作の入力後はメッセージ処理と再描画の完了を確認します。エクスプローラー操作中の終了と動画を一時停止してからの終了は、独立したプロセスで検査します。

同じコミットと Core を取得した専用の Windows x64 検証用ディレクトリに Linux で作った `dist` を移します。64 ビット版 Python 3 を用意し、PowerShell 7 の `$zipHash` と `$probeHash` には Linux で確認した SHA-256 を小文字で渡します。

~~~powershell
$ErrorActionPreference = 'Stop'
./bloodcue-core/tests/windows-smoke.ps1 -Sha256 $zipHash
./bloodcue-core/tests/family-probe.ps1 -Product Local -Sha256 $probeHash
./tests/native-probe.ps1 -Sha256 $probeHash
~~~

通常版の ZIP を展開し、日本語と空白を含むファイル名で起動します。前後のシーク後に映像とコメントが進むことを確認します。共通の検査用 EXE はウィンドウ操作、ログイン処理、描画の復旧を検査します。音声出力を必須にする場合は `family-probe.ps1` に `-RequireVoice` を指定します。

`native-probe.ps1` は一時ディレクトリで用意した合成素材だけを使います。ファイルのロックや置き換え、ごみ箱、シェルの操作、150% 表示での弾幕と密度バーの画素、Media Foundation で復号した 2 倍速の PCM を検査します。フル HD の映像を一時停止した状態でウィンドウを閉じる試験は別のプロセスで行います。過去の比較条件は Core の [性能測定記録](https://github.com/sh4869221b/bloodcue-core/blob/135da99b287e72d46b9ef790be105115b8f0f84d/docs/PERFORMANCE.md) を参照してください。

同じリポジトリの PR 本文に `[windows-artifact]` を含めて検査を実行すると、全検査に合格した通常版の ZIP と `SHA256SUMS.txt` を `local-diagnostics-<PR の head SHA>` として 7 日間保存します。検査用 EXE と追加のテスト動画は含みません。

Windows の目視確認には [確認票](https://github.com/sh4869221b/bloodcue-core/blob/135da99b287e72d46b9ef790be105115b8f0f84d/docs/NUCBOX.md) を使います。main の Windows ジョブは通常版の検査成功後に `local-windows-<commit>` を 1 日間保存します。公開するときは対象の main と Core の CI 成功、レビュー、バージョンと既存タグを確認します。検査済みの ZIP と SHA256SUMS.txt のみを取り出し、アプリと Core のコミットおよび SHA-256 を再確認します。main と同一のコミットに未使用の版タグを作成し、その版のリリースノート（[v0.2.15 の例](releases/v0.2.15.md)）とこの 2 ファイルを GitHub Release に使います。公開時に再ビルドしません。Scoop は公開後に別途更新します。
