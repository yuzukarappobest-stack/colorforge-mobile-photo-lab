# ColorForge Web

GitHub Pages向けの静的Web版です。通常のiOSアプリ版とは別に、外出先のiPhone Safariで動作確認するためのMVPとして管理します。

## 使い方

ローカル確認:

```sh
cd web
python3 -m http.server 8080
```

ブラウザで `http://localhost:8080` を開きます。

GitHub Pagesでは、リポジトリの Pages 設定で公開元を `web/` または GitHub Actions に設定します。単純に公開する場合は、この `web` フォルダの中身をPages公開対象にします。

## iOSアプリ版との差

- Core ImageではなくCanvasベースの近似処理です。
- EXIFは現時点では保持しません。
- Lightroom/Googleフォトからの共有受け取りではなく、Safariのファイル選択で読み込みます。
- 写真アプリへの直接保存ではなく、JPEGダウンロードです。
