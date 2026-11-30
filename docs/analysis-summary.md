# Analysis summary — why 44100 Hz only

> **Unofficial / 非公式:** Independent personal project, not affiliated
> with Roland Corporation. "Roland" and "RD-2000" are trademarks of
> Roland Corporation, used only to identify the hardware.
>
> **Created by Muse:** This summary was written by Muse, an AI
> assistant from Meta, at the owner's request. It contains only
> summaries of measurements and static analysis. No Roland firmware,
> driver binaries, or decompiled code is included.
>
> Facts and inferences are kept separate, as in the underlying
> reports. Analysis date: 2026-11-30.

## Note on Roland's official specifications

Roland's official specifications for the RD-2000 list USB audio
sampling frequencies of 192 / 96 / 88.2 / 48 / 44.1 kHz (24-bit,
2ch playback / 2ch capture). In our measurements, however, the
USB descriptors advertise 44100 Hz only, and the isochronous
wire rate under the official Windows driver stayed at 44.1 kHz
in every condition tested. With the current descriptor set
(wMaxPacketSize 56 bytes), wire transfer above 48 kHz is not
physically possible. The relationship between the advertised
host-side sample rates and the actual USB transport rate —
most consistent with the official drivers presenting multiple
rates to the host while resampling internally to a fixed
44.1 kHz wire stream — remains under investigation. This
repository does not claim 44.1 kHz is a hardware limit of the
RD-2000; it documents what was measured.

## Confirmed facts

### USB descriptors and on-device behaviour (measured)

- The RD-2000 (0582:01e7) advertises exactly one sample rate,
  **44100 Hz** (24-bit, 2ch, playback and capture), in its USB
  format descriptors. The endpoints' `wMaxPacketSize` is 56 bytes.
- Verified on Fedora 44 (kernel 7.0.14) with the quirk in this
  repository: playback and capture work, and
  `/proc/asound/card1/stream0` reports `Rates: 44100` for both
  directions. 48 kHz / 96 kHz sources play cleanly through
  PipeWire resampling; the earlier 48 kHz crackling is gone.

### Wire measurement under the official Windows driver

- ETW USB tracing on Windows (enumeration, WASAPI playback at
  44100 and 48000 formats, ASIO `SetSampleRate` changes, and
  re-enumeration with 48000 preset) showed the isochronous stream
  at **44.1 kHz in every condition** (44.099 bytes/packet average,
  500k+ packets), on both playback and capture pipes.
- No sample-rate control request was ever sent to the device:
  no UAC SET_CUR, no vendor request. Stream start/stop was
  SET_INTERFACE alt switching only.
- A read-only probe of the Roland Capture-series clock protocol
  from Linux (IN 0xC0 / request 3 / wValue 0x0001) timed out
  3/3 times, while standard requests answered immediately.

### Firmware static analysis (System Program v2.00)

- The DSP image (CORE1, ARM Cortex-M) was fully audited:
  all 1,678 functions / 75,184 instructions scanned for rate
  immediates and references.
  - The only rate immediate used in code is **44100, in
    3 places**, all of them conversions (dividing/multiplying
    by 44100 for wait-time, service-time, and waveform
    descriptor calculations) — not rate setting.
  - Immediates and float constants for 48000 and above: **0**.
  - Code references to the rate constants stored in data
    tables: **0**.
- Of all firmware images, only the DSP image contains
  meaningful sample-rate constants. The others are tone/UI
  data or contain no rate-related code.
- The main CPU image, which would contain the USB stack,
  uses a proprietary transformation and could not be decoded;
  this remains an open point and is stated as such.

### Official driver static analysis (Windows and macOS)

- **Windows:** an ASIO sample-rate change is handled inside
  the driver (DeviceIoControl to the kernel driver, internal
  validation and messaging) and produces no USB rate request,
  matching the wire measurement above.
- **macOS:** the CoreAudio HAL plug-in does contain a vendor
  clock protocol implementation — writing
  `[0x40, rate as 24-bit LE]` with bmRequestType 0x40 /
  bRequest 3 / wValue 0x0008, a readback (0xC0 / 3 /
  wValue 0x0001), and polling up to 40 times. This matches,
  byte for byte, the write in the earlier experimental Linux
  patch and in the upstream Roland Capture-series patches.
  However, no direct call to that send routine was found in
  the binary, so whether it is ever activated for the
  RD-2000 is **not** established.
- **Sample-rate conversion is built into both drivers:** the
  macOS driver has FIR coefficient tables for conversions
  between 44.1 / 48 / 88.2 / 96 / 192 kHz, and all 21 of those
  tables were found byte-identical inside the Windows kernel
  driver.

## Inferences (not confirmed facts)

- The DSP firmware appears to treat 44100 as a fixed
  conversion constant rather than a configurable rate. The
  full audit strongly supports this, but it is not a proof
  that no rate-setting path exists anywhere.
- The macOS clock-protocol code is likely part of a shared
  Roland framework and may be inactive for this model; the
  timeout of the readback probe on real hardware is
  consistent with that.
- Overall conclusion: exposing 44100 Hz only on Linux and
  letting PipeWire/ALSA resample is equivalent to what the
  official drivers do internally, and no evidence found
  justifies changing that design.

## 日本語まとめ

測定と静的解析の要約です（事実と推測は分けてあります）。

- Roland公式仕様ではUSBオーディオのサンプリング周波数として
  192/96/88.2/48/44.1kHzが掲げられていますが、実測で確認できた
  のは44.1kHzのみです。公式仕様のレートとワイヤ実測の関係は
  未解明であり、本リポジトリは44.1kHzをハードウェアの限界とは
  主張しません（ホスト側提示レート＋ドライバ内SRCという解釈が
  現在の証拠と最も整合します）。
- ディスクリプタ上の公開レートは 44100 Hz のみ。Windows公式
  ドライバ使用時も、USBワイヤ上のレートは全条件で44.1kHz固定
  で、レート設定リクエストは送信されませんでした。
- DSPファームウェアの全関数監査では、コードが使うレート即値は
  44100の換算3件のみで、48000以上は0件でした。
- macOS版ドライバにはベンダー・クロック・プロトコル（書込み
  0x40/req3/wValue 0x0008、読戻し＋ポーリング）が実装されて
  いましたが、それを直接呼ぶ箇所は見つからず、RD-2000で発動
  するかは未確定です。
- レート変換（SRC）は両OSのドライバに内蔵され、FIR係数
  テーブルは両者でバイト一致しました。
- 結論: Linuxでは44100 Hzのみを公開し、リサンプリングは
  PipeWireに委ねるのが公式挙動と等価です。USBスタックを含む
  メインイメージが未解読である点は、未解明事項として明記
  します。
