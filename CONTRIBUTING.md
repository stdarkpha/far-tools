# Contributing to FarTools

Bug reports, fixes, file manager integrations and new ideas are welcome.

## Report a bug

Open an [issue](https://github.com/stdarkpha/far-tools/issues) with your system, Qt version (`qmake -query QT_VERSION`), the steps, and what you expected. For file operations, say whether any file was changed or lost. Remove private file names from screenshots.

## Send a change

1. For a large feature, open an issue first so the direction is agreed before you spend time on it.
2. Fork the repository and create a branch.
3. Follow [Install](README.md#install) for the requirements, then run `cargo run --locked`. Most QML edits reload while the app runs. If you use mise, run `mise trust` once first.
4. Read [AGENTS.md](AGENTS.md) for the layout, UI rules and shared helpers.
5. Run the checks and open a pull request that explains what changed and why. Add a screenshot for visible changes.

```sh
cargo fmt
cargo test --locked
for t in tests/*.cjs; do node "$t"; done
python3 -B tests/lumen.py    # Needs Qt's qmltestrunner
```

## Handle files with care

FarTools changes people's files, so a change must not:

- replace an existing file without asking,
- act on files the user did not select,
- delete or move anything based on an old scan without checking the files again.

Try file operations on copies, and add a test when you change one.

## Good first contributions

- Confirm the Dolphin, Nemo, Thunar, Nautilus and Yazi steps in the [README](README.md#file-manager-integration). They have not been tested on real installations yet.
- Conversions marked TODO in [SWAP.md](SWAP.md).
- A macOS Finder adapter.

## Publish a release (maintainers)

1. Change `version` in `Cargo.toml`, run `cargo build` so `Cargo.lock` follows, commit both and push `main`.
2. When the build on `main` passes, push a tag with the same version:

   ```sh
   git tag v0.1.0
   git push origin v0.1.0
   ```

GitHub Actions then builds the Linux and Windows files and publishes them under Releases. It stops if the tag and `Cargo.toml` differ.

## License

By contributing, you agree that your work is released under the [MIT License](LICENSE). Only submit code, icons and images you have the right to share.
