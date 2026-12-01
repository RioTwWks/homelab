# Голосовой стек homelab

Голос целиком в **Hermes**: wake word → STT → Hermes + Ollama → TTS.

```bash
make install-voice
make install-voice-npu   # FastFlowLM NPU STT
hermes doctor && hermes run "Привет"
```

Операционный чеклист и приёмка: [hermes-voice-npu.md](./hermes-voice-npu.md), [wake-word.md](./wake-word.md), [hermes-speaker-personalization.md](./hermes-speaker-personalization.md).

Legacy push-to-talk (`voice_mvp.sh`, `whisper-server`, `openWakeWord`) удалён. TTS для таймеров — см. [timers.md](./timers.md).
