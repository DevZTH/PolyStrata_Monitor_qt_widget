# PolyStrata Monitor — KDE Plasma 6

<table>
<tr>
<td>

A native Plasma 6 widget for the PolyStrata telemetry endpoint. It uses QML/QtQuick only; it does not embed Chromium or QtWebEngine.

</td>
<td>

<img src="https://github.com/user-attachments/assets/28a3d021-84c0-4d89-88e4-aab8fb5e7e20" width="384" alt="PolyStrata Monitor screenshot">

</td>
</tr>
</table>

## Install

Extract the archive. From the extracted directory containing `metadata.json`, run:

```bash
kpackagetool6 --type Plasma/Applet --upgrade .
```

For a first installation, use:

```bash
kpackagetool6 --type Plasma/Applet --install .
```

Then add **PolyStrata Monitor** from the Plasma widget chooser. If Plasma has cached the old widget list, restart the shell:

```bash
kquitapp6 plasmashell && kstart plasmashell
```

## Configure

Open the widget menu → **Configure**.

- **General:** telemetry URL (default `http://127.0.0.1:8084/v1/telemetry`), refresh interval (500–10000 ms), and visible sections.
- **Appearance:** background opacity (0% = completely transparent), background color, heading color, main text/value color, secondary text color, accent color and the Cached / Reading / Answer gauge colors.

Colors accept hex values such as `#EAF2F6`. Background opacity affects the card fills and border visibility too. Text colors remain independent from the background.

## Notes

- Requires KDE Plasma 6.
- The package entry point is `contents/ui/main.qml` and the package declares `X-Plasma-API-Minimum-Version: 6.0`.
- The QML package was statically inspected and the JSON/XML/archive structure validated. It has not been launched inside a running Plasma 6 session in this build environment, so runtime validation still needs to be done on the target desktop.
