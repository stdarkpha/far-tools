# Swap file converter roadmap

25 MVP conversions. Implemented means wired to a local converter, not that its executable is bundled. P1 is highest priority. Additional tools are standalone workflows, separate from individual conversion pairs.

## Runtime requirements

- ImageMagick 7 (`magick`): raster images, ICO and image to PDF. PDF writing must be permitted by the local policy.
- `heif-convert` and `rsvg-convert`: HEIC and SVG respectively.
- FFmpeg (`ffmpeg`): audio and video.
- Poppler (`pdftoppm`): one image per PDF page.
- LibreOffice (`libreoffice`): DOCX to PDF.
- Python 3 (`python3`): CSV to JSON.

Outputs are created beside the source without replacing existing files. The folder must be writable and support hard links.

## Image Converter

PNG/JPG to SVG requires vectorization for meaningful vector output.

| Conversion | Priority | Status |
| --- | --- | --- |
| PNG → JPG | P1 | Implemented |
| JPG → PNG | P1 | Implemented |
| WebP → PNG | P1 | Implemented |
| WebP → JPG | P1 | Implemented |
| PNG → WebP | P1 | Implemented |
| JPG → WebP | P1 | Implemented |
| PNG → ICO | P1 | Implemented |
| JPG → ICO | P1 | Implemented |
| SVG → PNG | P1 | Implemented |
| HEIC → JPG | P1 | Implemented |
| SVG → JPG | P2 | TODO |
| HEIC → PNG | P2 | TODO |
| AVIF → JPG | P2 | TODO |
| AVIF → PNG | P2 | TODO |
| GIF → PNG | P2 | TODO |
| GIF → WebP | P2 | TODO |
| PNG → SVG | P3 | TODO |
| JPG → SVG | P3 | TODO |
| BMP → JPG | P3 | TODO |
| TIFF → JPG | P3 | TODO |

| Additional tool | Status |
| --- | --- |
| Image Compressor | TODO |
| Image Resizer | TODO |
| Favicon Generator | TODO |
| Image to Base64 | TODO |

## Video Converter

| Conversion | Priority | Status |
| --- | --- | --- |
| MP4 → MP3 | P1 | Implemented |
| MOV → MP4 | P1 | Implemented |
| MKV → MP4 | P1 | Implemented |
| AVI → MP4 | P1 | TODO |
| WebM → MP4 | P1 | Implemented |
| MP4 → GIF | P1 | Implemented |
| MP4 → WebM | P2 | TODO |
| MP4 → MOV | P2 | TODO |
| MP4 → AVI | P2 | TODO |
| MP4 → MKV | P2 | TODO |
| FLV → MP4 | P2 | TODO |
| WMV → MP4 | P2 | TODO |
| WebM → GIF | P2 | TODO |
| MPEG → MP4 | P3 | TODO |
| 3GP → MP4 | P3 | TODO |

| Additional tool | Status |
| --- | --- |
| Video Compressor | TODO |
| Video to Audio | TODO |
| Video to GIF | TODO |
| Video Trimmer | TODO |
| Video Resizer | TODO |

## Audio Converter

| Conversion | Priority | Status |
| --- | --- | --- |
| WAV → MP3 | P1 | Implemented |
| MP3 → WAV | P1 | Implemented |
| M4A → MP3 | P1 | Implemented |
| AAC → MP3 | P1 | TODO |
| OGG → MP3 | P1 | TODO |
| FLAC → MP3 | P1 | Implemented |
| MP3 → M4A | P2 | TODO |
| MP3 → OGG | P2 | TODO |
| MP3 → AAC | P2 | TODO |
| MP3 → FLAC | P2 | TODO |
| WMA → MP3 | P2 | TODO |
| OPUS → MP3 | P2 | TODO |
| WAV → FLAC | P2 | TODO |
| FLAC → WAV | P2 | TODO |

| Additional tool | Status |
| --- | --- |
| Audio Compressor | TODO |
| Audio Trimmer | TODO |
| Audio Merger | TODO |
| Audio Bitrate Converter | TODO |
| Extract Audio from Video | TODO |

## PDF Converter

Word to PDF supports DOCX under Document Converter. Legacy DOC is still TODO. PDF to Word/Excel requires layout reconstruction; scanned documents may require OCR.

| Conversion | Priority | Status |
| --- | --- | --- |
| JPG → PDF | P1 | Implemented |
| PNG → PDF | P1 | Implemented |
| PDF → JPG | P1 | Implemented |
| PDF → PNG | P1 | Implemented |
| Word → PDF | P1 | TODO |
| PDF → Word | P1 | TODO |
| Excel → PDF | P1 | TODO |
| PowerPoint → PDF | P1 | TODO |
| PDF → TXT | P2 | TODO |
| TXT → PDF | P2 | TODO |
| HTML → PDF | P2 | TODO |
| PDF → Excel | P2 | TODO |
| WebP → PDF | P2 | TODO |
| HEIC → PDF | P2 | TODO |
| PDF → HTML | P3 | TODO |
| PDF → PowerPoint | P3 | TODO |

| Additional tool | Status |
| --- | --- |
| Merge PDF | TODO |
| Split PDF | TODO |
| Compress PDF | TODO |
| Rotate PDF | TODO |
| Extract PDF Pages | TODO |
| PDF to Images | TODO |
| Images to PDF | TODO |

## Document Converter

| Conversion | Priority | Status |
| --- | --- | --- |
| DOCX → PDF | P1 | Implemented |
| DOC → DOCX | P1 | TODO |
| DOCX → TXT | P1 | TODO |
| TXT → DOCX | P1 | TODO |
| Markdown → HTML | P1 | TODO |
| HTML → Markdown | P1 | TODO |
| DOCX → DOC | P2 | TODO |
| DOCX → HTML | P2 | TODO |
| HTML → DOCX | P2 | TODO |
| Markdown → PDF | P2 | TODO |
| Markdown → DOCX | P2 | TODO |
| RTF → DOCX | P2 | TODO |
| ODT → DOCX | P2 | TODO |
| TXT → HTML | P2 | TODO |
| HTML → TXT | P2 | TODO |
| DOCX → ODT | P3 | TODO |

## Spreadsheet & Data Converter

CSV to JSON expects UTF-8 and unique nonempty headers. Values stay strings.

| Conversion | Priority | Status |
| --- | --- | --- |
| CSV → XLSX | P1 | TODO |
| XLSX → CSV | P1 | TODO |
| CSV → JSON | P1 | Implemented |
| JSON → CSV | P1 | TODO |
| XLSX → JSON | P1 | TODO |
| JSON → XLSX | P1 | TODO |
| XML → JSON | P2 | TODO |
| JSON → XML | P2 | TODO |
| CSV → XML | P2 | TODO |
| XML → CSV | P2 | TODO |
| TSV → CSV | P2 | TODO |
| CSV → TSV | P2 | TODO |
| XLS → XLSX | P2 | TODO |
| YAML → JSON | P2 | TODO |
| JSON → YAML | P2 | TODO |
| XLSX → XLS | P3 | TODO |

| Additional tool | Status |
| --- | --- |
| JSON Formatter | TODO |
| JSON Validator | TODO |
| CSV Viewer | TODO |
| XML Formatter | TODO |

## Archive Converter

| Conversion | Priority | Status |
| --- | --- | --- |
| RAR → ZIP | P1 | TODO |
| 7Z → ZIP | P1 | TODO |
| ZIP → 7Z | P2 | TODO |
| ZIP → TAR | P2 | TODO |
| TAR → ZIP | P2 | TODO |
| TAR.GZ → ZIP | P2 | TODO |
| ZIP → TAR.GZ | P2 | TODO |
| RAR → 7Z | P3 | TODO |
| 7Z → TAR | P3 | TODO |

| Additional tool | Status |
| --- | --- |
| ZIP Creator | TODO |
| ZIP Extractor | TODO |
| Archive Compressor | TODO |
| Extract Files from Archive | TODO |

## Font Converter

| Conversion | Priority | Status |
| --- | --- | --- |
| TTF → WOFF2 | P1 | TODO |
| OTF → WOFF2 | P1 | TODO |
| WOFF → WOFF2 | P1 | TODO |
| TTF → WOFF | P2 | TODO |
| OTF → TTF | P2 | TODO |
| TTF → OTF | P2 | TODO |
| WOFF2 → TTF | P2 | TODO |
| WOFF → TTF | P2 | TODO |
| EOT → WOFF2 | P3 | TODO |
