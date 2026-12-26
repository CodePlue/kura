# Kura (Blood)

## Release Build & Verification

- After modifying any `.blood` source files in this repo, rebuild the release binary and run the self-test suite before finishing:
  ```sh
  blood build osk.cli.main --release --opt 3 --lto thin -o ./kura
  ./kura --selftest
  ```
- To cross-compile the standalone Windows x64 binary from Linux:
  ```sh
  ./scripts/build-windows.sh ./kura.exe
  ```
- To package both Linux and Windows release archives + checksums:
  ```sh
  ./scripts/package-release.sh ./dist
  ```

## Interactive 0–9 Preview Mode (`src/app/preview.blood`)

- `src/app/preview.blood` (`namespace osk.preview`) provides a native interactive preview harness so you can compare up to 9 visual/motion variations (plus `0` as baseline) directly on the live keyboard.
- **How to stage a new experiment**:
  1. Update `EXPERIMENT_NAME`, `variant_label(0..9)`, and the style/draw hooks in `src/app/preview.blood`.
  2. Set `DEFAULT_ACTIVE = true` — or launch with `--preview [0-9]` / `OSK_PREVIEW=1` (also works with `--render OUT.PNG --preview N`).
  3. Rebuild `kura`. Pressing `0`–`9` switches variants live with a top-bar toast, invalidates `KeyCache` automatically, and suppresses digit injection.
  4. Once a winner is chosen, fold the change into the main renderer and set `DEFAULT_ACTIVE = false` so `0`–`9` type normally again.
