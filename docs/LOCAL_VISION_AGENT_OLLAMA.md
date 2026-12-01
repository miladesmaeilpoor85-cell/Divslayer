# Divslayer local screenshot-vision agent with Ollama

This guide runs the screenshot-driven player policy against a vision model hosted on the same Linux machine as the GitHub Actions runner. Local mode does not call OpenAI and does not require a paid API key. Model download, disk space, RAM/VRAM, and local compute are still required.

## Why this requires a self-hosted runner

A GitHub-hosted `ubuntu-latest` runner cannot reach an Ollama service on your personal computer at `127.0.0.1`. The `ollama-local` job therefore targets only a self-hosted Linux x64 runner with the custom label `divslayer-vision`. Ollama and the game copy must run on that same machine.

Use a dedicated runner account or machine. Restrict it to this repository, do not allow untrusted pull-request workflows to execute on it, and stop the runner when it is not needed. Local mode is enabled only for a manual workflow dispatch; local mode is blocked for reusable workflow calls.

## 1. Install Ollama and download the vision model

Install Ollama using the official instructions: https://ollama.com/download

Then run on the Linux machine:

```bash
ollama pull qwen3-vl:4b
ollama list
```

`qwen3-vl:4b` is the default local vision model. The workflow accepts another model name, but it must already be pulled on this machine. The preflight step checks the model before starting the game.

Check that the local Ollama service responds:

```bash
curl http://127.0.0.1:11434/api/tags
```

Do not expose port `11434` to the public internet. The agent's local provider mode rejects non-loopback hosts and sends screenshots only to `127.0.0.1`.

## 2. Register a repository self-hosted runner

In the Divslayer repository, open **Settings → Actions → Runners → New self-hosted runner**. Choose **Linux** and **x64**, then follow the registration commands GitHub displays.

During runner configuration, add this custom label:

```text
divslayer-vision
```

Keep the default labels `self-hosted`, `linux`, and `x64`. The runner must be on the same host as Ollama. It needs Node.js 20, Python 3, Git, curl, tar, unzip, Xvfb, and permission to install the Godot editor binary. The workflow installs Xvfb and downloads a checksum-verified Godot 4.7.2 build.

Do not share the runner registration token. Do not use this runner for untrusted repositories or pull requests.

## 3. Run the bounded Forest test

Open **Actions → Divslayer screenshot-driven visual player agent → Run workflow** and select branch:

```text
experiment/godot-mcp-live-player-20261129
```

Use these first-run settings:

| Setting | Value |
| --- | --- |
| Vision provider | `ollama-local` |
| Vision model | `auto` (`qwen3-vl:4b`) |
| Hero class | `warrior` |
| Stage | `forest` |
| Target map | `forest` |
| Maximum turns | `8` |

No `OPENAI`, `OPENAI_API_KEY`, or `AI` repository secret is required for local mode. The report records provider/model and the normal run uploads the screenshot/report artifact.

The remote `openai-compatible` mode remains available as an opt-in alternative; it requires a funded provider key.

## Persian instructions

### اجرای عامل بینایی به‌صورت محلی و بدون هزینهٔ API

در این روش Ollama و مدل بینایی روی همان رایانه‌ای اجرا می‌شوند که GitHub Actions runner روی آن نصب شده است. بنابراین نیازی به شارژ حساب OpenAI نیست؛ اما رایانه باید روشن باشد و منابع پردازشی و فضای ذخیره‌سازی کافی داشته باشد.

۱. Ollama را از https://ollama.com/download نصب کن و در ترمینال اجرا کن:

```bash
ollama pull qwen3-vl:4b
ollama list
```

۲. مطمئن شو سرویس Ollama فعال است و آدرس محلی `http://127.0.0.1:11434/api/tags` پاسخ می‌دهد. پورت `11434` را روی اینترنت عمومی باز نکن.

۳. در مخزن Divslayer به مسیر **Settings → Actions → Runners → New self-hosted runner** برو؛ سیستم‌عامل Linux و معماری x64 را انتخاب کن و دستورهای خود GitHub را اجرا کن. برچسب سفارشی `divslayer-vision` را اضافه کن و برچسب‌های پیش‌فرض `self-hosted`، `linux` و `x64` را حفظ کن.

۴. در بخش **Actions** گردش‌کار **Divslayer screenshot-driven visual player agent** را انتخاب کن. شاخهٔ `experiment/godot-mcp-live-player-20261129` را انتخاب و این مقادیر را وارد کن: ارائه‌دهنده `ollama-local`، مدل `auto`، کلاس `warrior`، مرحله و نقشه `forest` و حداکثر ۸ نوبت.

۵. در حالت محلی هیچ Secret یا کلید API لازم نیست. گزارش و تصاویر مانند قبل به‌صورت Artifact در GitHub ذخیره می‌شوند.

**نکتهٔ امنیتی:** runner را فقط برای مخزن خودت نگه دار و اجازه نده Pull Requestهای ناشناس روی آن اجرا شوند. در حالت محلی، عامل فقط از آدرس loopback استفاده می‌کند و همان پنج ابزار محدود بازیکن حفظ می‌شوند.

**محدودیت:** این تغییر، پشتیبانی نرم‌افزاری را آماده می‌کند؛ اجرای واقعی مدل تا زمانی که Ollama و runner روی رایانهٔ لینوکسی نصب و فعال نشده باشند، تأییدشده محسوب نمی‌شود.