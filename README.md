# vuudralist

A small Zig project that ships a CLI for producing 4×6 inch portrait PDF labels from an input PDF, and (optionally) a shared library exposing a few math helpers and PDF utilities for FFI consumers.

- CLI binary name: `vuudralist`
- Optional shared library name: `zigmath`

The CLI can operate with an all-in-Zig/MuPDF path (no external tools at runtime), which requires the system MuPDF library. There is also a fallback implementation in the library that shells out to `ghostscript` (and optionally `pdfcrop`), but the current CLI uses the MuPDF-backed path.

## Requirements

- Zig (recent stable)
- If using the MuPDF-backed build (recommended for the CLI): system `libmupdf`
  - Arch Linux: `sudo pacman -S mupdf`
- If using the external-tools fallback (library API `make4x6PortraitCropped`):
  - `ghostscript` (for page sizing)
  - `pdfcrop` (optional, typically provided by TeX Live)

## Build options

- `-Dwith_mupdf=true|false` (default: `false`)
  - When `true`, links against system MuPDF and enables the pure (no external tools) PDF path.
- `-Dbuild_lib=true|false` (default: `false`)
  - When `true`, also builds and installs the shared library artifact `zigmath` for FFI consumers.

## Build

Build the CLI. Because the CLI uses the pure MuPDF-based implementation, you should enable `with_mupdf`:

```bash
zig build -Dwith_mupdf=true
```

If you omit `-Dwith_mupdf=true`, the CLI will build but fail at runtime with `FeatureDisabled`.

### Install

Install for the current user (no root):

```bash
zig build install -Dwith_mupdf=true --prefix ~/.local
```

- The binary will be installed to `~/.local/bin/vuudralist`. Ensure `~/.local/bin` is on your `PATH`.

Install system-wide on Arch (requires root):

```bash
sudo zig build install -Dwith_mupdf=true --prefix /usr
```

### Also install the shared library (optional)

```bash
zig build -Dwith_mupdf=true -Dbuild_lib=true
zig build install -Dwith_mupdf=true -Dbuild_lib=true --prefix ~/.local
```

- Installs `libzigmath.so` (or platform equivalent) to `<prefix>/lib`.

## Usage (CLI)

```bash
vuudralist <input.pdf> <output.pdf>
```

Example:

```bash
vuudralist invoice.pdf label-4x6.pdf
```

This generates a single-page 4×6 inch portrait PDF sized to 288×432 points.

## Tests

Run library tests:

```bash
zig build test
```

## Library notes (FFI)

When built with `-Dbuild_lib=true`, a shared library named `zigmath` is produced exposing C-callable functions, including:

- Basic math helpers (e.g., `add`, `multiply`, etc.)
- `make_4x6_label_pure(input_cstr: [*:0]const u8, output_cstr: [*:0]const u8) c_int` — MuPDF-backed, requires `-Dwith_mupdf=true`
- `make_4x6_label(input_cstr: [*:0]const u8, output_cstr: [*:0]const u8) c_int` — external-tools path using Ghostscript (and optionally `pdfcrop`)

On success these return `0`; on failure they return `-1`.

## Troubleshooting

- CLI immediately errors with `FeatureDisabled`:
  - You likely built without `-Dwith_mupdf=true`. Rebuild and reinstall with that flag.
- Link errors for MuPDF (e.g., `-lmupdf` not found):
  - Install the MuPDF library package (Arch: `sudo pacman -S mupdf`). Ensure the library path is visible to the linker/loader.
- Using the external-tools fallback (`make4x6PortraitCropped`) fails at runtime:
  - Ensure `ghostscript` is installed and on `PATH`. For cropping, install `pdfcrop` as well (provided by TeX Live distributions).

## Project layout

- `src/main.zig` — CLI entry point (`vuudralist`)
- `src/lib.zig` — shared library and reusable functions (both math and PDF helpers)
- `build.zig` — build script, options, and install steps

## License

MIT or similar — update this section if you choose a different license. 