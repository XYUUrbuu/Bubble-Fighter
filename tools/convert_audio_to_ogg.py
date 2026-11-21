from pathlib import Path
import subprocess

import imageio_ffmpeg


def main() -> None:
    audio_dir = Path(__file__).resolve().parents[1] / "assets" / "audio"
    sources = sorted(audio_dir.glob("sfx_*.wav")) + sorted(audio_dir.glob("music_*.wav"))
    if not sources:
        raise FileNotFoundError(f"No matching WAV files found in {audio_dir}")

    ffmpeg_exe = imageio_ffmpeg.get_ffmpeg_exe()
    for source in sources:
        target = source.with_suffix(".ogg")
        subprocess.run(
            [
                ffmpeg_exe,
                "-hide_banner",
                "-loglevel",
                "error",
                "-y",
                "-i",
                str(source),
                "-c:a",
                "libvorbis",
                "-q:a",
                "4",
                str(target),
            ],
            check=True,
        )
        print(f"Converted: {source.name} -> {target.name}")

    print(f"Converted {len(sources)} WAV files to OGG.")


if __name__ == "__main__":
    main()