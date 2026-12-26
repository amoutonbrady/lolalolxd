This is a Blood package (`package.blood` + `.blood` files).
Run `blood guide` for syntax/laws, `blood guide std` for typed stdlib signatures, and `blood guide list` for all topics.
Run `blood check` and `blood test` after edits (both auto-sync disk).
At the end of every task that changes the app, rebuild and install globally with `powershell -NoProfile -ExecutionPolicy Bypass -File scripts\install.ps1`.

## Releasing (Manual Upload)
GitHub Actions cannot build Blood yet, so releases are built locally and uploaded via `gh`:
1. Bump version in `package.blood` (`version: "X.Y.Z"`), `src/updater.blood` (`APP_VERSION`), and `assets/app.rc` (`FILEVERSION`/`PRODUCTVERSION`), then run `blood check` and `blood test`.
2. Build release binaries: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts\build-windows.ps1`.
3. Package `dist\lolalolxd-win64.zip` with `dist\{lolalolxd.exe,lolalolxd-cli.exe}`, `assets\*.{ico,png}`, `assets\fonts\*.ttf`, and `scripts\{install.ps1,uninstall.ps1}`.
4. Commit, tag `vX.Y.Z`, and push `main` and the tag.
5. Publish the release with `gh release create vX.Y.Z dist/lolalolxd.exe dist/lolalolxd-cli.exe dist/lolalolxd-win64.zip dist/SHA256SUMS.txt dist/manifest.json --title "lolalolxd vX.Y.Z" --generate-notes`.
