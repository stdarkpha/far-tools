use crate::be::utils::files::{Listed, local_path, unchanged};
use qtbridge::{QmlObject, qobject};
use serde_json::json;
use std::{
    fs,
    io::{self, Error, ErrorKind},
    path::{Path, PathBuf},
    process::{Command, Stdio},
};
use url::Url;

#[derive(Default)]
pub struct SwapTools {}

#[qobject(Singleton)]
impl SwapTools {
    #[qsignal]
    fn finished(&mut self, report_json: String);

    #[qslot]
    fn convert(&mut self, source_url: String, target_extension: String, expected: String) {
        let handle = self.get_thread_handle();
        std::thread::spawn(move || {
            let report = checked_report(&source_url, &target_extension, &expected);
            handle.invoke_mut(move |tools| tools.finished(report));
        });
    }
}

#[cfg(test)]
fn convert_report(source: &str, target: &str) -> String {
    checked_report(source, target, "")
}

fn checked_report(source: &str, target: &str, expected: &str) -> String {
    if !expected.is_empty()
        && !serde_json::from_str::<Listed>(expected)
            .is_ok_and(|item| item.urls == [source] && item.size.is_some() && unchanged(&[item]))
    {
        return json!({"urls": [], "error": "Source changed or missing. Select the files again."})
            .to_string();
    }
    // Keep already published pages in the report even if a later publication fails.
    let mut urls = Vec::new();
    let error = convert_file(source, &target.to_ascii_lowercase(), &mut urls)
        .err()
        .map(|e| e.to_string())
        .unwrap_or_default();
    json!({"error": error, "urls": urls}).to_string()
}

const CSV_JSON: &str = r#"
import csv, json
with open('input.csv', encoding='utf-8-sig', newline='') as src, open('out.json', 'x') as dst:
    rows = csv.reader(src, strict=True)
    headers = next(rows, [])
    if not headers or not all(headers) or len(set(headers)) != len(headers):
        raise ValueError('Expected unique, nonempty CSV headers')
    dst.write('[')
    separator = ''
    for row in rows:
        if not row:
            continue
        if len(row) != len(headers):
            raise ValueError('Wrong field count at line %d' % rows.line_num)
        dst.write(separator)
        json.dump(dict(zip(headers, row)), dst)
        separator = ',\n'
    dst.write(']')
"#;

fn converter(from: &str, to: &str) -> io::Result<Command> {
    let input = format!("input.{from}");
    let output = format!("out.{to}");
    let mut cmd;
    match (from, to) {
        ("png" | "jpg" | "jpeg" | "webp", "png" | "jpg" | "jpeg" | "webp" | "ico" | "pdf")
            if from != to && !(from == "webp" && matches!(to, "ico" | "pdf")) =>
        {
            cmd = Command::new("magick");
            cmd.arg(format!("{from}:{input}[0]")).arg("-auto-orient");
            if matches!(to, "jpg" | "jpeg" | "pdf") {
                cmd.args(["-background", "white", "-alpha", "remove", "-alpha", "off"]);
            } else if to == "ico" {
                cmd.args([
                    "-thumbnail",
                    "256x256",
                    "-gravity",
                    "center",
                    "-background",
                    "none",
                    "-extent",
                    "256x256",
                    "-define",
                    "icon:auto-resize=256,64,48,32,16",
                ]);
            }
            cmd.arg(output);
        }
        ("heic", "jpg") => {
            cmd = Command::new("heif-convert");
            cmd.args([input, output]);
        }
        ("svg", "png") => {
            cmd = Command::new("rsvg-convert");
            cmd.arg("-o").arg(output).arg(input);
        }
        #[cfg(not(windows))]
        ("pdf", "jpg" | "png") => {
            cmd = Command::new("pdftoppm");
            cmd.arg(if to == "jpg" { "-jpeg" } else { "-png" })
                .arg(input)
                .arg("out");
        }
        ("docx", "pdf") => {
            cmd = Command::new(if cfg!(windows) {
                "soffice"
            } else {
                "libreoffice"
            });
            // Resolve the private profile once the working directory is known.
            cmd.args([
                "--headless",
                "--convert-to",
                "pdf",
                "--outdir",
                ".",
                "input.docx",
            ]);
        }
        ("csv", "json") => {
            // The python.org installer for Windows has no python3.exe.
            cmd = Command::new(if cfg!(windows) { "python" } else { "python3" });
            cmd.args(["-I", "-c", CSV_JSON]);
        }
        ("mp4", "mp3" | "gif")
        | ("mov" | "mkv" | "webm", "mp4")
        | ("wav" | "m4a" | "flac", "mp3")
        | ("mp3", "wav") => {
            cmd = Command::new("ffmpeg");
            let demuxer = match from {
                "mp4" | "m4a" => "mov",
                "mkv" | "webm" => "matroska",
                other => other,
            };
            cmd.args([
                "-nostdin",
                "-v",
                "error",
                "-n",
                "-protocol_whitelist",
                "file",
                "-f",
                demuxer,
                "-i",
                &input,
            ]);
            match to {
                "mp4" => cmd.args([
                    "-map",
                    "0:v:0",
                    "-map",
                    "0:a:0?",
                    "-vf",
                    "pad=ceil(iw/2)*2:ceil(ih/2)*2",
                    "-c:v",
                    "libx264",
                    "-pix_fmt",
                    "yuv420p",
                    "-c:a",
                    "aac",
                ]),
                "gif" => cmd.args(["-an", "-vf", "fps=12,scale=min(640\\,iw):-1:flags=lanczos"]),
                _ => cmd.args(["-map", "0:a:0", "-vn"]),
            };
            cmd.arg(output);
        }
        _ => {
            return Err(Error::other(format!(
                "Unsupported conversion: {from} to {to}"
            )));
        }
    }
    Ok(cmd)
}

fn run(cmd: &mut Command, dir: &Path) -> io::Result<()> {
    let tool = cmd.get_program().to_string_lossy().into_owned();
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        cmd.creation_flags(0x0800_0000); // CREATE_NO_WINDOW: no console flash per file
    }
    let result = cmd
        .current_dir(dir)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .output()
        .map_err(|e| {
            if e.kind() == ErrorKind::NotFound {
                Error::new(
                    ErrorKind::NotFound,
                    format!("Required tool not found: {tool}"),
                )
            } else {
                Error::other(format!("Cannot run {tool}: {e}"))
            }
        })?;
    if !result.status.success() {
        let details = String::from_utf8_lossy(&result.stderr);
        return Err(Error::other(format!(
            "{tool} failed ({}): {}",
            result.status,
            details.trim().chars().take(1000).collect::<String>()
        )));
    }
    Ok(())
}

// Use the bundled codecs on desktops without ImageMagick.
fn raster(dir: &Path, from: &str, to: &str) -> io::Result<()> {
    use image::{DynamicImage, GenericImageView, ImageReader, Rgba};
    let mut image = ImageReader::open(dir.join(format!("input.{from}")))?
        .decode()
        .map_err(Error::other)?;
    if to == "jpg" && image.color().has_alpha() {
        let (w, h) = image.dimensions();
        let mut white = image::RgbaImage::from_pixel(w, h, Rgba([255; 4]));
        image::imageops::overlay(&mut white, &image.to_rgba8(), 0, 0);
        image = DynamicImage::ImageRgba8(white);
    }
    let output = dir.join(format!("out.{to}"));
    if to == "jpg" {
        image.to_rgb8().save(output)
    } else {
        image.save(output)
    }
    .map_err(Error::other)
}

fn convert_staged(source: &Path, dir: &Path, from: &str, to: &str) -> io::Result<()> {
    #[cfg(windows)]
    if from == "pdf" && matches!(to, "jpg" | "png") {
        fs::copy(source, dir.join("input.pdf"))?;
        return windows_pdf::render(dir, to)
            .map_err(|e| Error::other(format!("PDF conversion failed: {e}")));
    }
    let mut cmd = converter(from, to)?;
    // Only fixed local names reach converters, including those with filename mini-languages.
    fs::copy(source, dir.join(format!("input.{from}")))?;
    if from == "docx" {
        let profile = Url::from_directory_path(dir.join("profile"))
            .map_err(|_| Error::other("Invalid profile path"))?;
        cmd.arg(format!("-env:UserInstallation={profile}"));
    }
    if let Err(e) = run(&mut cmd, dir) {
        if e.kind() != ErrorKind::NotFound
            || cmd.get_program() != "magick"
            || !matches!(to, "jpg" | "png" | "webp")
        {
            return Err(e);
        }
        raster(dir, from, to)?;
    }
    Ok(())
}

#[cfg(windows)]
mod windows_pdf {
    use std::path::Path;
    use windows::{
        Data::Pdf::{PdfDocument, PdfPageRenderOptions},
        Graphics::Imaging::BitmapEncoder,
        Storage::{FileAccessMode, StorageFile, StorageFolder},
        Win32::System::WinRT::{RO_INIT_MULTITHREADED, RoInitialize, RoUninitialize},
        core::{HSTRING, Result},
    };

    struct Apartment;
    impl Drop for Apartment {
        fn drop(&mut self) {
            // All WinRT objects have been released on this worker thread.
            unsafe { RoUninitialize() };
        }
    }

    pub(super) fn render(dir: &Path, to: &str) -> Result<()> {
        // Swap runs each conversion on its own non-UI thread.
        unsafe { RoInitialize(RO_INIT_MULTITHREADED)? };
        let _apartment = Apartment;
        let folder = StorageFolder::GetFolderFromPathAsync(&HSTRING::from(dir))?.get()?;
        let path = dir.join("input.pdf");
        let input = StorageFile::GetFileFromPathAsync(&HSTRING::from(path.as_path()))?.get()?;
        let document = PdfDocument::LoadFromFileAsync(&input)?.get()?;
        let encoder = if to == "jpg" {
            BitmapEncoder::JpegEncoderId()?
        } else {
            BitmapEncoder::PngEncoderId()?
        };
        for index in 0..document.PageCount()? {
            let page = document.GetPage(index)?;
            let size = page.Size()?;
            // WinRT uses 96-DPI units. Match pdftoppm's 150 DPI, bounding unusually large pages.
            let scale = (150.0_f32 / 96.0).min(8192.0 / size.Width.max(size.Height));
            let options = PdfPageRenderOptions::new()?;
            options.SetBitmapEncoderId(encoder)?;
            options.SetDestinationWidth(((size.Width * scale).round() as u32).max(1))?;
            options.SetDestinationHeight(((size.Height * scale).round() as u32).max(1))?;
            let name = HSTRING::from(format!("out-{}.{to}", index + 1));
            let file = folder.CreateFileAsyncOverloadDefaultOptions(&name)?.get()?;
            let stream = file.OpenAsync(FileAccessMode::ReadWrite)?.get()?;
            page.RenderWithOptionsToStreamAsync(&stream, &options)?
                .get()?;
            stream.Close()?;
            page.Close()?;
        }
        Ok(())
    }
}

fn convert_file(location: &str, to: &str, urls: &mut Vec<String>) -> io::Result<()> {
    let source = local_path(location)?;
    if !source.symlink_metadata()?.is_file() {
        return Err(Error::other("Expected a regular file"));
    }
    let from = source
        .extension()
        .and_then(|s| s.to_str())
        .unwrap_or_default()
        .to_ascii_lowercase();
    let parent = source
        .parent()
        .ok_or_else(|| Error::other("Missing parent folder"))?;
    let mut builder = tempfile::Builder::new();
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        builder.permissions(fs::Permissions::from_mode(0o700));
    }
    let stage = builder.prefix(".swap-").tempdir_in(parent)?;
    let dir = stage.path();
    convert_staged(&source, dir, &from, to)?;
    let outputs = collect_outputs(dir, &from, to)?;
    for (page, path) in outputs {
        let mut stem = source.file_stem().unwrap_or_default().to_owned();
        if let Some(n) = page {
            stem.push(format!("-{n}"));
        }
        for index in 0u64.. {
            let mut name = stem.clone();
            if index > 0 {
                name.push(format!(" ({index})"));
            }
            name.push(format!(".{to}"));
            let dest = parent.join(name);
            // Same filesystem: publish complete files atomically without a check/write race.
            match fs::hard_link(&path, &dest) {
                Ok(()) => {
                    urls.push(
                        Url::from_file_path(dest)
                            .map_err(|_| Error::other("Invalid output path"))?
                            .into(),
                    );
                    break;
                }
                Err(e) if e.kind() == ErrorKind::AlreadyExists => continue,
                Err(e) => return Err(e),
            }
        }
    }
    Ok(())
}

fn collect_outputs(dir: &Path, from: &str, to: &str) -> io::Result<Vec<(Option<u32>, PathBuf)>> {
    let mut files = Vec::new();
    let base = if from == "docx" { "input" } else { "out" };
    for entry in fs::read_dir(dir)? {
        let path = entry?.path();
        if path.extension().and_then(|s| s.to_str()) != Some(to) {
            continue;
        }
        let stem = path
            .file_stem()
            .and_then(|s| s.to_str())
            .unwrap_or_default();
        let page = if stem == base && from != "pdf" {
            None
        } else if matches!(from, "pdf" | "heic") {
            let Some(n) = stem.strip_prefix("out-").and_then(|s| s.parse().ok()) else {
                continue;
            };
            Some(n)
        } else {
            continue;
        };
        let meta = path.symlink_metadata()?;
        if !meta.is_file() || meta.len() == 0 {
            return Err(Error::other("Invalid converter output"));
        }
        files.push((page, path));
    }
    if files.is_empty() {
        return Err(Error::other("Converter produced no output"));
    }
    files.sort_by_key(|f| f.0);
    Ok(files)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn convert(path: &Path, to: &str) -> Vec<PathBuf> {
        let url = Url::from_file_path(path).unwrap();
        let report: serde_json::Value =
            serde_json::from_str(&convert_report(url.as_str(), to)).unwrap();
        assert_eq!(report["error"], "", "{report}");
        report["urls"]
            .as_array()
            .unwrap()
            .iter()
            .map(|u| local_path(u.as_str().unwrap()).unwrap())
            .collect()
    }

    #[test]
    fn rejects_invalid_requests_and_reports_missing_tools() {
        for (from, to) in [
            ("pdf", "gif"),
            ("png", "png"),
            ("mp4", "../mp3"),
            ("csv", "-json"),
        ] {
            assert!(converter(from, to).is_err());
        }
        let report: serde_json::Value =
            serde_json::from_str(&convert_report("https://example.org/test.jpg", "png")).unwrap();
        assert_ne!(report["error"], "");
        assert_eq!(report["urls"], json!([]));
        let err = run(&mut Command::new("missing-swap-tool-test"), Path::new(".")).unwrap_err();
        assert!(
            err.to_string()
                .contains("not found: missing-swap-tool-test")
        );
    }

    #[test]
    fn csv_quoted_fields_and_collisions() {
        let dir = tempfile::tempdir().unwrap();
        let input = dir.path().join("-a # % [1].CSV");
        fs::write(&input, "a,b\n001,\"two,\nlines\"\n").unwrap();
        let existing = input.with_extension("json");
        fs::write(&existing, "keep").unwrap();
        let first = convert(&input, "JSON");
        let second = convert(&input, "json");
        assert_ne!(first, second);
        assert_eq!(fs::read_to_string(existing).unwrap(), "keep");
        assert_eq!(
            serde_json::from_slice::<serde_json::Value>(&fs::read(&first[0]).unwrap()).unwrap(),
            json!([{"a":"001","b":"two,\nlines"}])
        );
        fs::write(&input, "a,a\n1,2").unwrap();
        assert!(
            convert_file(
                Url::from_file_path(input).unwrap().as_str(),
                "json",
                &mut vec![]
            )
            .is_err()
        );
        assert_eq!(fs::read_dir(dir.path()).unwrap().count(), 4);
    }

    #[test]
    fn bundled_png_conversion_and_stale_review() {
        let dir = tempfile::tempdir().unwrap();
        let input = dir.path().join("input.png");
        image::RgbaImage::new(4, 4).save(&input).unwrap();
        let url = Url::from_file_path(&input).unwrap();
        let expected = json!({"urls":[url.as_str()], "size":0,"mtime":0});
        assert!(checked_report(url.as_str(), "jpg", &expected.to_string()).contains("changed"));
        assert!(!dir.path().join("input.jpg").exists());
        raster(dir.path(), "png", "jpg").unwrap();
        assert_eq!(image::open(dir.path().join("out.jpg")).unwrap().width(), 4);
    }

    #[test]
    fn numeric_page_order() {
        let dir = tempfile::tempdir().unwrap();
        for page in [10, 2, 1] {
            fs::write(dir.path().join(format!("out-{page}.png")), "page").unwrap();
        }
        let outputs = collect_outputs(dir.path(), "pdf", "png").unwrap();
        assert_eq!(
            outputs.iter().map(|p| p.0).collect::<Vec<_>>(),
            [Some(1), Some(2), Some(10)]
        );
    }

    #[test]
    #[ignore = "requires installed media converters"]
    fn media_smoke() {
        let dir = tempfile::tempdir().unwrap();
        let root = dir.path();
        let svg = root.join("-test %d[2].svg");
        fs::write(&svg, r#"<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"><rect width="64" height="64"/></svg>"#).unwrap();
        let png = &convert(&svg, "png")[0];
        let jpg = &convert(png, "jpg")[0];
        convert(jpg, "ico");
        convert(&convert(&convert(jpg, "webp")[0], "jpeg")[0], "png");
        convert(&convert(png, "pdf")[0], "jpg");
        run(
            Command::new("magick").args(["-size", "32x32", "xc:red", "xc:blue", "pages.pdf"]),
            root,
        )
        .unwrap();
        assert_eq!(convert(&root.join("pages.pdf"), "png").len(), 2);
        run(
            Command::new("ffmpeg").args([
                "-f",
                "lavfi",
                "-i",
                "color=size=64x64:duration=1",
                "-f",
                "lavfi",
                "-i",
                "sine=duration=1",
                "clip.mov",
            ]),
            root,
        )
        .unwrap();
        let mp4 = &convert(&root.join("clip.mov"), "mp4")[0];
        convert(mp4, "gif");
        let wav = &convert(&convert(mp4, "mp3")[0], "wav")[0];
        convert(wav, "mp3");
        for (file, to) in [
            ("clip.mkv", "mp4"),
            ("clip.webm", "mp4"),
            ("audio.m4a", "mp3"),
            ("audio.flac", "mp3"),
        ] {
            run(Command::new("ffmpeg").args(["-i", "clip.mov", file]), root).unwrap();
            convert(&root.join(file), to);
        }
        run(
            Command::new("magick").args(["-size", "64x64", "xc:red", "photo.heic"]),
            root,
        )
        .unwrap();
        convert(&root.join("photo.heic"), "jpg");
        if Command::new("libreoffice")
            .arg("--version")
            .output()
            .is_err_and(|e| e.kind() == ErrorKind::NotFound)
        {
            let doc = root.join("missing-tool.docx");
            fs::write(&doc, "test").unwrap();
            let report = convert_report(Url::from_file_path(doc).unwrap().as_str(), "pdf");
            assert!(report.contains("not found: libreoffice"), "{report}");
        }
    }
}
