# Divslayer cloud screenshot-vision agent with Ollama

This experiment runs the screenshot-driven player and its vision model entirely on GitHub-hosted Actions runners. The user does not need a computer, private runner, local Ollama installation, or OpenAI API credits.

## How the cloud setup works

- GitHub provisions a fresh `ubuntu-latest` runner for the job.
- The workflow installs a pinned Ollama release, starts the service on `127.0.0.1`, and downloads `qwen3-vl:4b` into the temporary runner workspace.
- The Godot 4.7.2 project and pinned Godot MCP bridge run on that same temporary VM.
- The vision agent sends screenshots to Ollama through its local OpenAI-compatible `/v1/chat/completions` endpoint. The runner is deleted after the job; the model is downloaded again on the next run.
- Local mode does not read or require the repository `OPENAI`, `OPENAI_API_KEY`, or `AI` secrets. It uses Ollama's documented dummy API-key value only for client compatibility.

## Cloud runner and model

For public repositories GitHub currently documents the standard `ubuntu-latest` runner as 4 CPU cores, 16 GB RAM, and 14 GB SSD, with standard hosted-runner usage free and unlimited. See https://docs.github.com/en/actions/reference/runners/github-hosted-runners.

The selected `qwen3-vl:4b` vision model is listed at 3.3 GB and accepts text and image input. It requires Ollama 0.12.7 or later; this workflow pins Ollama `0.40.18`. See https://ollama.com/library/qwen3-vl and https://docs.ollama.com/api/openai-compatibility.

The GitHub-hosted runner has no guaranteed GPU for this job, so Ollama performs CPU inference. Expect slower response times than a GPU-backed machine. The workflow keeps the first run bounded to eight turns and checks available disk space before downloading the model.

## Run the bounded Forest test

Open **Actions → Divslayer screenshot-driven visual player agent → Run workflow** and select branch:

```text
experiment/godot-mcp-live-player-20261129
```

Use these settings:

| Setting | Value |
| --- | --- |
| Vision provider | `ollama-local` |
| Vision model | `auto` (`qwen3-vl:4b`) |
| Hero class | `warrior` |
| Stage | `forest` |
| Target map | `forest` |
| Maximum turns | `8` |

No repository API secret is needed for local mode. The normal workflow uploads the screenshot/report artifact. The model weights themselves are kept on the temporary runner and are not uploaded as an artifact.

The remote `openai-compatible` option remains available as an opt-in alternative; it requires a funded provider key.

## Persian instructions

### اجرای ابری عامل بینایی، بدون کامپیوتر و بدون شارژ API

دیگر نیازی به کامپیوتر شخصی یا نصب Ollama روی دستگاه خودت نیست. همهٔ مراحل روی Runner ابری GitHub Actions انجام می‌شود:

۱. GitHub یک ماشین مجازی موقت Ubuntu برای اجرای آزمایش می‌سازد.

۲. گردش‌کار، Ollama را روی همان ماشین نصب می‌کند و مدل بینایی `qwen3-vl:4b` را دریافت می‌کند.

۳. بازی Divslayer با Godot 4.7.2 در یک نسخهٔ موقت و جدا از نسخهٔ اصلی اجرا می‌شود.

۴. عامل، تصویر بازی را از طریق آدرس محلی Ollama تحلیل می‌کند و فقط از پنج ابزار محدود بازیکن برای مشاهده و کنترل استفاده می‌کند.

۵. بعد از پایان آزمایش، ماشین مجازی حذف می‌شود. در اجرای بعدی مدل دوباره دریافت خواهد شد؛ بنابراین دانلود ۳٫۳ گیگابایتی در اجرای نخست و احتمالاً اجراهای بعدی زمان می‌برد.

برای اولین تست مقادیر زیر انتخاب می‌شوند: کلاس Warrior، نقشه Forest، ارائه‌دهنده `ollama-local`، مدل `auto` و حداکثر ۸ نوبت.

هیچ کلید OpenAI یا Secret جدیدی لازم نیست. مدل روی CPU اجرا می‌شود و ممکن است پاسخ‌گویی آن کندتر از سیستم دارای GPU باشد.

**نکته:** رایگان‌بودن Runner استاندارد در این مستندات برای مخزن عمومی GitHub است. زمان اجرا و سرعت مدل به ظرفیت واقعی Runner و محدودیت‌های جاری GitHub بستگی دارد. تست واقعی باید این موضوع را تأیید کند.