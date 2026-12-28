/**
 * Downloads the demo food clips listed in demo-clips.json from Wikimedia
 * Commons and cuts them to short portrait videos in functions/demo-media.
 * Run once with `npm run demo:clips`, then `npm run seed`. Needs ffmpeg.
 */
const { execFileSync } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");

const clips = require("./demo-clips.json");
const outDir = path.join(__dirname, "..", "demo-media");
const USER_AGENT = "AkaltDemoData/1.0 (local app demo data; node)";
const sleep = (seconds) => new Promise((resolve) => setTimeout(resolve, seconds * 1000));

async function download(url, file) {
  for (let attempt = 0; attempt < 3; attempt++) {
    const response = await fetch(url, { headers: { "User-Agent": USER_AGENT } });
    if (response.ok) {
      fs.writeFileSync(file, Buffer.from(await response.arrayBuffer()));
      return;
    }
    if (response.status !== 429) throw new Error(`${response.status} for ${url}`);
    const wait = Number(response.headers.get("retry-after")) || 60;
    console.log(`  Commons asked us to wait ${wait} seconds`);
    await sleep(wait + 5);
  }
  throw new Error("Commons is limiting downloads. Run this again later.");
}

function cut(source, target, { start, seconds }) {
  const filter = "scale=720:1280:force_original_aspect_ratio=increase:flags=lanczos,"
    + "crop=720:1280,setsar=1,fps=30";
  execFileSync("ffmpeg", [
    "-v", "error", "-y", "-ss", String(start), "-t", String(seconds), "-i", source,
    "-vf", filter, "-c:v", "libx264", "-preset", "veryfast", "-crf", "27",
    "-maxrate", "2500k", "-bufsize", "5M", "-pix_fmt", "yuv420p",
    "-c:a", "aac", "-b:a", "96k", "-ac", "2", "-movflags", "+faststart", `${target}.mp4`,
  ]);
  // The cover is a frame from the middle, which is rarely blurry or black.
  execFileSync("ffmpeg", [
    "-v", "error", "-y", "-ss", String(seconds / 2), "-i", `${target}.mp4`,
    "-frames:v", "1", "-q:v", "4", `${target}.jpg`,
  ]);
}

async function main() {
  fs.mkdirSync(outDir, { recursive: true });
  for (const [name, clip] of Object.entries(clips)) {
    const target = path.join(outDir, name);
    if (fs.existsSync(`${target}.jpg`)) continue;
    console.log(name);
    const source = `${target}.download`;
    if (!fs.existsSync(source)) {
      // One file at a time with pauses, so Commons doesn't block us.
      await sleep(20);
      await download(clip.url, source);
    }
    cut(source, target, clip);
    fs.rmSync(source);
  }
  console.log(`Clips are in ${outDir}`);
}

main().catch((error) => {
  console.error(error.message);
  process.exit(1);
});
