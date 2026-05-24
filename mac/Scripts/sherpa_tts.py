#!/usr/bin/env python3
"""Offline TTS via sherpa-onnx for TingMo (听墨)."""

from __future__ import annotations

import argparse
import json
import sys
import wave
from pathlib import Path

import numpy as np
import sherpa_onnx


DEFAULT_MODEL_ROOT = Path.home() / "Documents/Models/sherpa-tts"
NUM_THREADS = 2
PROVIDER = "cpu"


def list_models(model_root: Path) -> list[dict]:
    matcha_files_ok = (
        (model_root / "matcha-icefall-zh-baker" / "model-steps-3.onnx").is_file()
        and (model_root / "vocos-22khz-univ.onnx").is_file()
    )
    models = [
        {
            "id": "piper-huayan",
            "name": "Piper 中文女声 (华研)",
            "available": any((model_root / "vits-piper-zh_CN-huayan-medium").glob("*.onnx")),
            "speakers": [{"id": 0, "name": "华研"}],
        },
        {
            "id": "kokoro",
            "name": "Kokoro 多语言",
            "available": (model_root / "kokoro-multi-lang-v1_0" / "model.onnx").is_file(),
            "speakers": [
                {"id": 45, "name": "zf_xiaobei 中文女声"},
                {"id": 46, "name": "zf_xiaoni 中文女声"},
                {"id": 47, "name": "zf_xiaoxiao 中文女声"},
                {"id": 48, "name": "zf_xiaoyi 中文女声"},
                {"id": 49, "name": "zm_yunjian 中文男声"},
                {"id": 50, "name": "zm_yunxi 中文男声"},
                {"id": 51, "name": "zm_yunxia 中文男声"},
                {"id": 52, "name": "zm_yunyang 中文男声"},
            ],
        },
        {
            "id": "matcha-zh-baker",
            "name": "Matcha 中文女声 (Baker)",
            "available": matcha_files_ok and sys.platform != "darwin",
            "speakers": [{"id": 0, "name": "Baker 女声"}],
        },
    ]
    return models


def build_tts(model_id: str, model_root: Path, num_threads: int = NUM_THREADS) -> sherpa_onnx.OfflineTts:
    if model_id == "matcha-zh-baker":
        model_dir = model_root / "matcha-icefall-zh-baker"
        vocoder = model_root / "vocos-22khz-univ.onnx"
        if not vocoder.is_file():
            vocoder = model_root / "hifigan_v3.onnx"
        config = sherpa_onnx.OfflineTtsConfig(
            model=sherpa_onnx.OfflineTtsModelConfig(
                matcha=sherpa_onnx.OfflineTtsMatchaModelConfig(
                    acoustic_model=str(model_dir / "model-steps-3.onnx"),
                    vocoder=str(vocoder),
                    lexicon=str(model_dir / "lexicon.txt"),
                    tokens=str(model_dir / "tokens.txt"),
                ),
                provider=PROVIDER,
                num_threads=num_threads,
            ),
            rule_fsts=",".join(
                [
                    str(model_dir / "phone.fst"),
                    str(model_dir / "date.fst"),
                    str(model_dir / "number.fst"),
                ]
            ),
        )
    elif model_id == "piper-huayan":
        model_dir = model_root / "vits-piper-zh_CN-huayan-medium"
        onnx_files = list(model_dir.glob("*.onnx"))
        if not onnx_files:
            raise FileNotFoundError(f"Missing piper onnx in {model_dir}")
        config = sherpa_onnx.OfflineTtsConfig(
            model=sherpa_onnx.OfflineTtsModelConfig(
                vits=sherpa_onnx.OfflineTtsVitsModelConfig(
                    model=str(onnx_files[0]),
                    tokens=str(model_dir / "tokens.txt"),
                    data_dir=str(model_dir / "espeak-ng-data"),
                ),
                provider=PROVIDER,
                num_threads=num_threads,
            ),
        )
    elif model_id == "kokoro":
        model_dir = model_root / "kokoro-multi-lang-v1_0"
        config = sherpa_onnx.OfflineTtsConfig(
            model=sherpa_onnx.OfflineTtsModelConfig(
                kokoro=sherpa_onnx.OfflineTtsKokoroModelConfig(
                    model=str(model_dir / "model.onnx"),
                    voices=str(model_dir / "voices.bin"),
                    tokens=str(model_dir / "tokens.txt"),
                    data_dir=str(model_dir / "espeak-ng-data"),
                    dict_dir=str(model_dir / "dict"),
                    lexicon=",".join(
                        [
                            str(model_dir / "lexicon-us-en.txt"),
                            str(model_dir / "lexicon-zh.txt"),
                        ]
                    ),
                ),
                provider=PROVIDER,
                num_threads=num_threads,
            ),
            rule_fsts=",".join(
                [
                    str(model_dir / "phone-zh.fst"),
                    str(model_dir / "date-zh.fst"),
                    str(model_dir / "number-zh.fst"),
                ]
            ),
        )
    else:
        raise ValueError(f"Unknown model: {model_id}")

    if not config.validate():
        raise RuntimeError(f"Invalid TTS config for model {model_id}")
    return sherpa_onnx.OfflineTts(config)


def write_wav(path: Path, samples, sample_rate: int) -> None:
    pcm = np.asarray(samples, dtype=np.float32)
    pcm = np.clip(pcm, -1.0, 1.0)
    pcm16 = (pcm * 32767.0).astype(np.int16)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(pcm16.tobytes())


def synthesize(
    text: str,
    output: Path,
    model_id: str,
    model_root: Path,
    speed: float,
    speaker_id: int,
    num_threads: int,
) -> None:
    text = text.strip()
    if not text:
        raise ValueError("Text is empty")

    tts = build_tts(model_id, model_root, num_threads=num_threads)
    audio = tts.generate(text, sid=speaker_id, speed=speed)
    write_wav(output, audio.samples, audio.sample_rate)


def main() -> int:
    parser = argparse.ArgumentParser(description="TingMo offline TTS")
    parser.add_argument("--list-models", action="store_true")
    parser.add_argument("--probe-run", action="store_true")
    parser.add_argument("--model-root", type=Path, default=DEFAULT_MODEL_ROOT)
    parser.add_argument("--model", default="piper-huayan")
    parser.add_argument("--text")
    parser.add_argument("--text-file", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--speed", type=float, default=1.0)
    parser.add_argument("--speaker-id", type=int, default=0)
    parser.add_argument("--num-threads", type=int, default=NUM_THREADS)
    args = parser.parse_args()

    if args.list_models:
        print(json.dumps(list_models(args.model_root), ensure_ascii=False))
        return 0

    if args.probe_run:
        out = Path("/tmp/tingmo-probe.wav")
        synthesize("测试。", out, args.model, args.model_root, 1.0, 0, args.num_threads)
        return 0 if out.is_file() and out.stat().st_size > 0 else 1

    if args.text_file:
        text = args.text_file.read_text(encoding="utf-8")
    elif args.text:
        text = args.text
    else:
        parser.error("Provide --text or --text-file")

    if not args.output:
        parser.error("Provide --output")

    synthesize(
        text=text,
        output=args.output,
        model_id=args.model,
        model_root=args.model_root,
        speed=args.speed,
        speaker_id=args.speaker_id,
        num_threads=args.num_threads,
    )
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001
        print(str(exc), file=sys.stderr)
        raise SystemExit(1) from exc
