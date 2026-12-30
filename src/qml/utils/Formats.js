// Ordered as in the Swap picker.
var pairs = {
    image: ["PNG:JPG", "JPG:PNG", "WebP:PNG", "WebP:JPG", "PNG:WebP", "JPG:WebP", "PNG:ICO", "JPG:ICO", "HEIC:JPG", "SVG:PNG"],
    video: ["MP4:MP3", "MOV:MP4", "MKV:MP4", "WebM:MP4", "MP4:GIF"],
    audio: ["WAV:MP3", "MP3:WAV", "M4A:MP3", "FLAC:MP3"],
    pdf: ["JPG:PDF", "PNG:PDF", "PDF:JPG", "PDF:PNG"],
    document: ["DOCX:PDF"],
    data: ["CSV:JSON"],
    archive: [],
    font: [],
};

function targets(ext) {
    const choices = [];
    for (const category of Object.keys(pairs)) {
        for (const pair of pairs[category]) {
            const [source, target] = pair.split(":");
            if (source.toLowerCase() === ext) choices.push(target);
        }
    }
    return choices;
}
